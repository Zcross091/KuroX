import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_web_auth_2/flutter_web_auth_2.dart';
import 'package:shonenx/core/network/auth/authenticator.dart';
import 'package:shonenx/core/network/http_client.dart';
import 'package:shonenx/core/utils/env.dart';
import 'package:shonenx/features/tracking/domain/models/tracker_credentials.dart';
import 'package:shonenx/features/tracking/domain/models/tracker_type.dart';

/// Resolved AniList OAuth configuration for a platform.
@immutable
class AnilistOAuthConfig {
  final String clientId;
  final String clientSecret;
  final bool isCustom;

  const AnilistOAuthConfig({
    required this.clientId,
    required this.clientSecret,
    required this.isCustom,
  });

  bool get hasSecret => clientSecret.isNotEmpty;

  /// AniList does not support PKCE/public code exchange; a client without a
  /// secret must use the implicit grant.
  bool get useImplicitGrant => !hasSecret;
}

/// Resolves the effective AniList client credentials.
///
/// Custom credentials are treated as a unit: a non-blank custom client ID
/// overrides both bundled values and never inherits the bundled secret. A
/// blank/whitespace custom client ID is treated as unset and falls back to
/// the bundled platform credentials.
AnilistOAuthConfig resolveAnilistOAuthConfig({
  TrackerCredentials? customCredentials,
  required List<String> bundledClientIds,
  required List<String> bundledClientSecrets,
  required bool isDesktop,
}) {
  String pick(List<String> values, String fallback) {
    if (values.isEmpty) return fallback;
    final raw = isDesktop ? values.last : values.first;
    final trimmed = raw.trim();
    return trimmed.isEmpty ? fallback : trimmed;
  }

  final customId = customCredentials?.trimmedClientId ?? '';
  if (customId.isNotEmpty) {
    return AnilistOAuthConfig(
      clientId: customId,
      clientSecret: customCredentials?.trimmedClientSecret ?? '',
      isCustom: true,
    );
  }

  return AnilistOAuthConfig(
    clientId: pick(bundledClientIds, '51784'),
    clientSecret: pick(bundledClientSecrets, ''),
    isCustom: false,
  );
}

/// Result returned after validating an AniList OAuth redirect callback.
@immutable
class AnilistCallbackResult {
  final String? accessToken;
  final String? code;

  const AnilistCallbackResult({this.accessToken, this.code});
}

class AnilistAuthenticator implements Authenticator {
  final TrackerCredentials? customCredentials;
  final bool _isDesktop;

  AnilistAuthenticator({this.customCredentials, bool? isDesktop})
    : _isDesktop = isDesktop ?? isDesktopPlatform();

  static final HTTP _http = HTTP();
  static const FlutterSecureStorage _secureStorage = FlutterSecureStorage();

  static const String _authStateKey = 'anilist_auth_state';

  /// AniList's PIN page, used when an API client is registered with this
  /// redirect URL instead of a custom scheme.
  static const String pinRedirectUri = 'https://anilist.co/api/v2/oauth/pin';

  /// Windows/Linux cannot capture custom-scheme callbacks from the system
  /// browser (`flutter_web_auth_2` only supports `http://localhost:{port}`
  /// callbacks there), so the in-app webview is required on desktop.
  @visibleForTesting
  static bool isDesktopPlatform({bool? isWindows, bool? isLinux}) {
    return (isWindows ?? Platform.isWindows) || (isLinux ?? Platform.isLinux);
  }

  AnilistOAuthConfig get _config => resolveAnilistOAuthConfig(
    customCredentials: customCredentials,
    bundledClientIds: Env.ANILIST_CLIENT_ID_LIST,
    bundledClientSecrets: Env.ANILIST_CLIENT_SECRET_LIST,
    isDesktop: _isDesktop,
  );

  String get _clientId => _config.clientId;
  String get _clientSecret => _config.clientSecret;
  bool get _hasSecret => _config.hasSecret;

  @visibleForTesting
  bool get useImplicitGrant => _config.useImplicitGrant;

  @override
  String get redirectUri => 'anilistlogin://callback';

  @override
  String get callbackScheme => 'anilistlogin';

  @override
  String get providerName => TrackerType.anilist.name;

