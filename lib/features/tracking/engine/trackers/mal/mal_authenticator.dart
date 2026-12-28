import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_web_auth_2/flutter_web_auth_2.dart';
import 'package:shonenx/core/network/auth/authenticator.dart';
import 'package:shonenx/core/network/http_client.dart';
import 'package:shonenx/core/utils/env.dart';
import 'package:shonenx/features/tracking/domain/models/tracker_type.dart';

import 'package:shonenx/features/tracking/domain/models/tracker_credentials.dart';

class MalAuthenticator implements Authenticator {
  final TrackerCredentials? customCredentials;

  MalAuthenticator({this.customCredentials});

  static final HTTP _http = HTTP();
  static final _isDesktop = Platform.isWindows || Platform.isLinux;
  static final FlutterSecureStorage _secureStorage =
      const FlutterSecureStorage();

  static const String _codeVerifierKey = 'mal_code_verifier';
  static const String _authStateKey = 'mal_auth_state';

  String? _refreshToken;
  DateTime? _expiresAt;

  @override
  String? get lastRefreshToken => _refreshToken;

  @override
  DateTime? get lastTokenExpiresAt => _expiresAt;

  void _captureSession(Map<String, dynamic> json) {
    final refresh = json['refresh_token']?.toString();
    if (refresh != null && refresh.isNotEmpty) {
      _refreshToken = refresh;
    }
    final expiresIn = json['expires_in'];
    final seconds = expiresIn is num
        ? expiresIn.toInt()
        : int.tryParse(expiresIn?.toString() ?? '');
    if (seconds != null && seconds > 0) {
      _expiresAt = DateTime.now().toUtc().add(Duration(seconds: seconds));
    }
  }

  String get _clientId =>
      customCredentials?.clientId ??
      (_isDesktop ? Env.MAL_CLIENT_ID_LIST.last : Env.MAL_CLIENT_ID_LIST.first);

  String get _clientSecret =>
      customCredentials?.clientSecret ??
      (_isDesktop
          ? Env.MAL_CLIENT_SECRET_LIST.last
          : Env.MAL_CLIENT_SECRET_LIST.first);

  bool get _isCustom =>
      customCredentials != null && customCredentials!.clientId.isNotEmpty;

  @override
  String get redirectUri => 'mallogin://callback';

  @override
  String get callbackScheme => 'mallogin';

  @override
  String get providerName => TrackerType.myanimelist.name;

  @override
  List<String> get apiHosts => ['api.myanimelist.net'];

  String _generateCodeVerifier() {
    const chars =
        'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._~';
    final random = Random.secure();
    return List.generate(
      128,
      (index) => chars[random.nextInt(chars.length)],
    ).join();
  }

  String _generateState() {
    const length = 16;
    const chars =
        'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~';
    final random = Random.secure();
    return List.generate(
      length,
      (_) => chars[random.nextInt(chars.length)],
    ).join();
  }

  Future<void> _cleanupSecureStorage() async {
    await _secureStorage.delete(key: _codeVerifierKey);
    await _secureStorage.delete(key: _authStateKey);
  }

