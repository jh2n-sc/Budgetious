import 'dart:convert';

/// OAuth access/refresh token pair stored as JSON in [SecureTokenStore].
class OAuthToken {
  const OAuthToken({
    required this.accessToken,
    this.refreshToken,
    this.expiresAt,
  });

  final String accessToken;
  final String? refreshToken;
  final DateTime? expiresAt;

  bool get isExpired {
    final expiry = expiresAt;
    return expiry != null && DateTime.now().isAfter(expiry);
  }

  String toJson() => jsonEncode({
        'access_token': accessToken,
        'refresh_token': refreshToken,
        'expires_at': expiresAt?.toIso8601String(),
      });

  factory OAuthToken.fromJson(String raw) {
    final map = jsonDecode(raw) as Map<String, dynamic>;
    final expiry = map['expires_at']?.toString();
    return OAuthToken(
      accessToken: map['access_token'] as String? ?? '',
      refreshToken: map['refresh_token'] as String?,
      expiresAt: expiry == null ? null : DateTime.tryParse(expiry),
    );
  }
}
