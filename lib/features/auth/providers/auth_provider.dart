import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shonenx/core/network/secure_storage.dart';
import 'package:shonenx/features/tracking/domain/models/tracker_type.dart';
import 'package:shonenx/features/tracking/engine/remote_tracker.dart';
import 'package:shonenx/features/tracking/engine/tracking_service.dart';
import 'package:shonenx/features/tracking/providers/tracker_profile_provider.dart';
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
    final rawToken = await tracker.authenticator.performLogin();
    final token = _sanitizeToken(rawToken);
    if (token.isEmpty) {
      throw Exception('Failed to get token from ${tracker.type.displayName}');
    }

    final previousToken = await _persistToken(tracker, token);
    try {
      final profile = await tracker.fetchProfile();

      ref
          .read(trackerProfileProvider.notifier)
          .saveProfile(tracker.type, profile);

      tracker.toggleTracker(ref, true);
    } catch (e) {
      await _rollbackToken(tracker, previousToken);
      rethrow;
    }
  }

  Future<void> setToken(RemoteTracker tracker, String token) async {
    final cleanToken = _sanitizeToken(token);
    if (cleanToken.isEmpty) {
      throw Exception('Token cannot be empty');
    }

    final previousToken = await _persistToken(tracker, cleanToken);
    try {
      final profile = await tracker.fetchProfile();
      ref
          .read(trackerProfileProvider.notifier)
          .saveProfile(tracker.type, profile);
      tracker.toggleTracker(ref, true);
    } catch (e) {
      await _rollbackToken(tracker, previousToken);
      rethrow;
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

    ref.read(trackerProfileProvider.notifier).removeProfile(tracker.type);

    tracker.toggleTracker(ref, false);

    final updated = Map<TrackerType, String>.from(_current())
      ..remove(tracker.type);

    state = AsyncData(updated);
  }
}
