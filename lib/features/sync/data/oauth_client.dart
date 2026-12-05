import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:budgetious/core/secure_storage/secure_token_store.dart';
import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

import '../domain/cloud_provider.dart';
import 'oauth_deep_link_server.dart';
import 'oauth_loopback_server.dart';
import 'remote_csv_store.dart';

/// Raised when the OAuth flow fails, is cancelled, or the provider reports an
/// error. The message is safe to show to the user.
class OAuthException implements Exception {
  const OAuthException(this.message);

  final String message;

  @override
  String toString() => message;
}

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

/// The redirect parameters captured after a provider sends the browser
/// (or deep link) back to Budgetious.
class OAuthCallback {
  const OAuthCallback({
    this.code,
    this.state,
    this.error,
    this.errorDescription,
  });

  final String? code;
  final String? state;
  final String? error;
  final String? errorDescription;

  bool get hasError => error != null;

  /// Reads a provider redirect.
  ///
  /// [codeParameterNames] lets a provider that spells its authorization code
  /// differently (Dropbox accepts `oauth_token`) stay declarative on
  /// [OAuthClientConfig] instead of branching here.
  factory OAuthCallback.fromUri(
    Uri redirect, {
    List<String> codeParameterNames = const ['code'],
  }) {
    final params = redirect.queryParameters;
    String? code;
    for (final name in codeParameterNames) {
      final value = params[name];
      if (value != null && value.isNotEmpty) {
        code = value;
        break;
      }
    }
    return OAuthCallback(
      code: code,
      state: params['state'],
      error: params['error'],
      errorDescription: params['error_description'],
    );
  }
}

/// Immutable OAuth parameters for one cloud provider.
///
/// Everything a provider does differently during authorization, redirect
/// handling, and token exchange is expressed here as data, so [OAuthFlow] never
/// inspects vendor host names.
class OAuthClientConfig {
  const OAuthClientConfig({
    required this.clientId,
    required this.authorizationEndpoint,
    required this.tokenEndpoint,
    required this.scope,
    required this.redirectUri,
    this.clientSecret,
    this.extraAuthorizationParams = const <String, String>{},
    this.callbackCodeParameters = const <String>['code'],
  });

  final String clientId;
  final String? clientSecret;
  final String authorizationEndpoint;
  final String tokenEndpoint;
  final String scope;
  final String redirectUri;

  /// Provider-specific authorization query parameters, appended verbatim to the
  /// authorization URI (for example Google's `access_type: 'offline'`).
  final Map<String, String> extraAuthorizationParams;

  /// Query parameter names that may carry the authorization code on the
  /// redirect, in priority order.
  final List<String> callbackCodeParameters;

  bool get isConfigured => clientId.isNotEmpty;

  /// Desktop keeps the redirect on a loopback HTTP listener; mobile uses a
  /// custom-scheme deep link.
  bool get usesLoopbackRedirect => redirectUri.startsWith('http');

  String? get effectiveClientSecret =>
      clientSecret == null || clientSecret!.isEmpty ? null : clientSecret;
}

/// Build-time OAuth credentials and the per-provider client settings.
///
/// Client IDs (and optional secrets) are supplied at build time with
/// `--dart-define` so they never live in source. The matching redirect URI must
/// be registered in the provider's developer console.
abstract final class OAuthConfig {
  static const String googleClientId = String.fromEnvironment(
    'GOOGLE_CLIENT_ID',
  );
  static const String googleClientSecret = String.fromEnvironment(
    'GOOGLE_CLIENT_SECRET',
  );
  static const String dropboxClientId = String.fromEnvironment(
    'DROPBOX_CLIENT_ID',
  );
  static const String dropboxClientSecret = String.fromEnvironment(
    'DROPBOX_CLIENT_SECRET',
  );

  static const String loopbackRedirectUri = 'http://localhost:8899/oauth';
  static const String mobileRedirectUri = 'budgetious://oauth';

  static bool get _isMobile => Platform.isAndroid || Platform.isIOS;

  static String get redirectUri =>
      _isMobile ? mobileRedirectUri : loopbackRedirectUri;

  /// Computes Google's reversed-client-ID scheme (e.g.
  /// `com.googleusercontent.apps.123-abc`) from a Google OAuth client ID.
  static String? googleReversedClientIdScheme(String clientId) {
    if (clientId.isEmpty || !clientId.endsWith('.apps.googleusercontent.com')) {
      return null;
    }
    return clientId.split('.').reversed.join('.');
  }

  static String get googleMobileRedirectUri {
    final reversed = googleReversedClientIdScheme(googleClientId);
    return reversed == null ? mobileRedirectUri : '$reversed:/oauth2redirect';
  }

  static String redirectUriFor(CloudProvider provider) {
    if (!provider.isOAuth) {
      throw UnsupportedError('Local folder sync does not use OAuth.');
    }
    if (!_isMobile) {
      return loopbackRedirectUri;
    }
    return switch (provider) {
      CloudProvider.localFolder => throw UnsupportedError(
          'Local folder sync does not use OAuth.',
        ),
      CloudProvider.googleDrive => googleMobileRedirectUri,
      CloudProvider.dropbox => mobileRedirectUri,
    };
  }

