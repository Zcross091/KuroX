import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shonenx/core/network/secure_storage.dart';
import 'package:shonenx/features/tracking/domain/models/tracker_type.dart';
import 'package:shonenx/features/tracking/engine/remote_tracker.dart';
import 'package:shonenx/features/tracking/engine/tracking_service.dart';
import 'package:shonenx/features/tracking/providers/tracker_profile_provider.dart';
import 'package:shonenx/features/tracking/providers/media_tracking_provider.dart';
import 'package:shonenx/core/utils/swallowed_error.dart';

/// Normalizes a manually pasted tracker token or redirect URL.
///
/// Strips a leading `Bearer ` prefix and extracts an `access_token`/`token`
/// query or fragment parameter (percent-decoding it) when a URL was pasted.
String sanitizeAuthToken(String rawToken) {
  String cleanToken = rawToken.trim();
  if (cleanToken.isEmpty) return '';

  // Strip Bearer prefix if present
  cleanToken = cleanToken
      .replaceFirst(RegExp(r'^Bearer\s+', caseSensitive: false), '')
      .trim();

  // Extract access_token or token parameter if a URL, query, or fragment was
  // provided (avoid matching mid-word, e.g. "token=" inside "access_token=").
  final tokenMatch = RegExp(
    r'(?:^|[#?&])(?:access_token|token)=([^&#\s]+)',
  ).firstMatch(cleanToken);
  if (tokenMatch != null && tokenMatch.group(1) != null) {
    final encoded = tokenMatch.group(1)!;
    try {
      cleanToken = Uri.decodeComponent(encoded);
    } catch (_) {
      cleanToken = encoded;
    }
  }

  return cleanToken;
}

final authTokensProvider =
    AsyncNotifierProvider<AuthTokensNotifier, Map<TrackerType, String>>(
      AuthTokensNotifier.new,
    );

class AuthTokensNotifier extends AsyncNotifier<Map<TrackerType, String>> {
  static const _prefix = 'auth_token_';
  static const _refreshPrefix = 'auth_refresh_';
  static const _expiresPrefix = 'auth_expires_';
  FlutterSecureStorage get _storage => ref.read(secureStorageProvider);

  @override
  Future<Map<TrackerType, String>> build() async {
    final allKeys = await _storage.readAll();
    final tokens = <TrackerType, String>{};

    for (final entry in allKeys.entries) {
      final key = entry.key;

      if (!key.startsWith(_prefix)) continue;

      final providerId = key.substring(_prefix.length);

      try {
        final type = TrackerType.tryFromId(providerId);
        if (type != null) {
          tokens[type] = entry.value;
        }
      } catch (e, st) {
        logSwallowedError(e, st);
      }
    }

    return tokens;
  }

  Map<TrackerType, String> _current() => state.value ?? const {};

  String _sanitizeToken(String rawToken) => sanitizeAuthToken(rawToken);

  Future<void> login(RemoteTracker tracker) async {
    final authenticator = tracker.authenticator;
    final rawToken = await authenticator.performLogin();
    final token = _sanitizeToken(rawToken);
    if (token.isEmpty) {
      throw Exception('Failed to get token from ${tracker.type.displayName}');
    }

    final previousToken = await _persistToken(tracker, token);
    final previousSession = await _readSession(tracker.type);
    if (authenticator.lastRefreshToken != null ||
        authenticator.lastTokenExpiresAt != null) {
      await _writeSession(
        tracker.type,
        refreshToken: authenticator.lastRefreshToken,
        expiresAt: authenticator.lastTokenExpiresAt,
      );
    } else {
      // Provider does not issue refresh tokens; drop any stale session.
      await _clearSession(tracker.type);
    }
    try {
      final profile = await tracker.fetchProfile();

      ref
          .read(trackerProfileProvider.notifier)
          .saveProfile(tracker.type, profile);

      tracker.toggleTracker(ref, true);
      ref.invalidate(mediaTrackingProvider);
    } catch (e) {
      await _rollbackToken(tracker, previousToken);
      await _restoreSession(tracker.type, previousSession);
      rethrow;
    }
  }

  Future<void> setToken(RemoteTracker tracker, String token) async {
    final cleanToken = _sanitizeToken(token);
    if (cleanToken.isEmpty) {
      throw Exception('Token cannot be empty');
    }

    final previousToken = await _persistToken(tracker, cleanToken);
    final previousSession = await _readSession(tracker.type);
    await _clearSession(tracker.type);
    try {
      final profile = await tracker.fetchProfile();
      ref
          .read(trackerProfileProvider.notifier)
          .saveProfile(tracker.type, profile);
      tracker.toggleTracker(ref, true);
      ref.invalidate(mediaTrackingProvider);
    } catch (e) {
      await _rollbackToken(tracker, previousToken);
      await _restoreSession(tracker.type, previousSession);
      rethrow;
    }
  }

