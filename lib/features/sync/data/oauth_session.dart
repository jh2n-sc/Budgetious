import 'package:budgetious/core/secure_storage/secure_token_store.dart';

import '../domain/cloud_provider.dart';
import 'oauth_config.dart';
import 'oauth_flow.dart';
import 'oauth_token.dart';
import 'remote_csv_store.dart';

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
