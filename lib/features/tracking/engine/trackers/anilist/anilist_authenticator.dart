import 'dart:convert';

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

  bool get _hasSecret => _clientSecret.trim().isNotEmpty;

  // -----------------------------------------------------------------
  // OAuth 2.0 Authorization Code Grant (with PKCE optional; Anilist
  // currently accepts code grant without code_verifier for public
  // clients, but we keep the flow simple).
  // -----------------------------------------------------------------
  @override
  String get redirectUri => 'anilistlogin://callback';

  @override
  String get callbackScheme => 'anilistlogin';

  @override
  String get providerName => TrackerType.anilist.name;

  @override
  List<String> get apiHosts => ['graphql.anilist.co'];

  @override
  Future<String> performLogin() async {
    // -----------------------------------------------------------------
    // 1️⃣  Build the authorize URL using the Authorization Code flow.
    // -----------------------------------------------------------------
    final authParams = <String, String>{
      'client_id': _clientId,
      'response_type': 'code',
      'redirect_uri': redirectUri,
    };

    final url = Uri.https('anilist.co', '/api/v2/oauth/authorize', authParams);

    String result;
    try {
      result = await FlutterWebAuth2.authenticate(
        url: url.toString(),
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
          url: url.toString(),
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
    // 2️⃣  Parse the redirect URI – look for ‘code’ in fragment or query
    // -----------------------------------------------------------------
    final sanitizedResult = result.contains('://')
        ? result
        : result.replaceFirst(':', '://');
    final uri = Uri.parse(sanitizedResult);

    final fragmentParams = uri.fragment.isNotEmpty
        ? Uri.splitQueryString(uri.fragment)
        : const <String, String>{};

    // Check for error in redirect
    final error = uri.queryParameters['error'] ?? fragmentParams['error'];
    final errorDescription =
        uri.queryParameters['error_description'] ?? fragmentParams['error_description'];
    if (error != null && error.isNotEmpty) {
      throw Exception(
        'AniList Auth Error: $error${errorDescription != null ? ' ($errorDescription)' : ''}',
      );
    }

    // -----------------------------------------------------------------
    // 3️⃣  Extract the authorization code
    // -----------------------------------------------------------------
    String? code;
    if (fragmentParams['code'] != null) {
      code = fragmentParams['code'];
    } else {
      code = uri.queryParameters['code'];
    }
    if (code == null || code.isEmpty) {
      throw Exception(
          'AniList Auth Error: Failed to obtain authorization code.');
    }

    // -----------------------------------------------------------------
    // 4️⃣  Exchange the authorization code for an access token
    // -----------------------------------------------------------------
    final tokenBody = <String, dynamic>{
      'grant_type': 'authorization_code',
      'client_id': _clientId,
      'code': code,
      'redirect_uri': redirectUri,
    };
    if (_clientSecret.isNotEmpty) {
      tokenBody['client_secret'] = _clientSecret;
    }

    final tokenResponse = await _http.post(
      'https://anilist.co/api/v2/oauth/token',
      body: tokenBody,
      headers: {
        "Content-Type": "application/json",
        "Accept": "application/json",
      },
    );

    final String? exchangedToken =
        tokenResponse.json?['access_token'] ?? tokenResponse.json?['token'];

    if (exchangedToken == null || exchangedToken.isEmpty) {
      final err =
          tokenResponse.json?['message'] ?? tokenResponse.json?['error'] ?? tokenResponse.body;
      throw Exception('AniList Auth Error: Failed to exchange token ($err).');
    }

    return exchangedToken;
  }
}
