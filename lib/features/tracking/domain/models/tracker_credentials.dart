class TrackerCredentials {
  final String clientId;
  final String clientSecret;

  const TrackerCredentials({
    required this.clientId,
    required this.clientSecret,
  });

  /// Trimmed client ID; blank values are treated as unset.
  String get trimmedClientId => clientId.trim();

  /// Trimmed client secret; blank values are treated as unset.
  String get trimmedClientSecret => clientSecret.trim();

  bool get hasClientId => trimmedClientId.isNotEmpty;

  bool get hasClientSecret => trimmedClientSecret.isNotEmpty;

  bool get isEmpty => !hasClientId && !hasClientSecret;

  Map<String, dynamic> toMap() {
    return {
      'clientId': trimmedClientId,
      'clientSecret': trimmedClientSecret,
    };
  }

  factory TrackerCredentials.fromMap(Map<String, dynamic> map) {
    return TrackerCredentials(
      clientId: (map['clientId'] ?? '').toString().trim(),
      clientSecret: (map['clientSecret'] ?? '').toString().trim(),
    );
  }
}
