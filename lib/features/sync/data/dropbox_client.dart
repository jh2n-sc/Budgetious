import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'oauth_flow.dart';
import 'oauth_session.dart';
import 'remote_csv_codec.dart';
import 'remote_csv_store.dart';

/// Dropbox implementation of [RemoteCsvStore] (Dropbox API v2).
///
/// Files live in `/budgetious`. Authorization is handled by [OAuthSession];
/// this class only performs the Dropbox content API calls.
class DropboxClient implements RemoteCsvStore {
  DropboxClient({required AccessTokenProvider session, http.Client? httpClient})
      : _session = session,
        _httpClient = httpClient ?? http.Client();

  static const String authorizationEndpoint =
      'https://www.dropbox.com/oauth2/authorize';
  static const String downloadEndpoint =
      'https://content.dropboxapi.com/2/files/download';
  static const String uploadEndpoint =
      'https://content.dropboxapi.com/2/files/upload';
  static const String getMetadataEndpoint =
      'https://api.dropboxapi.com/2/files/get_metadata';
  static const String createFolderEndpoint =
      'https://api.dropboxapi.com/2/files/create_folder_v2';
  static const String remoteFolder = '/budgetious';

  final AccessTokenProvider _session;
  final http.Client _httpClient;

  @override
  Future<List<Map<String, String>>> download(String fileName) async {
    final token = await _session.accessToken();
    final response = await _httpClient.post(
      Uri.parse(downloadEndpoint),
      headers: {
        'Authorization': 'Bearer $token',
        'Dropbox-API-Arg': jsonEncode({'path': _pathFor(fileName)}),
      },
    );

    if (response.statusCode == 409) {
      // The file does not exist remotely yet: treat it as an empty file.
      return const [];
    }
    _check(response, 'download "$fileName"');

    if (response.bodyBytes.isEmpty) {
      return const [];
    }
    return RemoteCsvCodec.decode(utf8.decode(response.bodyBytes));
  }

  @override
  Future<void> upload(
    String fileName,
    List<String> headers,
    List<Map<String, String>> rows,
  ) async {
    final token = await _session.accessToken();
    await _ensureFolder(token);

    final content = utf8.encode(RemoteCsvCodec.encode(headers, rows));
    final response = await _httpClient.post(
      Uri.parse(uploadEndpoint),
      headers: {
        'Authorization': 'Bearer $token',
        'Dropbox-API-Arg': jsonEncode({
          'path': _pathFor(fileName),
          'mode': 'overwrite',
          'mute': true,
        }),
        'Content-Type': 'application/octet-stream',
      },
      body: content,
    );
    _check(response, 'upload "$fileName"');
  }

  @override
  Future<RemoteBundleMetadata?> fetchBundleMetadata(String fileName) async {
    final token = await _session.accessToken();
    final response = await _httpClient.post(
      Uri.parse(getMetadataEndpoint),
      headers: {
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({'path': _pathFor(fileName)}),
    );

    if (response.statusCode == 409) {
      return null;
    }
    _check(response, 'look up "$fileName"');

    final payload = jsonDecode(response.body);
    if (payload is! Map<String, dynamic>) {
      return null;
    }
    return _metadataFrom(payload);
  }

  @override
  Future<RemoteBundleDownload?> downloadBundle(String fileName) async {
    final token = await _session.accessToken();
    final response = await _httpClient.post(
      Uri.parse(downloadEndpoint),
      headers: {
        'Authorization': 'Bearer $token',
        'Dropbox-API-Arg': jsonEncode({'path': _pathFor(fileName)}),
      },
    );

    if (response.statusCode == 409) {
      return null;
    }
    _check(response, 'download "$fileName"');

    return RemoteBundleDownload(
      bytes: response.bodyBytes,
      metadata: _metadataFromHeader(response),
    );
  }

  @override
  Future<RemoteBundleMetadata?> uploadBundle(
    String fileName,
    Uint8List bytes,
  ) async {
    final token = await _session.accessToken();
    await _ensureFolder(token);

    final response = await _httpClient.post(
      Uri.parse(uploadEndpoint),
      headers: {
        'Authorization': 'Bearer $token',
        'Dropbox-API-Arg': jsonEncode({
          'path': _pathFor(fileName),
          'mode': 'overwrite',
          'mute': true,
        }),
        'Content-Type': 'application/octet-stream',
      },
      body: bytes,
    );
    _check(response, 'upload "$fileName"');

    if (response.body.isEmpty) {
      return null;
    }
    final payload = jsonDecode(response.body);
    if (payload is! Map<String, dynamic>) {
      return null;
    }
    return _metadataFrom(payload);
  }

  Future<void> _ensureFolder(String token) async {
    final response = await _httpClient.post(
      Uri.parse(createFolderEndpoint),
      headers: {
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({'path': remoteFolder, 'autorename': false}),
    );

    // 409 means the folder already exists, which is the normal case.
    if (response.statusCode == 409) {
      return;
    }
    _check(response, 'create the $remoteFolder folder');
  }

  RemoteBundleMetadata _metadataFrom(Map<String, dynamic> payload) {
    return RemoteBundleMetadata(
      revision: payload['rev']?.toString(),
      contentHash: payload['content_hash']?.toString(),
      modifiedAt:
          DateTime.tryParse(payload['server_modified']?.toString() ?? ''),
    );
  }

  RemoteBundleMetadata? _metadataFromHeader(http.BaseResponse response) {
    final raw = response.headers['dropbox-api-result'] ??
        response.headers['Dropbox-API-Result'];
    if (raw == null || raw.isEmpty) {
      return null;
    }
    final payload = jsonDecode(raw);
    if (payload is! Map<String, dynamic>) {
      return null;
    }
    return _metadataFrom(payload);
  }

  String _pathFor(String fileName) => '$remoteFolder/$fileName';

  void _check(http.Response response, String action) {
    if (response.statusCode == 401) {
      throw const OAuthException(
        'Dropbox rejected the access token. Reconnect the account.',
      );
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('Dropbox failed to $action (${response.statusCode}).');
    }
  }
}
