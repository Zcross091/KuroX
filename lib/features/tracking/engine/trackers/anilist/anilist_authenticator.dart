import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_web_auth_2/flutter_web_auth_2.dart';
import 'package:shonenx/core/network/auth/authenticator.dart';
import 'package:shonenx/core/network/http_client.dart';
import 'package:shonenx/core/utils/env.dart';
import 'package:shonenx/features/tracking/domain/models/tracker_credentials.dart';
import 'package:shonenx/features/tracking/domain/models/tracker_type.dart';

/// Result returned after validating an AniList OAuth redirect callback.
@immutable
class AnilistCallbackResult {
  final String? accessToken;
  final String? code;

  const AnilistCallbackResult({this.accessToken, this.code});
}

class AnilistAuthenticator implements Authenticator {
  final TrackerCredentials? customCredentials;

  AnilistAuthenticator({this.customCredentials});

  static final HTTP _http = HTTP();
  static final _isDesktop = Platform.isWindows || Platform.isLinux;
  static const FlutterSecureStorage _secureStorage = FlutterSecureStorage();

  static const String _authStateKey = 'anilist_auth_state';

  String get _clientId =>
      customCredentials?.clientId ??
      (_isDesktop
          ? Env.ANILIST_CLIENT_ID_LIST.last
          : Env.ANILIST_CLIENT_ID_LIST.first);

  String get _clientSecret =>
      customCredentials?.clientSecret ??
      (_isDesktop
          ? Env.ANILIST_CLIENT_SECRET_LIST.last
          : Env.ANILIST_CLIENT_SECRET_LIST.first);

  bool get _hasSecret => _clientSecret.trim().isNotEmpty;

  /// AniList requires `client_secret` for Authorization Code token exchange
  /// and does not support secretless PKCE for public clients. Use Implicit
  /// Grant (`response_type=token`) whenever no client secret is configured
  /// (default public builds), and Authorization Code Grant (`response_type=code`)
  /// only when a confidential client secret is provided.
  @visibleForTesting
  bool get useImplicitGrant => !_hasSecret;

  @override
  String get redirectUri => 'anilistlogin://callback';

  @override
  String get callbackScheme => 'anilistlogin';

  @override
  String get providerName => TrackerType.anilist.name;

  @override
  List<String> get apiHosts => ['graphql.anilist.co'];

  String _generateState() {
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

  /// Builds the AniList OAuth authorization URI for either Implicit Grant
  /// (public clients without a secret) or Authorization Code Grant
  /// (confidential clients with a secret).
  @visibleForTesting
  Uri buildAuthorizationUri({required String state}) {
    return Uri.https('anilist.co', '/api/v2/oauth/authorize', {
      'client_id': _clientId,
      'response_type': useImplicitGrant ? 'token' : 'code',
      'redirect_uri': redirectUri,
      'state': state,
    });
  }

  /// Parses the OAuth callback URL, strictly validates CSRF `state`, and
  /// extracts either the implicit `access_token` or authorization `code`.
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

    final error =
        parsedUrl.queryParameters['error'] ?? fragmentParams['error'];
    final errorDescription =
        parsedUrl.queryParameters['error_description'] ??
        fragmentParams['error_description'];
    if (error != null && error.isNotEmpty) {
      throw Exception(
        'AniList Auth Error: $error${errorDescription != null ? ' - $errorDescription' : ''}',
      );
    }

    final returnedState =
        parsedUrl.queryParameters['state'] ?? fragmentParams['state'];
    if (expectedState == null ||
        expectedState.isEmpty ||
        returnedState == null ||
        returnedState.isEmpty ||
        !_constantTimeEquals(returnedState, expectedState)) {
      throw Exception(
        'AniList Auth Error: Missing or mismatched state parameter.',
      );
    }

    if (useImplicitGrant) {
      final accessToken =
          fragmentParams['access_token'] ??
          parsedUrl.queryParameters['access_token'];
      if (accessToken == null || accessToken.isEmpty) {
        throw Exception('AniList Auth Error: Failed to obtain access token.');
      }
      return AnilistCallbackResult(accessToken: accessToken);
    }

    final code =
        parsedUrl.queryParameters['code'] ?? fragmentParams['code'];
    if (code == null || code.isEmpty) {
      throw Exception(
        'AniList Auth Error: Failed to obtain authorization code.',
      );
    }
    return AnilistCallbackResult(code: code);
  }

  Future<void> _cleanupSecureStorage() async {
    await _secureStorage.delete(key: _authStateKey);
  }

  @override
  Future<String> performLogin() async {
    try {
      final state = _generateState();
      await _secureStorage.write(key: _authStateKey, value: state);

      final authUri = buildAuthorizationUri(state: state);

      String result;
      try {
        result = await FlutterWebAuth2.authenticate(
          url: authUri.toString(),
          callbackUrlScheme: callbackScheme,
          options: const FlutterWebAuth2Options(
            preferEphemeral: false,
            useWebview: false,
          ),
        );
      } catch (e) {
        // Fallback to in-app WebView if the system browser cannot be opened
        if (e.toString().contains('no browser') ||
            e.toString().contains('ActivityNotFoundException') ||
            e.toString().contains('Failed to open URL')) {
          result = await FlutterWebAuth2.authenticate(
            url: authUri.toString(),
            callbackUrlScheme: callbackScheme,
            options: const FlutterWebAuth2Options(
              preferEphemeral: false,
              useWebview: true,
            ),
          );
        } else {
          rethrow;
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

      final code = callbackResult.code!;

      // Exchange authorization code for access token (confidential clients only).
      final tokenBody = <String, String>{
        'grant_type': 'authorization_code',
        'client_id': _clientId,
        'client_secret': _clientSecret,
        'code': code,
        'redirect_uri': redirectUri,
      };

      final bodyString = tokenBody.entries
          .map(
            (e) =>
                '${Uri.encodeQueryComponent(e.key)}=${Uri.encodeQueryComponent(e.value)}',
          )
          .join('&');

      final tokenResponse = await _http.post(
        'https://anilist.co/api/v2/oauth/token',
        body: bodyString,
        headers: {
          'Content-Type': 'application/x-www-form-urlencoded',
          'Accept': 'application/json',
        },
      );

      Map<String, dynamic>? responseJson;
      try {
        final decoded = tokenResponse.json;
        if (decoded is Map<String, dynamic>) {
          responseJson = decoded;
        }
      } catch (_) {
        try {
          final decoded = jsonDecode(tokenResponse.body);
          if (decoded is Map<String, dynamic>) {
            responseJson = decoded;
          }
        } catch (_) {
          responseJson = null;
        }
      }

      final exchangedToken =
          (responseJson?['access_token'] ?? responseJson?['token']) as String?;

      if (exchangedToken == null || exchangedToken.isEmpty) {
        final errorMsg =
            responseJson?['error'] ??
            responseJson?['message'] ??
            responseJson?['error_description'] ??
            tokenResponse.body;
        throw Exception(
          'AniList Auth Error: Failed to exchange token ($errorMsg).',
        );
      }

      return exchangedToken;
    } finally {
      await _cleanupSecureStorage();
    }
  }
}
