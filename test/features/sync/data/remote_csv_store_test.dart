import 'dart:typed_data';

import 'package:budgetious/features/sync/data/remote_csv_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockRemoteCsvStore extends Mock implements RemoteCsvStore {}

void main() {
  late MockRemoteCsvStore store;

  setUp(() {
    store = MockRemoteCsvStore();
  });

  test('download returns remote rows', () async {
    final rows = [
      {'id': 'a', 'updatedAt': '2024-01-01T00:00:00Z'},
    ];
    when(() => store.download('budgets.csv')).thenAnswer((_) async => rows);

    expect(await store.download('budgets.csv'), rows);
    verify(() => store.download('budgets.csv')).called(1);
  });

  test('download propagates failures', () async {
    when(() => store.download('expenses.csv'))
        .thenAnswer((_) async => throw const OfflineException());

    await expectLater(
      store.download('expenses.csv'),
      throwsA(isA<OfflineException>()),
    );
  });

  test('upload forwards headers and rows', () async {
    const headers = ['id', 'updatedAt'];
    final rows = [
      {'id': 'a', 'updatedAt': '2024-01-01T00:00:00Z'},
    ];
    when(() => store.upload('expenses.csv', headers, rows))
        .thenAnswer((_) async {});

    await store.upload('expenses.csv', headers, rows);

    verify(() => store.upload('expenses.csv', headers, rows)).called(1);
  });

  test('fetchBundleMetadata returns null when the bundle is absent', () async {
    when(() => store.fetchBundleMetadata('budgetious_sync.zip'))
        .thenAnswer((_) async => null);

    expect(await store.fetchBundleMetadata('budgetious_sync.zip'), isNull);
  });

  test(
    'fetchBundleMetadata exposes revision, hash and modified time',
    () async {
      final metadata = RemoteBundleMetadata(
        revision: 'rev-1',
        contentHash: 'hash-1',
        modifiedAt: DateTime.utc(2026, 5, 1),
      );
      when(() => store.fetchBundleMetadata('budgetious_sync.zip'))
          .thenAnswer((_) async => metadata);

      final result = await store.fetchBundleMetadata('budgetious_sync.zip');
      expect(result?.revision, 'rev-1');
      expect(result?.contentHash, 'hash-1');
      expect(result?.modifiedAt, DateTime.utc(2026, 5, 1));
    },
  );

  test('downloadBundle returns bytes and metadata', () async {
    final download = RemoteBundleDownload(
      bytes: Uint8List.fromList([1, 2, 3]),
      metadata: const RemoteBundleMetadata(revision: 'rev-2'),
    );
    when(() => store.downloadBundle('budgetious_sync.zip'))
        .thenAnswer((_) async => download);

    final result = await store.downloadBundle('budgetious_sync.zip');
    expect(result?.bytes, [1, 2, 3]);
    expect(result?.metadata?.revision, 'rev-2');
  });

  test('uploadBundle forwards bytes and returns metadata', () async {
    final bytes = Uint8List.fromList([9, 8, 7]);
    when(() => store.uploadBundle('budgetious_sync.zip', bytes))
        .thenAnswer((_) async => const RemoteBundleMetadata(revision: 'rev-3'));

    final metadata = await store.uploadBundle('budgetious_sync.zip', bytes);

    expect(metadata?.revision, 'rev-3');
    verify(() => store.uploadBundle('budgetious_sync.zip', bytes)).called(1);
  });
}
