import 'dart:convert';

import 'package:budgetious/core/secure_storage/secure_token_store.dart';
import 'package:budgetious/features/sync/data/oauth_client.dart';
import 'package:budgetious/features/sync/data/remote_csv_store.dart';
import 'package:budgetious/features/sync/domain/cloud_provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// In-memory [SecureTokenStore] so the OAuth lifecycle runs without the
/// platform keychain.
class _InMemoryTokenStore extends SecureTokenStore {
  final Map<String, String> _tokens = <String, String>{};

  @override
  Future<String?> readToken(String provider) async => _tokens[provider];

  @override
  Future<void> writeToken(String provider, String token) async {
    _tokens[provider] = token;
  }

  @override
  Future<void> deleteToken(String provider) async {
    _tokens.remove(provider);
  }
}

/// Fake platform callback listener: replays [onCapture] instead of opening a
/// browser.
class _FakeCallbackServer implements OAuthCallbackServer {
  _FakeCallbackServer(this.onCapture);

  final OAuthCallback? Function(Uri authorizationUri) onCapture;
  final List<Uri> authorizationUris = <Uri>[];

  @override
  Future<OAuthCallback?> captureCallback(
    Uri authorizationUri,
    OAuthClientConfig config,
  ) async {
    authorizationUris.add(authorizationUri);
    return onCapture(authorizationUri);
  }
}