  @override
  List<String> get apiHosts => ['graphql.anilist.co'];

  static String generateState() {
    const length = 32;
    const chars =
        'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~';
    final random = Random.secure();
    return List.generate(
      length,
      (_) => chars[random.nextInt(chars.length)],
    ).join();
  }

  static bool _constantTimeEquals(String a, String b) {
    final aBytes = utf8.encode(a);
    final bBytes = utf8.encode(b);
    if (aBytes.length != bBytes.length) return false;
    var diff = 0;
    for (var i = 0; i < aBytes.length; i++) {
      diff |= aBytes[i] ^ bBytes[i];
    }
    return diff == 0;
  }

  /// Builds the AniList OAuth authorization URI.
  ///
  /// Implicit Grant (no client secret, bundled public client) must NOT send
  /// `redirect_uri`: AniList uses the app's registered redirect URL and
  /// rejects the extra parameter with `unsupported_grant_type`.
  /// Authorization Code Grant (confidential custom client with secret) sends
  /// `redirect_uri`, which must match the app's registered redirect URL.
  @visibleForTesting
  Uri buildAuthorizationUri({required String state}) {
    final params = <String, String>{
      'client_id': _clientId,
      'response_type': useImplicitGrant ? 'token' : 'code',
      'state': state,
    };
    if (!useImplicitGrant) {
      params['redirect_uri'] = redirectUri;
    }
    return Uri.https('anilist.co', '/api/v2/oauth/authorize', params);
  }

  /// URL for the manual "Open Auth in Browser" / "Copy Auth URL" flow.
  Uri buildManualAuthorizationUri() =>
      buildAuthorizationUri(state: generateState());

  /// Authorization URL for AniList's PIN flow. Only works when the AniList
  /// API client's registered Redirect URL is set to [pinRedirectUri].
  ///
  /// Implicit requests must not include `redirect_uri` (AniList uses the
  /// registered PIN redirect automatically); code requests must include it
  /// explicitly.
  Uri buildPinAuthorizationUri() {
    final params = <String, String>{
      'client_id': _clientId,
      'response_type': useImplicitGrant ? 'token' : 'code',
    };
    if (!useImplicitGrant) {
      params['redirect_uri'] = pinRedirectUri;
    }
    return Uri.https('anilist.co', '/api/v2/oauth/authorize', params);
  }

  /// Parses the OAuth callback URL, validates CSRF `state` when returned,
  /// and extracts either the implicit `access_token` or authorization `code`.
  ///
  /// AniList's implicit-grant redirect omits `state` even when it was sent in
  /// the authorize request, so a missing returned state is tolerated (the
  /// web-auth session binds the callback to this attempt). If a state is
  /// returned, it must match. A missing/mismatched expected state is still
  /// rejected.
  @visibleForTesting
  AnilistCallbackResult parseAndValidateCallback({
    required String callbackUrl,
    required String? expectedState,
  }) {
    final sanitizedResult = callbackUrl.contains('://')
        ? callbackUrl
        : callbackUrl.replaceFirst(':', '://');
    final parsedUrl = Uri.parse(sanitizedResult);
    final fragmentParams = parsedUrl.fragment.isNotEmpty
        ? Uri.splitQueryString(parsedUrl.fragment)
        : const <String, String>{};

    String? param(String key) {
      final value = parsedUrl.queryParameters[key] ?? fragmentParams[key];
      return (value == null || value.isEmpty) ? null : value;
    }

    final error = param('error');
    final errorDescription = param('error_description');
    if (error != null) {
      throw Exception(
        'AniList Auth Error: $error'
        '${errorDescription != null ? ' - $errorDescription' : ''}',
      );
    }

    if (expectedState == null || expectedState.isEmpty) {
      throw Exception('AniList Auth Error: Missing expected state parameter.');
    }
    final returnedState = param('state');
    if (returnedState != null &&
        !_constantTimeEquals(returnedState, expectedState)) {
      throw Exception('AniList Auth Error: Mismatched state parameter.');
    }

    final accessToken = param('access_token');
    if (accessToken != null) {
      return AnilistCallbackResult(accessToken: accessToken);
    }
    if (useImplicitGrant) {
      throw Exception('AniList Auth Error: Failed to obtain access token.');
    }
    final code = param('code');
    if (code == null) {
      throw Exception(
        'AniList Auth Error: Failed to obtain authorization code.',
      );
    }
    return AnilistCallbackResult(code: code);
  }

