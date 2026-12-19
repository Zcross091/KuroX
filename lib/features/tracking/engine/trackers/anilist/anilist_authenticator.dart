import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_web_auth_2/flutter_web_auth_2.dart';
import 'package:shonenx/core/network/auth/authenticator.dart';
import 'package:shonenx/core/network/http_client.dart';
import 'package:shonenx/core/utils/env.dart';
import 'package:shonenx/features/tracking/domain/models/tracker_type.dart';

import 'package:shonenx/features/tracking/domain/models/tracker_credentials.dart';

class AnilistAuthenticator implements Authenticator {
  final TrackerCredentials? customCredentials;

  AnilistAuthenticator({this.customCredentials});

  static final HTTP _http = HTTP();
  static final _isDesktop = Platform.isWindows || Platform.isLinux;
  static final FlutterSecureStorage _secureStorage =
      const FlutterSecureStorage();

  static const String _codeVerifierKey = 'anilist_code_verifier';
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

  bool get _isCustom =>
      customCredentials != null && customCredentials!.clientId.isNotEmpty;

  // -----------------------------------------------------------------
  // OAuth 2.0 Authorization Code Grant with PKCE
  // -----------------------------------------------------------------
  @override
  String get redirectUri => 'anilistlogin://callback';

  @override
  String get callbackScheme => 'anilistlogin';

  @override
  String get providerName => TrackerType.anilist.name;

  @override
  List<String> get apiHosts => ['graphql.anilist.co'];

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

      // Build SHA256 code_challenge from code_verifier
      final sha256Bytes = sha256.convert(utf8.encode(codeVerifier));
      final codeChallenge = base64Url
          .encode(sha256Bytes.bytes)
          .replaceAll('=', '')
          .replaceAll('+', '-')
          .replaceAll('/', '_');

      final authParams = <String, String>{
        'response_type': 'code',
        'client_id': _clientId,
        'code_challenge': codeChallenge,
        'code_challenge_method': 'S256',
        'state': state,
        'scope': '',
        'redirect_uri': redirectUri,
      };

      final authUri =
          Uri.https('anilist.co', '/api/v2/oauth/authorize', authParams);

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
        // Fallback to in‑app WebView if the system browser cannot be opened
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

      // -----------------------------------------------------------------
      // 2️⃣  Parse the redirect URI – look for 'code' in fragment or query
      // -----------------------------------------------------------------
      final sanitizedResult = result.contains('://')
          ? result
          : result.replaceFirst(':', '://');
      final parsedUrl = Uri.parse(sanitizedResult);

      final fragmentParams =
          parsedUrl.fragment.isNotEmpty
              ? Uri.splitQueryString(parsedUrl.fragment)
              : const <String, String>{};

      final returnedState =
          parsedUrl.queryParameters['state'] ?? fragmentParams['state'];
      final code =
          parsedUrl.queryParameters['code'] ?? fragmentParams['code'];
      final error =
          parsedUrl.queryParameters['error'] ?? fragmentParams['error'];
      final errorDescription = parsedUrl.queryParameters['error_description'] ??
          fragmentParams['error_description'];

      // Validate state parameter (CSRF protection)
      final storedState = await _secureStorage.read(key: _authStateKey);
      if (returnedState != null && storedState != null && returnedState != storedState) {
        await _cleanupSecureStorage();
        throw Exception(
          'AniList Auth Error: State mismatch. Potential CSRF attack.',
        );
      }

      // Handle OAuth errors
      if (error != null && error.isNotEmpty) {
        await _cleanupSecureStorage();
        throw Exception(
          'AniList Auth Error: $error${errorDescription != null ? ' - $errorDescription' : ''}',
        );
      }

      if (code == null || code.isEmpty) {
        await _cleanupSecureStorage();
        throw Exception(
          'AniList Auth Error: Failed to obtain authorization code.',
        );
      }

      // -----------------------------------------------------------------
      // 4️⃣  Exchange the authorization code for an access token
      // -----------------------------------------------------------------
      final tokenBody = <String, dynamic>{
        'grant_type': 'authorization_code',
        'client_id': _clientId,
        'code': code,
        'code_verifier': codeVerifier,
        'redirect_uri': redirectUri,
      };
      if (_clientSecret.isNotEmpty) {
        tokenBody['client_secret'] = _clientSecret;
      }

      final bodyString = tokenBody.entries
          .map(
            (e) =>
                '${Uri.encodeComponent(e.key)}=${Uri.encodeComponent(e.value.toString())}',
          )
          .join('&');

      final tokenResponse = await _http.post(
        'https://anilist.co/api/v2/oauth/token',
        body: bodyString,
        headers: {'Content-Type': 'application/x-www-form-urlencoded'},
      );

      await _cleanupSecureStorage();

      // Handle non-2xx responses by decoding the body directly
      // (the json getter throws on non-2xx status codes)
      Map<String, dynamic> responseJson;
      try {
        responseJson =
            tokenResponse.json as Map<String, dynamic>;
      } catch (_) {
        responseJson =
            jsonDecode(tokenResponse.body) as Map<String, dynamic>;
      }

      final String? exchangedToken =
          responseJson['access_token'] ?? responseJson['token'];

      if (exchangedToken == null || exchangedToken.isEmpty) {
        final errorMsg =
            responseJson['error'] ??
            responseJson['message'] ??
            responseJson['error_description'] ??
            tokenResponse.body;
        throw Exception('AniList Auth Error: Failed to exchange token ($errorMsg).');
      }

      return exchangedToken;
    } catch (e, _) {
      await _cleanupSecureStorage();
      rethrow;
    }
  }
}
