abstract class Authenticator {
  String get providerName;

  List<String> get apiHosts;

  String get redirectUri;

  String get callbackScheme;

  Future<String> performLogin();

  /// Refresh token captured by the most recent [performLogin] or refresh.
  ///
  /// Authenticators for providers that issue refresh tokens override this and
  /// [refreshAccessToken]. Providers without refresh support return `null`.
  String? get lastRefreshToken => null;

  /// Expiry of the access token captured by the most recent login/refresh.
  ///
  /// `null` means the provider did not advertise a token lifetime.
  DateTime? get lastTokenExpiresAt => null;

  /// Exchanges [refreshToken] for a fresh access token.
  ///
  /// Returns `null` when the provider does not support refresh or the refresh
  /// token was rejected. Implementations update [lastRefreshToken] and
  /// [lastTokenExpiresAt] on success.
  Future<String?> refreshAccessToken(String refreshToken) async => null;
}
