import 'package:budgetious/core/secure_storage/secure_token_store.dart';

import '../domain/cloud_provider.dart';
import 'remote_csv_store.dart';

/// Dropbox implementation of [RemoteCsvStore] (Dropbox API v2).
///
/// Auth shape
/// ----------
/// 1. [buildAuthorizationUri] produces a Dropbox OAuth 2.0 consent URL
///    (`https://www.dropbox.com/oauth2/authorize`) with
///    `token_access_type=offline` and `response_type=code`.
/// 2. The authorization code is exchanged at
///    `https://api.dropboxapi.com/oauth2/token`, which yields an access token
///    and a refresh token.
/// 3. Both tokens are written to [SecureTokenStore] under the
///    [CloudProvider.dropbox] key — never to source or CSV.
///
/// REST intent (all calls use the `Authorization: Bearer <accessToken>` header)
/// --------------------------------------------------------------------------
/// * Download: `POST https://content.dropboxapi.com/2/files/download` with the
///   `Dropbox-API-Arg: {"path": "/budgetious/<fileName>"}` header.
/// * Upload: `POST https://content.dropboxapi.com/2/files/upload` with
///   `Dropbox-API-Arg: {"path": "/budgetious/<fileName>", "mode": "overwrite"}`
///   and `Content-Type: application/octet-stream`.
///
/// This is a transport stub: the OAuth plumbing and endpoint intent are
/// defined, but network I/O is intentionally unimplemented so unit and widget
/// tests never touch the network.
class DropboxClient implements RemoteCsvStore {
  const DropboxClient({required SecureTokenStore tokenStore})
    : _tokenStore = tokenStore;

  static const CloudProvider provider = CloudProvider.dropbox;

  static const String authorizationEndpoint =
      'https://www.dropbox.com/oauth2/authorize';
  static const String tokenEndpoint = 'https://api.dropboxapi.com/oauth2/token';
  static const String downloadEndpoint =
      'https://content.dropboxapi.com/2/files/download';
  static const String uploadEndpoint =
      'https://content.dropboxapi.com/2/files/upload';
  static const String remoteFolder = '/budgetious';

  final SecureTokenStore _tokenStore;

  Uri buildAuthorizationUri({
    required String clientId,
    required String redirectUri,
  }) {
    return Uri.https('www.dropbox.com', '/oauth2/authorize', {
      'client_id': clientId,
      'redirect_uri': redirectUri,
      'response_type': 'code',
      'token_access_type': 'offline',
    });
  }

  /// Whether an OAuth token is currently stored for Dropbox.
  Future<bool> isConnected() async {
    final token = await _tokenStore.readToken(provider.id);
    return token != null && token.isNotEmpty;
  }

  /// Clears the stored Dropbox OAuth token.
  Future<void> disconnect() => _tokenStore.deleteToken(provider.id);

  @override
  Future<List<Map<String, String>>> download(String fileName) {
    return _unimplemented('download', fileName);
  }

  @override
  Future<void> upload(
    String fileName,
    List<String> headers,
    List<Map<String, String>> rows,
  ) {
    return _unimplemented('upload', fileName);
  }

  Future<T> _unimplemented<T>(String operation, String fileName) {
    throw UnimplementedError(
      'Dropbox $operation("$fileName") is not wired up yet. '
      'See DropboxClient docs for the REST endpoints to call.',
    );
  }
}
