import 'dart:convert';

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
}
