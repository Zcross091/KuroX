import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter_web_auth_2/flutter_web_auth_2.dart';
import 'package:shonenx/core/network/auth/authenticator.dart';
import 'package:shonenx/core/network/http_client.dart';
import 'package:shonenx/features/tracking/domain/models/tracker_credentials.dart';
import 'package:shonenx/features/tracking/domain/models/tracker_type.dart';

class TraktAuthenticator implements Authenticator {
  final TrackerCredentials? customCredentials;

  TraktAuthenticator({this.customCredentials});

  static final HTTP _http = HTTP();
  static bool get _isDesktop => Platform.isWindows || Platform.isLinux;

  // Standard public client credentials for ShonenX (or user provided custom)
  String get _clientId =>
      customCredentials?.trimmedClientId.isNotEmpty == true
          ? customCredentials!.trimmedClientId
          : '030ef1d48c8b417c8052aa8bc0d9eb4f40f0c0587d1591880ca0eb65851725cf';

  String get _clientSecret =>
      customCredentials?.trimmedClientSecret.isNotEmpty == true
          ? customCredentials!.trimmedClientSecret
          : '4cefa94b7e9e62cf03b9b0098f98bc5bb10c14b3017a493a778cba22cf551ee6';

  String? _refreshToken;
  DateTime? _expiresAt;

  @override
  String? get lastRefreshToken => _refreshToken;

  @override
  DateTime? get lastTokenExpiresAt => _expiresAt;

  @override
  String get redirectUri => 'shonenx://callback';

  @override
  String get callbackScheme => 'shonenx';

  @override
  String get providerName => TrackerType.trakt.name;

  @override
  List<String> get apiHosts => ['api.trakt.tv'];

  static String _generateVerifier() {
    const chars =
        'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._~';
    final random = Random.secure();
    return List.generate(
      96,
      (_) => chars[random.nextInt(chars.length)],
    ).join();
  }

  static String _challengeFor(String verifier) {
    final digest = sha256.convert(utf8.encode(verifier));
    return base64Url.encode(digest.bytes).replaceAll('=', '');
  }

  Map<String, String> get _apiHeaders => {
    'Content-Type': 'application/json',
    'Accept': 'application/json',
    'trakt-api-version': '2',
    'trakt-api-key': _clientId,
  };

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

  Future<String> _exchangeToken(Map<String, dynamic> body) async {
    final tokenResponse = await _http.post(
      'https://api.trakt.tv/oauth/token',
      body: body,
      headers: _apiHeaders,
    );

    final json = tokenResponse.json;
    final String? accessToken = json is Map
        ? json['access_token']?.toString()
        : null;

    if (accessToken == null || accessToken.isEmpty) {
      final err = json is Map
          ? (json['error_description'] ?? json['error'])
          : tokenResponse.body;
      throw Exception(
        'Trakt Auth Error: Failed to exchange token${err != null ? ' ($err)' : ''}.',
      );
    }

    _captureSession(Map<String, dynamic>.from(json as Map));
    return accessToken;
  }

  @override
  Future<String> performLogin() async {
    final verifier = _generateVerifier();
    final challenge = _challengeFor(verifier);

    final url = Uri.https('trakt.tv', '/oauth/authorize', {
      'response_type': 'code',
      'client_id': _clientId,
      'redirect_uri': redirectUri,
      'code_challenge': challenge,
      'code_challenge_method': 'S256',
    });

    final result = await FlutterWebAuth2.authenticate(
      url: url.toString(),
      callbackUrlScheme: callbackScheme,
      options: FlutterWebAuth2Options(
        preferEphemeral: false,
        // Windows/Linux only support http://localhost callbacks for the system
        // browser, so the in-app webview is required for the custom scheme.
        useWebview: _isDesktop,
      ),
    );

    final code = Uri.parse(result).queryParameters['code'];

    if (code == null || code.isEmpty) {
      throw Exception('Trakt Auth Error: Failed to get authorization code.');
    }

    return _exchangeToken({
      'grant_type': 'authorization_code',
      'client_id': _clientId,
      'client_secret': _clientSecret,
      'redirect_uri': redirectUri,
      'code': code,
      'code_verifier': verifier,
    });
  }

  @override
  Future<String?> refreshAccessToken(String refreshToken) async {
    try {
      return await _exchangeToken({
        'grant_type': 'refresh_token',
        'refresh_token': refreshToken,
        'client_id': _clientId,
        'client_secret': _clientSecret,
        'redirect_uri': redirectUri,
      });
    } catch (_) {
      return null;
    }
  }
}