  Future<({String? refreshToken, DateTime? expiresAt})> _readSession(
    TrackerType type,
  ) async {
    final refreshToken = await _storage.read(
      key: '$_refreshPrefix${type.id}',
    );
    final rawExpiry = await _storage.read(key: '$_expiresPrefix${type.id}');
    return (
      refreshToken: refreshToken,
      expiresAt: rawExpiry == null ? null : DateTime.tryParse(rawExpiry),
    );
  }

  Future<void> _writeSession(
    TrackerType type, {
    String? refreshToken,
    DateTime? expiresAt,
  }) async {
    if (refreshToken != null && refreshToken.isNotEmpty) {
      await _storage.write(
        key: '$_refreshPrefix${type.id}',
        value: refreshToken,
      );
    } else {
      await _storage.delete(key: '$_refreshPrefix${type.id}');
    }
    if (expiresAt != null) {
      await _storage.write(
        key: '$_expiresPrefix${type.id}',
        value: expiresAt.toUtc().toIso8601String(),
      );
    } else {
      await _storage.delete(key: '$_expiresPrefix${type.id}');
    }
  }

  Future<void> _clearSession(TrackerType type) async {
    await _storage.delete(key: '$_refreshPrefix${type.id}');
    await _storage.delete(key: '$_expiresPrefix${type.id}');
  }

  Future<void> _restoreSession(
    TrackerType type,
    ({String? refreshToken, DateTime? expiresAt}) session,
  ) {
    return _writeSession(
      type,
      refreshToken: session.refreshToken,
      expiresAt: session.expiresAt,
    );
  }

  /// Returns a usable access token for [tracker], refreshing it first when
  /// the stored token is expired (or about to expire) and a refresh token is
  /// available. Returns `null` when the tracker is not authenticated or the
  /// token could not be refreshed.
  Future<String?> ensureFreshToken(RemoteTracker tracker) async {
    final type = tracker.type;
    final tokens = await future;
    final current = tokens[type];
    if (current == null || current.isEmpty) return null;

    final session = await _readSession(type);
    final expiresAt = session.expiresAt;
    final refreshThreshold = DateTime.now().toUtc().add(
      const Duration(minutes: 5),
    );
    if (expiresAt == null || expiresAt.isAfter(refreshThreshold)) {
      return current;
    }

    final refreshToken = session.refreshToken;
    if (refreshToken == null || refreshToken.isEmpty) {
      return null;
    }

    String? refreshed;
    try {
      final authenticator = tracker.authenticator;
      refreshed = await authenticator.refreshAccessToken(refreshToken);
      if (refreshed == null || refreshed.isEmpty) {
        return null;
      }
      refreshed = _sanitizeToken(refreshed);
      if (refreshed.isEmpty) return null;

      await _storage.write(key: '$_prefix${type.id}', value: refreshed);
      state = AsyncData({..._current(), type: refreshed});
      await _writeSession(
        type,
        refreshToken: authenticator.lastRefreshToken ?? refreshToken,
        expiresAt: authenticator.lastTokenExpiresAt,
      );
      return refreshed;
    } catch (e, st) {
      logSwallowedError(e, st);
      return null;
    }
  }

  Future<String?> _persistToken(RemoteTracker tracker, String token) async {
    // Keep the previous token so a failed profile fetch can restore it.
    final key = '$_prefix${tracker.type.id}';
    final previousToken =
        _current()[tracker.type] ?? await _storage.read(key: key);
    await _storage.write(key: key, value: token);
    state = AsyncData({..._current(), tracker.type: token});
    return previousToken;
  }

  Future<void> _rollbackToken(
    RemoteTracker tracker,
    String? previousToken,
  ) async {
    if (previousToken != null && previousToken.isNotEmpty) {
      await _storage.write(
        key: '$_prefix${tracker.type.id}',
        value: previousToken,
      );
      state = AsyncData({..._current(), tracker.type: previousToken});
    } else {
      await _storage.delete(key: '$_prefix${tracker.type.id}');
      final reverted = Map<TrackerType, String>.from(_current())
        ..remove(tracker.type);
      state = AsyncData(reverted);
    }
  }

  Future<void> logout(RemoteTracker tracker) async {
    await _storage.delete(key: '$_prefix${tracker.type.id}');
    await _clearSession(tracker.type);

    ref.read(trackerProfileProvider.notifier).removeProfile(tracker.type);

    tracker.toggleTracker(ref, false);

    final updated = Map<TrackerType, String>.from(_current())
      ..remove(tracker.type);

    state = AsyncData(updated);
    ref.invalidate(mediaTrackingProvider);
  }
}