void main() {
  const config = OAuthClientConfig(
    clientId: 'client-id',
    clientSecret: 'client-secret',
    authorizationEndpoint: 'https://auth.example.com/authorize',
    tokenEndpoint: 'https://auth.example.com/token',
    scope: 'files',
    redirectUri: 'http://localhost:8899/oauth',
    extraAuthorizationParams: <String, String>{'token_access_type': 'offline'},
  );

  OAuthCallback echoState(Uri authorizationUri) => OAuthCallback(
        code: 'auth-code',
        state: authorizationUri.queryParameters['state'],
      );

  http.Response tokenResponse({
    String accessToken = 'access-token',
    String? refreshToken = 'refresh-token',
    int expiresIn = 3600,
  }) =>
      http.Response(
        jsonEncode(<String, dynamic>{
          'access_token': accessToken,
          'refresh_token': refreshToken,
          'expires_in': expiresIn,
        }),
        200,
      );

  group('OAuthClientConfig', () {
    test('describes provider behaviour declaratively', () {
      final google = OAuthConfig.forProvider(CloudProvider.googleDrive);
      expect(google.extraAuthorizationParams['access_type'], 'offline');
      expect(google.extraAuthorizationParams['prompt'], 'consent');
      expect(google.callbackCodeParameters, const <String>['code']);

      final dropbox = OAuthConfig.forProvider(CloudProvider.dropbox);
      expect(dropbox.extraAuthorizationParams['token_access_type'], 'offline');
      expect(dropbox.callbackCodeParameters, contains('oauth_token'));

      const defaults = OAuthClientConfig(
        clientId: 'id',
        authorizationEndpoint: 'https://a.example.com/authorize',
        tokenEndpoint: 'https://a.example.com/token',
        scope: 's',
        redirectUri: 'budgetious://oauth',
      );
      expect(defaults.extraAuthorizationParams, isEmpty);
      expect(defaults.callbackCodeParameters, const <String>['code']);
      expect(defaults.usesLoopbackRedirect, isFalse);
    });

    test('reverses a standard Google OAuth client ID', () {
      expect(
        OAuthConfig.googleReversedClientIdScheme(
          '123456-abcdef.apps.googleusercontent.com',
        ),
        'com.googleusercontent.apps.123456-abcdef',
      );
    });

    test('returns null for empty or non-Google client IDs', () {
      expect(OAuthConfig.googleReversedClientIdScheme(''), isNull);
      expect(
        OAuthConfig.googleReversedClientIdScheme('custom-client-id'),
        isNull,
      );
    });
  });

  group('OAuthCallback', () {
    test('reads a standard redirect', () {
      final callback = OAuthCallback.fromUri(
        Uri.parse('budgetious://oauth?code=abc&state=xyz&error=denied'),
      );
      expect(callback.code, 'abc');
      expect(callback.state, 'xyz');
      expect(callback.error, 'denied');
      expect(callback.hasError, isTrue);
    });

    test('reads the code from a configured parameter name', () {
      final callback = OAuthCallback.fromUri(
        Uri.parse('budgetious://oauth?oauth_token=legacy-code'),
        codeParameterNames: const <String>['code', 'oauth_token'],
      );
      expect(callback.code, 'legacy-code');
    });
  });

  group('OAuthSession lifecycle', () {
    test('connect persists the token and accessToken returns it', () async {
      final store = _InMemoryTokenStore();
      final callbackServer = _FakeCallbackServer(echoState);
      final session = OAuthSession(
        provider: CloudProvider.dropbox,
        store: store,
        config: config,
        flow: OAuthFlow(
          callbackServer: callbackServer,
          httpClient: MockClient((request) async => tokenResponse()),
        ),
      );

      expect(await session.isConnected(), isFalse);
      expect(await session.connect(), isTrue);
      expect(callbackServer.authorizationUris, hasLength(1));

      expect(await session.isConnected(), isTrue);
      expect(await session.accessToken(), 'access-token');

      final stored = await store.readToken(CloudProvider.dropbox.id);
      final persisted = OAuthToken.fromJson(stored!);
      expect(persisted.accessToken, 'access-token');
      expect(persisted.refreshToken, 'refresh-token');
      expect(persisted.expiresAt, isNotNull);
    });

    test(
      'sends extraAuthorizationParams without vendor string matching',
      () async {
        final callbackServer = _FakeCallbackServer(echoState);
        final session = OAuthSession(
          provider: CloudProvider.dropbox,
          store: _InMemoryTokenStore(),
          config: config,
          flow: OAuthFlow(
            callbackServer: callbackServer,
            httpClient: MockClient((request) async => tokenResponse()),
          ),
        );

        await session.connect();

        final authorizationUri = callbackServer.authorizationUris.single;
        final params = authorizationUri.queryParameters;
        expect(params['token_access_type'], 'offline');
        expect(params['client_id'], 'client-id');
        expect(params['code_challenge_method'], 'S256');
        // The endpoint host is arbitrary; nothing here keys off a vendor name.
        expect(params.containsKey('access_type'), isFalse);
        expect(params.containsKey('prompt'), isFalse);
      },
    );

    test('refreshes an expired token and persists the new one', () async {
      final store = _InMemoryTokenStore();
      await store.writeToken(
        CloudProvider.googleDrive.id,
        OAuthToken(
          accessToken: 'stale-token',
          refreshToken: 'refresh-token',
          expiresAt: DateTime.now().subtract(const Duration(minutes: 5)),
        ).toJson(),
      );

      http.Request? refreshRequest;
      final session = OAuthSession(
        provider: CloudProvider.googleDrive,
        store: store,
        config: config,
        flow: OAuthFlow(
          callbackServer: _FakeCallbackServer(echoState),
          httpClient: MockClient((request) async {
            refreshRequest = request;
            return tokenResponse(
              accessToken: 'fresh-token',
              refreshToken: null,
            );
          }),
        ),
      );

      expect(await session.accessToken(), 'fresh-token');

      final body = Uri.splitQueryString(refreshRequest!.body);
      expect(body['grant_type'], 'refresh_token');
      expect(body['refresh_token'], 'refresh-token');

      final stored = await store.readToken(CloudProvider.googleDrive.id);
      final persisted = OAuthToken.fromJson(stored!);
      expect(persisted.accessToken, 'fresh-token');
      expect(persisted.refreshToken, 'refresh-token');
    });

    test('throws OAuthException when the refresh fails', () async {
      final store = _InMemoryTokenStore();
      await store.writeToken(
        CloudProvider.googleDrive.id,
        OAuthToken(
          accessToken: 'stale-token',
          refreshToken: 'refresh-token',
          expiresAt: DateTime.now().subtract(const Duration(minutes: 5)),
        ).toJson(),
      );

      final session = OAuthSession(
        provider: CloudProvider.googleDrive,
        store: store,
        config: config,
        flow: OAuthFlow(
          callbackServer: _FakeCallbackServer(echoState),
          httpClient: MockClient((request) async => http.Response('{}', 401)),
        ),
      );

      await expectLater(session.accessToken(), throwsA(isA<OAuthException>()));
    });

    test('disconnect clears the token', () async {
      final store = _InMemoryTokenStore();
      final session = OAuthSession(
        provider: CloudProvider.dropbox,
        store: store,
        config: config,
        flow: OAuthFlow(
          callbackServer: _FakeCallbackServer(echoState),
          httpClient: MockClient((request) async => tokenResponse()),
        ),
      );

      await session.connect();
      expect(await session.isConnected(), isTrue);

      await session.disconnect();
      expect(await session.isConnected(), isFalse);
      await expectLater(
        session.accessToken(),
        throwsA(isA<OfflineException>()),
      );
    });
  });
}
