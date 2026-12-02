import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'oauth_flow.dart';
import 'oauth_session.dart';
import 'remote_csv_codec.dart';
import 'remote_csv_store.dart';

/// Google Drive implementation of [RemoteCsvStore].
///
/// Files live in the hidden Drive `appDataFolder`, so they only exist for this
/// app. Authorization is handled by [OAuthSession]; this class only performs
/// the Drive REST calls.
class GoogleDriveClient implements RemoteCsvStore {
  GoogleDriveClient({
    required AccessTokenProvider session,
    http.Client? httpClient,
  })  : _session = session,
        _httpClient = httpClient ?? http.Client();

  static const String driveApiBase =
      'https://www.googleapis.com/drive/v3/files';
  static const String uploadApiBase =
      'https://www.googleapis.com/upload/drive/v3/files';
  static const String appDataScope =
      'https://www.googleapis.com/auth/drive.appdata';
  static const String bundleContentType = 'application/zip';

  static const String _bundleFields =
      'files(id,name,md5Checksum,modifiedTime,version)';

  final AccessTokenProvider _session;
  final http.Client _httpClient;

  @override
  Future<List<Map<String, String>>> download(String fileName) async {
    final token = await _session.accessToken();
    final fileId = await _findFileId(token, fileName);
    if (fileId == null) {
      return const [];
    }

    final bytes = await _downloadBytes(token, fileId, fileName);
    if (bytes.isEmpty) {
      return const [];
    }
    return RemoteCsvCodec.decode(utf8.decode(bytes));
  }

  @override
  Future<void> upload(
    String fileName,
    List<String> headers,
    List<Map<String, String>> rows,
  ) async {
    final token = await _session.accessToken();
    final content = utf8.encode(RemoteCsvCodec.encode(headers, rows));
    final fileId = await _findFileId(token, fileName);

    if (fileId == null) {
      final createdId = await _createFile(token, fileName);
      await _writeContent(
        token,
        createdId,
        content,
        fileName,
        contentType: 'text/csv; charset=UTF-8',
      );
    } else {
      await _writeContent(
        token,
        fileId,
        content,
        fileName,
        contentType: 'text/csv; charset=UTF-8',
      );
    }
  }

  @override
  Future<RemoteBundleMetadata?> fetchBundleMetadata(String fileName) async {
    final token = await _session.accessToken();
    final file = await _findFile(token, fileName);
    if (file == null) {
      return null;
    }
    return _metadataFrom(file);
  }

  @override
  Future<RemoteBundleDownload?> downloadBundle(String fileName) async {
    final token = await _session.accessToken();
    final file = await _findFile(token, fileName);
    if (file == null) {
      return null;
    }

    final fileId = file['id']?.toString();
    if (fileId == null || fileId.isEmpty) {
      return null;
    }

    final bytes = await _downloadBytes(token, fileId, fileName);
    return RemoteBundleDownload(
      bytes: bytes,
      metadata: _metadataFrom(file),
    );
  }

  @override
  Future<RemoteBundleMetadata?> uploadBundle(
    String fileName,
    Uint8List bytes,
  ) async {
    final token = await _session.accessToken();
    final existingId = await _findFileId(token, fileName);
    final fileId = existingId ?? await _createFile(token, fileName);

    await _writeContent(
      token,
      fileId,
      bytes,
      fileName,
      contentType: bundleContentType,
    );

    final updated = await _findFile(token, fileName);
    return updated == null ? null : _metadataFrom(updated);
  }

  Future<Uint8List> _downloadBytes(
    String token,
    String fileId,
    String fileName,
  ) async {
    final uri = Uri.parse('$driveApiBase/$fileId').replace(
      queryParameters: {'alt': 'media'},
    );
    final response = await _httpClient.get(uri, headers: _authHeaders(token));
    _check(response, 'download "$fileName"');
    return response.bodyBytes;
  }

  Future<String?> _findFileId(String token, String fileName) async {
    final file = await _findFile(token, fileName);
    if (file == null) {
      return null;
    }
    final id = file['id']?.toString();
    return id == null || id.isEmpty ? null : id;
  }

  Future<Map<String, dynamic>?> _findFile(
    String token,
    String fileName,
  ) async {
    final escaped = fileName.replaceAll(r'\', r'\\').replaceAll("'", r"\'");
    final uri = Uri.parse(driveApiBase).replace(
      queryParameters: {
        'q': "name='$escaped' and trashed=false",
        'spaces': 'appDataFolder',
        'fields': _bundleFields,
        'pageSize': '1',
      },
    );

    final response = await _httpClient.get(uri, headers: _authHeaders(token));
    _check(response, 'look up "$fileName"');

    final payload = jsonDecode(response.body) as Map<String, dynamic>;
    final files = payload['files'] as List<dynamic>? ?? const [];
    if (files.isEmpty) {
      return null;
    }
    return files.first as Map<String, dynamic>;
  }

  RemoteBundleMetadata _metadataFrom(Map<String, dynamic> file) {
    return RemoteBundleMetadata(
      revision: file['id']?.toString(),
      contentHash: file['md5Checksum']?.toString(),
      modifiedAt: DateTime.tryParse(file['modifiedTime']?.toString() ?? ''),
    );
  }

  Future<String> _createFile(String token, String fileName) async {
    final response = await _httpClient.post(
      Uri.parse(driveApiBase),
      headers: {
        ..._authHeaders(token),
        'Content-Type': 'application/json; charset=UTF-8',
      },
      body: jsonEncode({
        'name': fileName,
        'parents': ['appDataFolder'],
      }),
    );
    _check(response, 'create "$fileName"');

    final payload = jsonDecode(response.body) as Map<String, dynamic>;
    final id = payload['id']?.toString();
    if (id == null || id.isEmpty) {
      throw OAuthException(
          'Google Drive did not return an id for "$fileName".');
    }
    return id;
  }

  Future<void> _writeContent(
    String token,
    String fileId,
    List<int> content,
    String fileName, {
    required String contentType,
  }) async {
    final uri = Uri.parse('$uploadApiBase/$fileId').replace(
      queryParameters: {'uploadType': 'media'},
    );
    final response = await _httpClient.patch(
      uri,
      headers: {
        ..._authHeaders(token),
        'Content-Type': contentType,
      },
      body: content,
    );
    _check(response, 'upload "$fileName"');
  }

  Map<String, String> _authHeaders(String token) =>
      {'Authorization': 'Bearer $token'};

  void _check(http.Response response, String action) {
    if (response.statusCode == 401 || response.statusCode == 403) {
      throw const OAuthException(
        'Google Drive rejected the access token. Reconnect the account.',
      );
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(
        'Google Drive failed to $action (${response.statusCode}).',
      );
    }
  }
}