  /// Builds the `application/x-www-form-urlencoded` body for AniList's token
  /// endpoint.
  @visibleForTesting
  String buildTokenRequestBody({
    required String clientId,
    required String clientSecret,
    required String code,
    required String redirectUri,
  }) {
    final fields = <String, String>{
      'grant_type': 'authorization_code',
      'client_id': clientId,
      'client_secret': clientSecret,
      'code': code,
      'redirect_uri': redirectUri,
    };
    return fields.entries
        .map(
          (e) =>
              '${Uri.encodeQueryComponent(e.key)}=${Uri.encodeQueryComponent(e.value)}',
        )
        .join('&');
  }

  /// Parses AniList's token endpoint response and throws an actionable error
  /// on failure, surfacing `error`, `message`, and `hint`.
  @visibleForTesting
  String parseTokenResponse({required int statusCode, required String body}) {
    Map<String, dynamic>? json;
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) {
        json = decoded;
      } else if (decoded is Map) {
        json = Map<String, dynamic>.from(decoded);
      }
    } catch (_) {
      json = null;
    }

    final token = (json?['access_token'] ?? json?['token'])?.toString();
    if (statusCode >= 200 &&
        statusCode < 300 &&
        token != null &&
        token.isNotEmpty) {
      return token;
    }

    final error = json?['error']?.toString();
    final message = json?['message']?.toString();
    final hint = json?['hint']?.toString();
    final detail = [
      if (error != null && error.isNotEmpty) error,
      if (message != null && message.isNotEmpty) message,
      if (hint != null && hint.isNotEmpty) hint,
    ].join(': ');
    final trimmedBody = body.trim();
    final snippet = trimmedBody.length > 300
        ? '${trimmedBody.substring(0, 300)}...'
        : trimmedBody;
    final actionable = error == 'invalid_client'
        ? ' Check the Client ID and Client Secret in Custom API Credentials.'
        : '';
    throw Exception(
      'AniList Auth Error: Failed to exchange token'
      '${detail.isNotEmpty ? ' ($detail)' : ''}'
      '${detail.isEmpty && snippet.isNotEmpty ? ' (HTTP $statusCode: $snippet)' : ''}.'
      '$actionable',
    );
  }

  Future<String> exchangeCodeForToken(
    String code, {
    String? redirectUriOverride,
  }) async {
    final response = await _http.post(
      'https://anilist.co/api/v2/oauth/token',
      body: buildTokenRequestBody(
        clientId: _clientId,
        clientSecret: _clientSecret,
        code: code,
        redirectUri: redirectUriOverride ?? redirectUri,
      ),
      headers: const {
        'Content-Type': 'application/x-www-form-urlencoded',
        'Accept': 'application/json',
      },
    );
    return parseTokenResponse(
      statusCode: response.statusCode,
      body: response.body,
    );
  }

  /// Extracts an authorization code from a pasted redirect URL or query
  /// string (for example `anilistlogin://callback?code=abc&state=...`).
  @visibleForTesting
  String? extractCodeFromInput(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty || trimmed.contains('access_token=')) return null;
    final match = RegExp(r'(?:^|[?&#])code=([^&#\s]+)').firstMatch(trimmed);
    if (match == null) return null;
    final encoded = match.group(1)!;
    try {
      return Uri.decodeComponent(encoded);
    } catch (_) {
      return encoded;
    }
  }

  static bool _looksLikeJwt(String value) {
    final parts = value.split('.');
    return parts.length == 3 &&
        parts.every((part) => part.isNotEmpty) &&
        value.startsWith('eyJ');
  }

  /// Resolves manually pasted input from the browser/PIN flow.
  ///
  /// Accepts an access token (or URL containing `access_token=`), a redirect
  /// URL containing `code=`, or a bare authorization code from AniList's PIN
  /// page. Authorization codes are exchanged for an access token using the
  /// configured client credentials (client secret required).
  Future<String> resolveManualInput(String raw) async {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      throw Exception(
        'AniList Auth Error: Enter an access token, authorization code, or redirect URL.',
      );
    }

    if (trimmed.contains('access_token=') ||
        (trimmed.contains('token=') && !trimmed.contains('code='))) {
      // Let the auth provider's token sanitizer extract the token value.
      return trimmed;
    }

    final codeFromUrl = extractCodeFromInput(trimmed);
    final bool isBareCode =
        codeFromUrl == null &&
        !trimmed.contains('://') &&
        !trimmed.startsWith('Bearer ') &&
        !_looksLikeJwt(trimmed) &&
        !trimmed.contains('=');
    final code = codeFromUrl ?? (isBareCode ? trimmed : null);
    if (code == null) {
      return trimmed;
    }

    if (!_hasSecret) {
      throw Exception(
        'AniList Auth Error: A Client Secret is required to exchange an '
        'authorization code. Add your AniList API client ID and secret in '
        'Custom API Credentials, or paste the access token instead.',
      );
    }

    final prefersPinRedirect = trimmed.contains('/oauth/pin');
    if (prefersPinRedirect) {
      return exchangeCodeForToken(code, redirectUriOverride: pinRedirectUri);
    }

    try {
      return await exchangeCodeForToken(code);
    } catch (firstError) {
      // A custom AniList app may be registered with the PIN redirect URL.
      try {
        return await exchangeCodeForToken(
          code,
          redirectUriOverride: pinRedirectUri,
        );
      } catch (_) {
        throw firstError;
      }
    }
  }

  Future<String> _runWebAuth(Uri authUri, {required bool useWebview}) {
    return FlutterWebAuth2.authenticate(
      url: authUri.toString(),
      callbackUrlScheme: callbackScheme,
      options: FlutterWebAuth2Options(
        preferEphemeral: false,
        useWebview: useWebview,
      ),
    );
  }

  @override
  Future<String> performLogin() async {
    try {
      final state = generateState();
      await _secureStorage.write(key: _authStateKey, value: state);

      final authUri = buildAuthorizationUri(state: state);

      String result;
      if (_isDesktop) {
        // Windows/Linux: useWebview:false only supports http://localhost:{port}
        // callbacks; the registered AniList redirect is a custom scheme.
        try {
          result = await _runWebAuth(authUri, useWebview: true);
        } on PlatformException catch (e) {
          if (e.code.toUpperCase() == 'CANCELED' ||
              e.code.toUpperCase() == 'CANCELLED') {
            throw Exception('AniList sign-in was cancelled.');
          }
          throw Exception(
            'AniList sign-in window could not open ($e). '
            'Use "Open Auth in Browser" in AniList Settings and paste the '
            'returned token or redirect URL.',
          );
        } catch (e) {
          throw Exception(
            'AniList sign-in window could not open ($e). '
            'Use "Open Auth in Browser" in AniList Settings and paste the '
            'returned token or redirect URL.',
          );
        }
      } else {
        try {
          result = await _runWebAuth(authUri, useWebview: false);
        } on PlatformException catch (e) {
          if (e.code.toUpperCase() == 'CANCELED' ||
              e.code.toUpperCase() == 'CANCELLED') {
            throw Exception('AniList sign-in was cancelled.');
          }
          if (e.toString().contains('no browser') ||
              e.toString().contains('ActivityNotFoundException') ||
              e.toString().contains('Failed to open URL')) {
            result = await _runWebAuth(authUri, useWebview: true);
          } else {
            rethrow;
          }
        } catch (e) {
          if (e.toString().contains('no browser') ||
              e.toString().contains('ActivityNotFoundException') ||
              e.toString().contains('Failed to open URL')) {
            result = await _runWebAuth(authUri, useWebview: true);
          } else {
            rethrow;
          }
        }
      }

      final storedState = await _secureStorage.read(key: _authStateKey);
      final callbackResult = parseAndValidateCallback(
        callbackUrl: result,
        expectedState: storedState,
      );

      if (callbackResult.accessToken != null) {
        return callbackResult.accessToken!;
      }
      return exchangeCodeForToken(callbackResult.code!);
    } finally {
      await _secureStorage.delete(key: _authStateKey);
    }
  }
}
