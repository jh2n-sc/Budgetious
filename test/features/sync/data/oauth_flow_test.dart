import 'dart:convert';

import 'package:budgetious/features/sync/data/oauth_client.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _StubCallbackServer implements OAuthCallbackServer {
  _StubCallbackServer(this.onCapture);

  final OAuthCallback? Function(Uri authorizationUri) onCapture;

  @override
  Future<OAuthCallback?> captureCallback(
    Uri authorizationUri,
    OAuthClientConfig config,
  ) async =>
      onCapture(authorizationUri);
}

void main() {
  const config = OAuthClientConfig(
    clientId: 'client-id',
    authorizationEndpoint: 'https://example.com/authorize',
    tokenEndpoint: 'https://example.com/token',
    scope: 'files',
    redirectUri: 'http://localhost:8899/oauth',
  );

  test('exchanges the code with a PKCE verifier and checks state', () async {
    late http.Request tokenRequest;
    String? challenge;
    final flow = OAuthFlow(
      callbackServer: _StubCallbackServer((authorizationUri) {
        final params = authorizationUri.queryParameters;
        expect(params['code_challenge_method'], 'S256');
        expect(params['client_id'], 'client-id');
        expect(params['state'], isNotEmpty);
        challenge = params['code_challenge'];
        return OAuthCallback(code: 'auth-code', state: params['state']);
      }),
      httpClient: MockClient((request) async {
        tokenRequest = request;
        return http.Response(
          jsonEncode({
            'access_token': 'access-token',
            'refresh_token': 'refresh-token',
            'expires_in': 3600,
          }),
          200,
        );
      }),
    );

    final token = await flow.authorize(config);

    expect(token, isNotNull);
    expect(token!.accessToken, 'access-token');
    expect(token.refreshToken, 'refresh-token');
    expect(token.expiresAt, isNotNull);

    final body = Uri.splitQueryString(tokenRequest.body);
    expect(body['code'], 'auth-code');
    expect(body['grant_type'], 'authorization_code');
    expect(body['code_verifier'], isNotEmpty);

    final expectedChallenge = base64Url
        .encode(sha256.convert(ascii.encode(body['code_verifier']!)).bytes)
        .replaceAll('=', '');
    expect(challenge, expectedChallenge);
  });

  test('rejects a callback whose state does not match', () async {
    final flow = OAuthFlow(
      callbackServer: _StubCallbackServer(
        (authorizationUri) =>
            const OAuthCallback(code: 'auth-code', state: 'wrong-state'),
      ),
      httpClient: MockClient((request) async => http.Response('{}', 200)),
    );

    expect(
      () => flow.authorize(config),
      throwsA(predicate((error) => error.toString().contains('did not match'))),
    );
  });

  test('reports a provider error', () async {
    final flow = OAuthFlow(
      callbackServer: _StubCallbackServer(
        (authorizationUri) => const OAuthCallback(
          error: 'access_denied',
          errorDescription: 'The user denied the request.',
        ),
      ),
      httpClient: MockClient((request) async => http.Response('{}', 200)),
    );

    expect(
      () => flow.authorize(config),
      throwsA(
        predicate(
          (error) => error.toString().contains('The user denied the request.'),
        ),
      ),
    );
  });

  test('returns null when the user cancels', () async {
    final flow = OAuthFlow(
      callbackServer: _StubCallbackServer((authorizationUri) => null),
      httpClient: MockClient((request) async => http.Response('{}', 200)),
    );

    expect(await flow.authorize(config), isNull);
  });

  test('refuses providers without a configured client id', () async {
    final flow = OAuthFlow(
      httpClient: MockClient((request) async => http.Response('{}', 200)),
    );

    expect(
      () => flow.authorize(
        const OAuthClientConfig(
          clientId: '',
          authorizationEndpoint: 'https://example.com/authorize',
          tokenEndpoint: 'https://example.com/token',
          scope: 'files',
          redirectUri: 'http://localhost:8899/oauth',
        ),
      ),
      throwsA(isA<OAuthException>()),
    );
  });
}
