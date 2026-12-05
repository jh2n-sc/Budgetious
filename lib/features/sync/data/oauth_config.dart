import 'dart:io';

import '../domain/cloud_provider.dart';

/// OAuth client configuration for the bundled cloud providers.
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
      ),
      CloudProvider.dropbox => OAuthClientConfig(
        clientId: dropboxClientId,
        clientSecret: dropboxClientSecret.isEmpty ? null : dropboxClientSecret,
        authorizationEndpoint: 'https://www.dropbox.com/oauth2/authorize',
        tokenEndpoint: 'https://api.dropboxapi.com/oauth2/token',
        scope: 'files.content.read files.content.write',
        redirectUri: redirectUriFor(CloudProvider.dropbox),
      ),
    };
  }
}

/// Immutable OAuth parameters for one cloud provider.
class OAuthClientConfig {
  const OAuthClientConfig({
    required this.clientId,
    required this.authorizationEndpoint,
    required this.tokenEndpoint,
    required this.scope,
    required this.redirectUri,
    this.clientSecret,
  });

  final String clientId;
  final String? clientSecret;
  final String authorizationEndpoint;
  final String tokenEndpoint;
  final String scope;
  final String redirectUri;

  bool get isConfigured => clientId.isNotEmpty;

  String? get effectiveClientSecret =>
      clientSecret == null || clientSecret!.isEmpty ? null : clientSecret;
}
