import 'dart:convert';
import 'dart:typed_data';

import 'package:budgetious/features/sync/data/dropbox_client.dart';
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

  test('a missing remote file downloads as empty', () async {
    final client = DropboxClient(
      session: const _FakeTokens(),
      httpClient: MockClient((request) async {
        expect(request.headers['Dropbox-API-Arg'], contains('budgets.csv'));
        return http.Response('', 409);
      }),
    );

    expect(await client.download('budgets.csv'), isEmpty);
  });

  test('download decodes CSV bytes', () async {
    final client = DropboxClient(
      session: const _FakeTokens(),
      httpClient: MockClient((request) async {
        return http.Response('id,name\n1,Food\n', 200);
      }),
    );

    expect(await client.download('budgets.csv'), [
      {'id': '1', 'name': 'Food'},
    ]);
  });

  test('upload ensures the folder and writes CSV content', () async {
    final requests = <http.Request>[];
    final client = DropboxClient(
      session: const _FakeTokens(),
      httpClient: MockClient((request) async {
        requests.add(request);
        if (request.url.path.endsWith('create_folder_v2')) {
          return http.Response('', 409);
        }
        return http.Response('{}', 200);
      }),
    );

    await client.upload('budgets.csv', headers, rows);

    expect(requests, hasLength(2));
    final upload = requests.last;
    final arg = jsonDecode(upload.headers['Dropbox-API-Arg']!) as Map;
    expect(arg['path'], '/budgetious/budgets.csv');
    expect(arg['mode'], 'overwrite');
    expect(utf8.decode(upload.bodyBytes), 'id,name\n1,Food');
  });

  test('rejected tokens surface a reconnect message', () async {
    final client = DropboxClient(
      session: const _FakeTokens(),
      httpClient: MockClient((request) async => http.Response('', 401)),
    );

    expect(
      () => client.download('budgets.csv'),
      throwsA(predicate((error) => error.toString().contains('Reconnect'))),
    );
  });

  group('bundle', () {
    test('fetchBundleMetadata returns null on path/not_found (409)', () async {
      final client = DropboxClient(
        session: const _FakeTokens(),
        httpClient: MockClient((request) async {
          expect(request.url.path, endsWith('get_metadata'));
          return http.Response('', 409);
        }),
      );

      expect(
        await client.fetchBundleMetadata('budgetious_sync.zip'),
        isNull,
      );
    });

    test('fetchBundleMetadata maps Dropbox metadata fields', () async {
      final client = DropboxClient(
        session: const _FakeTokens(),
        httpClient: MockClient((request) async {
          return http.Response(
            jsonEncode({
              'rev': 'rev-1',
              'content_hash': 'hash-1',
              'server_modified': '2026-05-01T12:00:00Z',
            }),
            200,
          );
        }),
      );

      final metadata = await client.fetchBundleMetadata('budgetious_sync.zip');
      expect(metadata, isNotNull);
      expect(metadata!.revision, 'rev-1');
      expect(metadata.contentHash, 'hash-1');
      expect(metadata.modifiedAt, DateTime.utc(2026, 5, 1, 12));
    });

    test('downloadBundle returns null on 409', () async {
      final client = DropboxClient(
        session: const _FakeTokens(),
        httpClient: MockClient((request) async => http.Response('', 409)),
      );

      expect(await client.downloadBundle('budgetious_sync.zip'), isNull);
    });

    test('downloadBundle parses bytes and the result header', () async {
      final client = DropboxClient(
        session: const _FakeTokens(),
        httpClient: MockClient((request) async {
          return http.Response.bytes(
            [1, 2, 3],
            200,
            headers: {
              'Dropbox-API-Result': jsonEncode({
                'rev': 'rev-2',
                'content_hash': 'hash-2',
                'server_modified': '2026-06-01T08:00:00Z',
              }),
            },
          );
        }),
      );

      final download = await client.downloadBundle('budgetious_sync.zip');
      expect(download, isNotNull);
      expect(download!.bytes, [1, 2, 3]);
      expect(download.metadata?.revision, 'rev-2');
      expect(download.metadata?.contentHash, 'hash-2');
    });

    test('uploadBundle overwrites and maps the JSON response', () async {
      final requests = <http.Request>[];
      final client = DropboxClient(
        session: const _FakeTokens(),
        httpClient: MockClient((request) async {
          requests.add(request);
          if (request.url.path.endsWith('create_folder_v2')) {
            return http.Response('', 409);
          }
          return http.Response(
            jsonEncode({
              'rev': 'rev-3',
              'content_hash': 'hash-3',
              'server_modified': '2026-07-01T00:00:00Z',
            }),
            200,
          );
        }),
      );

      final metadata = await client.uploadBundle(
        'budgetious_sync.zip',
        Uint8List.fromList([9, 8, 7]),
      );

      expect(metadata?.revision, 'rev-3');
      final upload = requests.last;
      final arg = jsonDecode(upload.headers['Dropbox-API-Arg']!) as Map;
      expect(arg['path'], '/budgetious/budgetious_sync.zip');
      expect(arg['mode'], 'overwrite');
      expect(upload.bodyBytes, [9, 8, 7]);
    });
  });
}
