import 'dart:convert';
import 'dart:typed_data';

import 'package:budgetious/features/sync/data/google_drive_client.dart';
import 'package:budgetious/features/sync/data/oauth_session.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _FakeTokens implements AccessTokenProvider {
  const _FakeTokens();

  @override
  Future<String> accessToken() async => 'access-token';
}

void main() {
  const headers = ['id', 'name'];
  const rows = [
    {'id': '1', 'name': 'Food'},
  ];

  test('download returns an empty list when the file does not exist', () async {
    final client = GoogleDriveClient(
      session: const _FakeTokens(),
      httpClient: MockClient((request) async {
        expect(request.url.host, 'www.googleapis.com');
        return http.Response(jsonEncode({'files': <dynamic>[]}), 200);
      }),
    );

    expect(await client.download('budgets.csv'), isEmpty);
  });

  test('download decodes CSV from the app data folder', () async {
    var calls = 0;
    final client = GoogleDriveClient(
      session: const _FakeTokens(),
      httpClient: MockClient((request) async {
        calls++;
        if (calls == 1) {
          return http.Response(
            jsonEncode({
              'files': [
                {'id': 'file-1', 'name': 'budgets.csv'},
              ],
            }),
            200,
          );
        }
        expect(request.url.queryParameters['alt'], 'media');
        return http.Response('id,name\n1,Food\n', 200);
      }),
    );

    final result = await client.download('budgets.csv');

    expect(result, [
      {'id': '1', 'name': 'Food'},
    ]);
  });

  test('upload creates the file and writes its content', () async {
    final requests = <http.Request>[];
    final client = GoogleDriveClient(
      session: const _FakeTokens(),
      httpClient: MockClient((request) async {
        requests.add(request);
        if (request.method == 'GET') {
          return http.Response(jsonEncode({'files': <dynamic>[]}), 200);
        }
        if (request.method == 'POST') {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          expect(body['parents'], ['appDataFolder']);
          return http.Response(jsonEncode({'id': 'new-file'}), 200);
        }
        expect(request.method, 'PATCH');
        expect(request.url.path, contains('/upload/drive/v3/files/new-file'));
        return http.Response('{}', 200);
      }),
    );

    await client.upload('budgets.csv', headers, rows);

    expect(requests, hasLength(3));
    final upload = requests.last;
    expect(upload.headers['Authorization'], 'Bearer access-token');
    expect(utf8.decode(upload.bodyBytes), 'id,name\n1,Food');
  });

  test('rejected tokens surface a reconnect message', () async {
    final client = GoogleDriveClient(
      session: const _FakeTokens(),
      httpClient: MockClient((request) async => http.Response('', 401)),
    );

    expect(
      () => client.download('budgets.csv'),
      throwsA(
        predicate((error) => error.toString().contains('Reconnect')),
      ),
    );
  });

  group('bundle', () {
    test('fetchBundleMetadata returns null when the file is missing', () async {
      final client = GoogleDriveClient(
        session: const _FakeTokens(),
        httpClient: MockClient((request) async {
          expect(
              request.url.queryParameters['fields'], contains('md5Checksum'));
          return http.Response(jsonEncode({'files': <dynamic>[]}), 200);
        }),
      );

      expect(
        await client.fetchBundleMetadata('budgetious_sync.zip'),
        isNull,
      );
    });

    test('fetchBundleMetadata maps Drive fields to metadata', () async {
      final client = GoogleDriveClient(
        session: const _FakeTokens(),
        httpClient: MockClient((request) async {
          return http.Response(
            jsonEncode({
              'files': [
                {
                  'id': 'file-1',
                  'name': 'budgetious_sync.zip',
                  'md5Checksum': 'abc123',
                  'modifiedTime': '2026-05-01T12:00:00.000Z',
                  'version': '7',
                },
              ],
            }),
            200,
          );
        }),
      );

      final metadata = await client.fetchBundleMetadata('budgetious_sync.zip');
      expect(metadata, isNotNull);
      expect(metadata!.revision, 'file-1');
      expect(metadata.contentHash, 'abc123');
      expect(metadata.modifiedAt, DateTime.utc(2026, 5, 1, 12));
    });

    test('downloadBundle returns bytes and metadata', () async {
      var calls = 0;
      final client = GoogleDriveClient(
        session: const _FakeTokens(),
        httpClient: MockClient((request) async {
          calls++;
          if (calls == 1) {
            return http.Response(
              jsonEncode({
                'files': [
                  {'id': 'file-1', 'name': 'budgetious_sync.zip'},
                ],
              }),
              200,
            );
          }
          expect(request.url.queryParameters['alt'], 'media');
          return http.Response.bytes([1, 2, 3], 200);
        }),
      );

      final download = await client.downloadBundle('budgetious_sync.zip');
      expect(download, isNotNull);
      expect(download!.bytes, [1, 2, 3]);
      expect(download.metadata?.revision, 'file-1');
    });

    test('downloadBundle returns null when the file is missing', () async {
      final client = GoogleDriveClient(
        session: const _FakeTokens(),
        httpClient: MockClient((request) async {
          return http.Response(jsonEncode({'files': <dynamic>[]}), 200);
        }),
      );

      expect(await client.downloadBundle('budgetious_sync.zip'), isNull);
    });

    test('uploadBundle creates the file with application/zip', () async {
      final requests = <http.Request>[];
      final client = GoogleDriveClient(
        session: const _FakeTokens(),
        httpClient: MockClient((request) async {
          requests.add(request);
          if (request.method == 'GET') {
            return http.Response(
              jsonEncode({
                'files': <dynamic>[],
              }),
              200,
            );
          }
          if (request.method == 'POST') {
            return http.Response(jsonEncode({'id': 'new-bundle'}), 200);
          }
          expect(request.method, 'PATCH');
          expect(request.headers['Content-Type'], 'application/zip');
          return http.Response('{}', 200);
        }),
      );

      await client.uploadBundle(
        'budgetious_sync.zip',
        Uint8List.fromList([9, 8, 7]),
      );

      final patch = requests.where((request) => request.method == 'PATCH');
      expect(patch, hasLength(1));
      expect(patch.single.bodyBytes, [9, 8, 7]);
    });
  });
}
