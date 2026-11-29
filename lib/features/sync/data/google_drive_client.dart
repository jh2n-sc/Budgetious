import 'package:budgetious/core/secure_storage/secure_token_store.dart';

import '../domain/cloud_provider.dart';
import 'remote_csv_store.dart';

/// Google Drive implementation of [RemoteCsvStore].
///
/// Auth shape
/// ----------
/// 1. [buildAuthorizationUri] produces a Google OAuth 2.0 consent URL
///    (`https://accounts.google.com/o/oauth2/v2/auth`) with
///    `scope=https://www.googleapis.com/auth/drive.appdata`,
///    `response_type=code`, `access_type=offline` and `prompt=consent`.
/// 2. The authorization code is exchanged at
///    `https://oauth2.googleapis.com/token`, which yields a short-lived access
///    token and a refresh token.
/// 3. Both tokens are written to [SecureTokenStore] under the
///    [CloudProvider.googleDrive] key — never to source or CSV.
///
/// REST intent (all calls use the `Authorization: Bearer <accessToken>` header)
/// --------------------------------------------------------------------------
/// * Resolve the file: `GET https://www.googleapis.com/drive/v3/files`
///   with `q=name='<fileName>' and trashed=false` and `spaces=appDataFolder`.
/// * Download: `GET https://www.googleapis.com/drive/v3/files/{id}?alt=media`.
/// * Upload: `POST https://www.googleapis.com/upload/drive/v3/files?uploadType=media`
///   to create, or `PATCH .../files/{id}?uploadType=media` to replace.
///
/// This is a transport stub: the OAuth plumbing and endpoint intent are
/// defined, but network I/O is intentionally unimplemented so unit and widget
/// tests never touch the network.
class GoogleDriveClient implements RemoteCsvStore {
  const GoogleDriveClient({required SecureTokenStore tokenStore})
    : _tokenStore = tokenStore;

  static const CloudProvider provider = CloudProvider.googleDrive;

  static const String authorizationEndpoint =
      'https://accounts.google.com/o/oauth2/v2/auth';
  static const String tokenEndpoint = 'https://oauth2.googleapis.com/token';
  static const String driveApiBase =
      'https://www.googleapis.com/drive/v3/files';
  static const String uploadApiBase =
      'https://www.googleapis.com/upload/drive/v3/files';
  static const String appDataScope =
      'https://www.googleapis.com/auth/drive.appdata';

  final SecureTokenStore _tokenStore;

  Uri buildAuthorizationUri({
    required String clientId,
    required String redirectUri,
  }) {
    return Uri.https('accounts.google.com', '/o/oauth2/v2/auth', {
      'client_id': clientId,
      'redirect_uri': redirectUri,
      'response_type': 'code',
      'scope': appDataScope,
      'access_type': 'offline',
      'prompt': 'consent',
    });
  }

  /// Whether an OAuth token is currently stored for Google Drive.
  Future<bool> isConnected() async {
    final token = await _tokenStore.readToken(provider.id);
    return token != null && token.isNotEmpty;
  }

  /// Clears the stored Google Drive OAuth token.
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
      'Google Drive $operation("$fileName") is not wired up yet. '
      'See GoogleDriveClient docs for the REST endpoints to call.',
    );
  }
}
