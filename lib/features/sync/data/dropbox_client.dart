import 'dart:convert';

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