  /// The OAuth client settings for [provider].
  static OAuthClientConfig forProvider(CloudProvider provider) {
    return switch (provider) {
      CloudProvider.localFolder => throw UnsupportedError(
          'Local folder sync does not use OAuth.',
        ),
      CloudProvider.googleDrive => OAuthClientConfig(
          clientId: googleClientId,
          clientSecret: googleClientSecret.isEmpty ? null : googleClientSecret,
          authorizationEndpoint: 'https://accounts.google.com/o/oauth2/v2/auth',
          tokenEndpoint: 'https://oauth2.googleapis.com/token',
          scope: 'https://www.googleapis.com/auth/drive.appdata',
          redirectUri: redirectUriFor(CloudProvider.googleDrive),
          extraAuthorizationParams: const {
            'access_type': 'offline',
            'prompt': 'consent',
          },
        ),
      CloudProvider.dropbox => OAuthClientConfig(
          clientId: dropboxClientId,
          clientSecret:
              dropboxClientSecret.isEmpty ? null : dropboxClientSecret,
          authorizationEndpoint: 'https://www.dropbox.com/oauth2/authorize',
          tokenEndpoint: 'https://api.dropboxapi.com/oauth2/token',
          scope: 'files.content.read files.content.write',
          redirectUri: redirectUriFor(CloudProvider.dropbox),
          extraAuthorizationParams: const {'token_access_type': 'offline'},
          callbackCodeParameters: const ['code', 'oauth_token'],
        ),
    };
  }
}

/// Catches the provider redirect while an interactive authorization is open.
///
/// The two real adapters are [OAuthLoopbackServer] (desktop) and
/// [OAuthDeepLinkServer] (mobile); tests supply their own implementation.
abstract interface class OAuthCallbackServer {
  Future<OAuthCallback?> captureCallback(
    Uri authorizationUri,
    OAuthClientConfig config,
  );
}

/// Picks the platform adapter for [config]'s redirect shape.
OAuthCallbackServer callbackServerFor(OAuthClientConfig config) =>
    config.usesLoopbackRedirect
        ? const OAuthLoopbackServer()
        : const OAuthDeepLinkServer();

/// Drives the OAuth 2.0 authorization-code flow with PKCE and exchanges the
/// code for tokens.
///
/// Desktop uses a loopback redirect in the system browser; mobile uses the
/// `budgetious://oauth` deep link.
class OAuthFlow {
  OAuthFlow({OAuthCallbackServer? callbackServer, http.Client? httpClient})
      : _callbackServer = callbackServer,
        _httpClient = httpClient ?? http.Client();

  final OAuthCallbackServer? _callbackServer;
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
      queryParameters: <String, String>{
        'client_id': config.clientId,
        'redirect_uri': config.redirectUri,
        'response_type': 'code',
        'scope': config.scope,
        'state': state,
        'code_challenge': challenge,
        'code_challenge_method': 'S256',
        ...config.extraAuthorizationParams,
      },
    );

    final server = _callbackServer ?? callbackServerFor(config);
    final callback = await server.captureCallback(authorizationUri, config);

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
        'The provider did not return an access token.',
      );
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

/// Supplies a valid access token to remote stores.
abstract interface class AccessTokenProvider {
  Future<String> accessToken();
}

/// Owns the stored OAuth token for one cloud provider: authorizing, refreshing
/// expired access tokens, and clearing the token on disconnect.
class OAuthSession implements AccessTokenProvider {
  OAuthSession({
    required this.provider,
    required this.store,
    required this.flow,
    OAuthClientConfig? config,
  }) : config = config ?? OAuthConfig.forProvider(provider);

  final CloudProvider provider;
  final SecureTokenStore store;
  final OAuthFlow flow;
  final OAuthClientConfig config;

  /// Runs the interactive authorization and persists the resulting token.
  ///
  /// Returns `false` when the user cancelled or the provider sent no code.
  Future<bool> connect() async {
    final token = await flow.authorize(config);
    if (token == null) {
      return false;
    }
    await _save(token);
    return true;
  }

  Future<bool> isConnected() async {
    final raw = await store.readToken(provider.id);
    return raw != null && raw.isNotEmpty;
  }

  Future<void> disconnect() => store.deleteToken(provider.id);

  @override
  Future<String> accessToken() async {
    final raw = await store.readToken(provider.id);
    if (raw == null || raw.isEmpty) {
      throw const OfflineException();
    }

    var token = _parse(raw);
    if (token.isExpired) {
      final refreshed = await flow.refresh(config: config, token: token);
      if (refreshed == null) {
        throw const OAuthException(
          'Your cloud session expired. Reconnect the account and try again.',
        );
      }
      token = refreshed;
      await _save(token);
    }

    return token.accessToken;
  }

  Future<void> _save(OAuthToken token) =>
      store.writeToken(provider.id, token.toJson());

  OAuthToken _parse(String raw) {
    try {
      return OAuthToken.fromJson(raw);
    } catch (_) {
      // Tokens written before JSON storage was introduced were raw strings.
      return OAuthToken(accessToken: raw);
    }
  }
}