  @override
  Future<String> performLogin() async {
    try {
      final codeVerifier = _generateCodeVerifier();
      final state = _generateState();

      // Persist PKCE values securely
      await _secureStorage.write(key: _codeVerifierKey, value: codeVerifier);
      await _secureStorage.write(key: _authStateKey, value: state);

      final authParams = <String, String>{
        'response_type': 'code',
        'client_id': _clientId,
        'code_challenge': codeVerifier, // PKCE plain method
        'code_challenge_method': 'plain',
        'state': state, // CSRF protection
        'redirect_uri': redirectUri,
      };

      final authUri = Uri.https('myanimelist.net', '/v1/oauth2/authorize', authParams);

      String result;
      if (_isDesktop) {
        // Windows/Linux cannot capture custom-scheme redirects from the system
        // browser (`flutter_web_auth_2` only supports http://localhost:{port}
        // there), so use the in-app webview.
        result = await FlutterWebAuth2.authenticate(
          url: authUri.toString(),
          callbackUrlScheme: callbackScheme,
          options: const FlutterWebAuth2Options(
            preferEphemeral: false,
            useWebview: true,
          ),
        );
      } else {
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
          // If Custom Tabs fails to launch (e.g. no compatible browser found), fallback to in-app WebView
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
      }

      final sanitizedResult = result.contains('://')
        ? result
        : result.replaceFirst(':', '://');
      final parsedUrl = Uri.parse(sanitizedResult);
      final fragmentParams = parsedUrl.fragment.isNotEmpty
          ? Uri.splitQueryString(parsedUrl.fragment)
          : const <String, String>{};
      final returnedState =
          parsedUrl.queryParameters['state'] ?? fragmentParams['state'];
      final code = parsedUrl.queryParameters['code'] ?? fragmentParams['code'];
      final error =
          parsedUrl.queryParameters['error'] ?? fragmentParams['error'];
      final errorDescription = parsedUrl.queryParameters['error_description'] ??
          fragmentParams['error_description'];

      // Validate state parameter (CSRF protection)
      final storedState = await _secureStorage.read(key: _authStateKey);
      if (returnedState != null && storedState != null && returnedState != storedState) {
        await _cleanupSecureStorage();
        throw Exception(
          'MyAnimeList Auth Error: State mismatch. Potential CSRF attack.',
        );
      }

      // Handle OAuth errors
      if (error != null) {
        await _cleanupSecureStorage();
        throw Exception(
          'MyAnimeList Auth Error: $error${errorDescription != null ? ' - $errorDescription' : ''}',
        );
      }

      if (code == null || code.isEmpty) {
        await _cleanupSecureStorage();
        throw Exception(
          'MyAnimeList Auth Error: Failed to get authorization code.',
        );
      }

      final bodyParams = <String, dynamic>{
        'client_id': _clientId,
        'grant_type': 'authorization_code',
        'code': code,
        'code_verifier': codeVerifier,
        'redirect_uri': redirectUri,
      };

      if (_clientSecret.isNotEmpty) {
        bodyParams['client_secret'] = _clientSecret;
      }

      final bodyString = bodyParams.entries
          .map(
            (e) =>
                '${Uri.encodeComponent(e.key)}=${Uri.encodeComponent(e.value.toString())}',
          )
          .join('&');

      final tokenResponse = await _http.post(
        'https://myanimelist.net/v1/oauth2/token',
        body: bodyString,
        headers: {'Content-Type': 'application/x-www-form-urlencoded'},
      );

      await _cleanupSecureStorage();

      final responseJson =
          tokenResponse.json ??
          jsonDecode(tokenResponse.body) as Map<String, dynamic>;
      final String? accessToken = responseJson['access_token'];

      if (accessToken == null || accessToken.isEmpty) {
        final error = responseJson['error'] ?? 'Unknown Error';
        final message =
            responseJson['message'] ??
            responseJson['error_description'] ??
            tokenResponse.body;
        throw Exception('MyAnimeList Auth Error ($error): $message');
      }
      if (responseJson is Map) {
        _captureSession(Map<String, dynamic>.from(responseJson));
      }
      return accessToken;
    } catch (e, _) {
      await _cleanupSecureStorage();
      rethrow;
    }
  }

  @override
  Future<String?> refreshAccessToken(String refreshToken) async {
    try {
      final bodyParams = <String, dynamic>{
        'client_id': _clientId,
        'grant_type': 'refresh_token',
        'refresh_token': refreshToken,
      };
      if (_clientSecret.isNotEmpty) {
        bodyParams['client_secret'] = _clientSecret;
      }
      final bodyString = bodyParams.entries
          .map(
            (e) =>
                '${Uri.encodeComponent(e.key)}=${Uri.encodeComponent(e.value.toString())}',
          )
          .join('&');

      final tokenResponse = await _http.post(
        'https://myanimelist.net/v1/oauth2/token',
        body: bodyString,
        headers: {'Content-Type': 'application/x-www-form-urlencoded'},
      );
      if (tokenResponse.statusCode < 200 || tokenResponse.statusCode >= 300) {
        return null;
      }
      final decoded = jsonDecode(tokenResponse.body);
      if (decoded is! Map) return null;
      final responseJson = Map<String, dynamic>.from(decoded);
      final accessToken = responseJson['access_token']?.toString();
      if (accessToken == null || accessToken.isEmpty) return null;
      _captureSession(responseJson);
      return accessToken;
    } catch (_) {
      return null;
    }
  }
}
