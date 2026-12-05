import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:budgetious/features/sync/data/local_folder_sync_store.dart';
import 'package:budgetious/features/sync/data/remote_csv_store.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const bundleName = 'budgetious_sync.zip';

  late Directory tempDir;
  late Directory syncFolder;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('budgetious_local_sync_');
    syncFolder = Directory('${tempDir.path}${Platform.pathSeparator}sync');
    await syncFolder.create();
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  LocalFolderSyncStore storeFor(String? folderPath) =>
      LocalFolderSyncStore(folderPath: folderPath);

  File bundleFile() =>
      File('${syncFolder.path}${Platform.pathSeparator}$bundleName');

  File tmpBundleFile() =>
      File('${syncFolder.path}${Platform.pathSeparator}.$bundleName.tmp');

  List<String> fileNames() => syncFolder
      .listSync()
      .whereType<File>()
      .map((file) => file.uri.pathSegments.last)
      .toList();

  group('folder validation', () {
    for (final entry in <String, String? Function(Directory)>{
      'null': (_) => null,
      'empty': (_) => '',
      'blank': (_) => '   ',
      'no longer exists': (dir) =>
          '${dir.path}${Platform.pathSeparator}gone-folder',
    }.entries) {
      test(
        'throws OfflineException when the folder path is ${entry.key}',
        () async {
          final store = storeFor(entry.value(tempDir));

          await expectLater(
            store.fetchBundleMetadata(bundleName),
            throwsA(isA<OfflineException>()),
          );
          await expectLater(
            store.downloadBundle(bundleName),
            throwsA(isA<OfflineException>()),
          );
          await expectLater(
            store.uploadBundle(bundleName, Uint8List.fromList(const [1, 2, 3])),
            throwsA(isA<OfflineException>()),
          );
          await expectLater(
            store.download('budgets.csv'),
            throwsA(isA<OfflineException>()),
          );
          await expectLater(
            store.upload('budgets.csv', const ['id'], const []),
            throwsA(isA<OfflineException>()),
          );
        },
      );
    }

    test('the configured folder path is trimmed', () async {
      final store = storeFor('  ${syncFolder.path}  ');

      await store.uploadBundle(bundleName, Uint8List.fromList(const [1, 2]));

      expect(await bundleFile().exists(), isTrue);
    });
  });

  group('bundle reads', () {
    test(
      'fetchBundleMetadata returns null when the bundle is absent',
      () async {
        final store = storeFor(syncFolder.path);

        expect(await store.fetchBundleMetadata(bundleName), isNull);
        expect(await bundleFile().exists(), isFalse);
      },
    );

    test('downloadBundle returns null when the bundle is absent', () async {
      final store = storeFor(syncFolder.path);

      expect(await store.downloadBundle(bundleName), isNull);
    });

    test(
      'fetchBundleMetadata reports revision, hash and modified time',
      () async {
        final store = storeFor(syncFolder.path);
        final bytes = Uint8List.fromList(utf8.encode('bundle payload'));
        await bundleFile().writeAsBytes(bytes, flush: true);

        final metadata = await store.fetchBundleMetadata(bundleName);

        expect(metadata, isNotNull);
        expect(metadata!.contentHash, sha256.convert(bytes).toString());
        expect(metadata.modifiedAt, isNotNull);
        expect(
          metadata.revision,
          metadata.modifiedAt!.toUtc().toIso8601String(),
        );
        expect(metadata.modifiedAt!.isUtc, isTrue);
      },
    );
  });

  group('uploadBundle', () {
    test('writes the bundle atomically with valid metadata', () async {
      final store = storeFor(syncFolder.path);
      final bytes = Uint8List.fromList(utf8.encode('first bundle payload'));

      final metadata = await store.uploadBundle(bundleName, bytes);

      expect(await bundleFile().exists(), isTrue);
      expect(await bundleFile().readAsBytes(), bytes);
      expect(fileNames(), [bundleName]);
      expect(await tmpBundleFile().exists(), isFalse);

      expect(metadata, isNotNull);
      expect(metadata!.contentHash, isNotEmpty);
      expect(metadata.contentHash, sha256.convert(bytes).toString());
      expect(metadata.modifiedAt, isNotNull);
      expect(metadata.revision, metadata.modifiedAt!.toUtc().toIso8601String());
    });

    test('downloadBundle returns the uploaded bytes and metadata', () async {
      final store = storeFor(syncFolder.path);
      final bytes = Uint8List.fromList(utf8.encode('round trip payload'));
      final uploaded = await store.uploadBundle(bundleName, bytes);

      final download = await store.downloadBundle(bundleName);

      expect(download, isNotNull);
      expect(download!.bytes, bytes);
      expect(download.metadata, isNotNull);
      expect(download.metadata!.contentHash, uploaded!.contentHash);
      expect(download.metadata!.contentHash, sha256.convert(bytes).toString());
    });

    test('overwriting an existing bundle replaces bytes and hash', () async {
      final store = storeFor(syncFolder.path);
      final first = Uint8List.fromList(utf8.encode('first payload'));
      final second = Uint8List.fromList(utf8.encode('a different payload'));

      final firstMetadata = await store.uploadBundle(bundleName, first);
      final secondMetadata = await store.uploadBundle(bundleName, second);

      expect(await bundleFile().readAsBytes(), second);
      expect(fileNames(), [bundleName]);
      expect(await tmpBundleFile().exists(), isFalse);
      expect(secondMetadata!.contentHash, sha256.convert(second).toString());
      expect(secondMetadata.contentHash, isNot(firstMetadata!.contentHash));

      final download = await store.downloadBundle(bundleName);
      expect(download!.bytes, second);
      expect(download.metadata!.contentHash, secondMetadata.contentHash);

      final fetched = await store.fetchBundleMetadata(bundleName);
      expect(fetched!.contentHash, secondMetadata.contentHash);
    });
  });

  group('legacy per-file CSV', () {
    test('download returns an empty list when the CSV is missing', () async {
      final store = storeFor(syncFolder.path);

      expect(await store.download('budgets.csv'), isEmpty);
      expect(
        await File('${syncFolder.path}${Platform.pathSeparator}budgets.csv')
            .exists(),
        isFalse,
      );
    });

    test('download returns an empty list for an empty CSV file', () async {
      final store = storeFor(syncFolder.path);
      await File('${syncFolder.path}${Platform.pathSeparator}budgets.csv')
          .writeAsString('', flush: true);

      expect(await store.download('budgets.csv'), isEmpty);
    });

    test('upload then download round-trips rows', () async {
      final store = storeFor(syncFolder.path);
      const headers = ['id', 'name', 'amount'];
      final rows = <Map<String, String>>[
        {'id': 'b1', 'name': 'Groceries', 'amount': '250.00'},
        {'id': 'b2', 'name': 'Rent', 'amount': '900.00'},
      ];

      await store.upload('budgets.csv', headers, rows);

      expect(
        await File('${syncFolder.path}${Platform.pathSeparator}budgets.csv')
            .exists(),
        isTrue,
      );
      expect(await store.download('budgets.csv'), rows);
      expect(
        await File(
          '${syncFolder.path}${Platform.pathSeparator}.budgets.csv.tmp',
        ).exists(),
        isFalse,
      );
    });

    test('upload overwrites an existing CSV repeatedly', () async {
      final store = storeFor(syncFolder.path);
      const headers = ['id', 'name'];
      final first = <Map<String, String>>[
        {'id': 'b1', 'name': 'Groceries'},
      ];
      final second = <Map<String, String>>[
        {'id': 'b1', 'name': 'Food'},
        {'id': 'b2', 'name': 'Rent'},
      ];

      await store.upload('budgets.csv', headers, first);
      await store.upload('budgets.csv', headers, second);

      expect(await store.download('budgets.csv'), second);
      expect(fileNames(), ['budgets.csv']);
    });
  });

  group('file name safety', () {
    test('keeps only the basename of a nested path', () async {
      final store = storeFor(syncFolder.path);

      await store.uploadBundle(
        'nested/$bundleName',
        Uint8List.fromList(const [7]),
      );

      expect(await bundleFile().exists(), isTrue);
      expect(fileNames(), [bundleName]);
    });

    test('rejects path traversal with ArgumentError', () async {
      final store = storeFor(syncFolder.path);

      await expectLater(
        store.uploadBundle('../escape.zip', Uint8List.fromList(const [1])),
        throwsA(isA<ArgumentError>()),
      );
      await expectLater(
        store.fetchBundleMetadata(r'..\escape.zip'),
        throwsA(isA<ArgumentError>()),
      );
      await expectLater(
        store.downloadBundle(''),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        await File('${tempDir.path}${Platform.pathSeparator}escape.zip')
            .exists(),
        isFalse,
      );
    });
  });
}
