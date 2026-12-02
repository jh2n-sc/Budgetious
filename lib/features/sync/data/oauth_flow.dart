import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

import 'oauth_config.dart';
import 'oauth_deep_link_server.dart';
import 'oauth_loopback_server.dart';
import 'oauth_token.dart';

/// Raised when the OAuth flow fails, is cancelled, or the provider reports an
/// error. The message is safe to show to the user.
class OAuthException implements Exception {
  const OAuthException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Drives the OAuth 2.0 authorization-code flow with PKCE and exchanges the
/// code for tokens.
///
/// Desktop uses a loopback redirect in the system browser; mobile uses the
/// `budgetious://oauth` deep link.
class OAuthFlow {
  OAuthFlow({
    OAuthLoopbackServer? loopback,
    OAuthDeepLinkServer? deepLink,
    http.Client? httpClient,
  })  : _loopback = loopback ?? const OAuthLoopbackServer(),
        _deepLink = deepLink ?? const OAuthDeepLinkServer(),
        _httpClient = httpClient ?? http.Client();

  final OAuthLoopbackServer _loopback;
  final OAuthDeepLinkServer _deepLink;
  final http.Client _httpClient;

  Future<OAuthToken?> authorize(OAuthClientConfig config) async {
    if (!config.isConfigured) {
      throw const OAuthException(
        'This provider is not configured for this build. '
        'Set its OAuth client ID with --dart-define.',
      );
    }

    final state = _randomToken(24);
    final verifier = _randomToken(48);
    final challenge = _challengeFor(verifier);

    final authorizationUri = Uri.parse(config.authorizationEndpoint).replace(
      queryParameters: {
        'client_id': config.clientId,
        'redirect_uri': config.redirectUri,
        'response_type': 'code',
        'scope': config.scope,
        'state': state,
        'code_challenge': challenge,
        'code_challenge_method': 'S256',
        if (_isGoogle(config)) ...{
          'access_type': 'offline',
          'prompt': 'consent',
        },
        if (_isDropbox(config)) 'token_access_type': 'offline',
      },
    );

    final callback = config.redirectUri.startsWith('http')
        ? await _loopback.captureCallback(authorizationUri)
        : await _deepLink.captureCallback(
            authorizationUri,
            redirectUri: Uri.parse(config.redirectUri),
          );

    if (callback == null) {
      return null;
    }
    if (callback.hasError) {
      throw OAuthException(
        callback.errorDescription ?? callback.error ?? 'Authorization failed.',
      );
    }
    if (callback.state != state) {
      throw const OAuthException(
        'Authorization response did not match this request. Try again.',
      );
    }

    final code = callback.code;
    if (code == null || code.isEmpty) {
      return null;
    }

    final response = await _httpClient.post(
      Uri.parse(config.tokenEndpoint),
      headers: const {'Content-Type': 'application/x-www-form-urlencoded'},
      body: {
        'client_id': config.clientId,
        if (config.effectiveClientSecret != null)
          'client_secret': config.effectiveClientSecret!,
        'redirect_uri': config.redirectUri,
        'code': code,
        'code_verifier': verifier,
        'grant_type': 'authorization_code',
      },
    );

    if (response.statusCode != 200) {
      throw OAuthException(
        'Token exchange failed (${response.statusCode}). '
        'Check the OAuth client configuration.',
      );
    }

    return _tokenFrom(response.body);
  }

  Future<OAuthToken?> refresh({
    required OAuthClientConfig config,
    required OAuthToken token,
  }) async {
    final refreshToken = token.refreshToken;
    if (refreshToken == null || refreshToken.isEmpty) {
      return null;
    }

    final response = await _httpClient.post(
      Uri.parse(config.tokenEndpoint),
      headers: const {'Content-Type': 'application/x-www-form-urlencoded'},
      body: {
        'client_id': config.clientId,
        if (config.effectiveClientSecret != null)
          'client_secret': config.effectiveClientSecret!,
        'refresh_token': refreshToken,
        'grant_type': 'refresh_token',
      },
    );

    if (response.statusCode != 200) {
      return null;
    }

    return _tokenFrom(response.body, fallbackRefreshToken: refreshToken);
  }

  OAuthToken _tokenFrom(String body, {String? fallbackRefreshToken}) {
    Map<String, dynamic> payload;
    try {
      final decoded = jsonDecode(body);
      payload = decoded is Map<String, dynamic> ? decoded : <String, dynamic>{};
    } on FormatException {
      throw const OAuthException('The provider returned an invalid response.');
    }

    final accessToken = payload['access_token']?.toString();
    if (accessToken == null || accessToken.isEmpty) {
      throw const OAuthException(
          'The provider did not return an access token.');
    }

    final expiresIn = int.tryParse(payload['expires_in']?.toString() ?? '');
    final refreshToken = payload['refresh_token']?.toString();

    return OAuthToken(
      accessToken: accessToken,
      refreshToken: refreshToken == null || refreshToken.isEmpty
          ? fallbackRefreshToken
          : refreshToken,
      expiresAt: expiresIn == null
          ? null
          : DateTime.now().add(Duration(seconds: expiresIn)),
    );
  }

  static bool _isGoogle(OAuthClientConfig config) =>
      config.tokenEndpoint.contains('google');

  static bool _isDropbox(OAuthClientConfig config) =>
      config.tokenEndpoint.contains('dropbox');

  static String _randomToken(int byteLength) {
    final random = Random.secure();
    final bytes = List<int>.generate(byteLength, (_) => random.nextInt(256));
    return base64Url.encode(bytes).replaceAll('=', '');
  }

  static String _challengeFor(String verifier) {
    final digest = sha256.convert(ascii.encode(verifier));
    return base64Url.encode(digest.bytes).replaceAll('=', '');
  }
}
