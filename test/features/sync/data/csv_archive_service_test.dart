import 'dart:io';
import 'dart:typed_data';

import 'package:budgetious/core/csv/csv_schema.dart';
import 'package:budgetious/core/csv/csv_store.dart';
import 'package:budgetious/core/storage/storage_paths.dart';
import 'package:budgetious/features/settings/data/backup_service.dart';
import 'package:budgetious/features/sync/data/csv_archive_service.dart';
import 'package:budgetious/features/sync/data/sync_bundle_codec.dart';
import 'package:budgetious/features/sync/data/sync_tables.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockStoragePaths extends Mock implements StoragePaths {}

class _FakeBundlePicker implements BundleArchivePicker {
  _FakeBundlePicker({
    this.picked,
    this.cancelledPick = false,
    this.cancelledSave = false,
  });

  Uint8List? picked;
  final bool cancelledPick;
  final bool cancelledSave;
  String? savedFileName;
  Uint8List? savedBytes;

  @override
  Future<Uint8List?> pickBundle({String? dialogTitle}) async {
    if (cancelledPick) {
      return null;
    }
    return picked;
  }

  @override
  Future<String?> saveBundle({
    required String fileName,
    required Uint8List bytes,
    String? dialogTitle,
  }) async {
    if (cancelledSave) {
      return null;
    }
    savedFileName = fileName;
    savedBytes = bytes;
    return '/chosen/$fileName';
  }
}

void main() {
  late MockStoragePaths paths;
  late Directory tempDir;
  late CsvStore store;
  const codec = SyncBundleCodec();

  File fileFor(String name) =>
      File('${tempDir.path}${Platform.pathSeparator}$name');

  setUp(() async {
    paths = MockStoragePaths();
    tempDir = await Directory.systemTemp.createTemp('app_data_archive_test_');
    store = CsvStore();

    when(() => paths.budgetsFile())
        .thenAnswer((_) async => fileFor('budgets.csv'));
    when(() => paths.expensesFile())
        .thenAnswer((_) async => fileFor('expenses.csv'));
    when(() => paths.categoriesFile())
        .thenAnswer((_) async => fileFor('categories.csv'));
    when(() => paths.savingsFile())
        .thenAnswer((_) async => fileFor('savings.csv'));
    when(() => paths.savingsTransactionsFile())
        .thenAnswer((_) async => fileFor('savings_transactions.csv'));
    when(() => paths.goalsFile()).thenAnswer((_) async => fileFor('goals.csv'));
    when(() => paths.leftoversFile())
        .thenAnswer((_) async => fileFor('leftovers.csv'));
    when(() => paths.budgetCreditsFile())
        .thenAnswer((_) async => fileFor('budget_credits.csv'));
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  AppDataArchiveService buildService(BundleArchivePicker picker) {
    return AppDataArchiveService(
      paths: paths,
      store: store,
      picker: picker,
      clock: () => DateTime.utc(2026, 5, 1),
    );
  }

  Future<void> writeCsv(
    String name,
    List<String> headers,
    List<Map<String, String>> rows,
  ) async {
    await store.writeAll(fileFor(name), headers, rows);
  }

  group('exportBundle', () {
    test('packs every existing local CSV into one dated ZIP', () async {
      await writeCsv('budgets.csv', CsvSchema.budgetColumns, [
        {'id': 'b1', 'name': 'Groceries'},
      ]);
      await writeCsv('expenses.csv', CsvSchema.expenseColumns, [
        {'id': 'e1', 'amount': '12'},
      ]);

      final picker = _FakeBundlePicker();
      final path = await buildService(picker).exportBundle();

      expect(path, '/chosen/budgetious-backup-2026-05-01.zip');
      expect(picker.savedFileName, 'budgetious-backup-2026-05-01.zip');

      final bundle = codec.decode(picker.savedBytes!);
      expect(bundle.rowsFor('budgets.csv').single['name'], 'Groceries');
      expect(bundle.rowsFor('expenses.csv').single['amount'], '12');
      expect(bundle.rowsFor('categories.csv'), isEmpty);
    });

    test('returns null when the save dialog is cancelled', () async {
      await writeCsv('budgets.csv', CsvSchema.budgetColumns, [
        {'id': 'b1', 'name': 'Groceries'},
      ]);

      final path = await buildService(_FakeBundlePicker(cancelledSave: true))
          .exportBundle();

      expect(path, isNull);
    });

    test('an empty app still produces a valid bundle', () async {
      final picker = _FakeBundlePicker();
      await buildService(picker).exportBundle();

      expect(codec.decode(picker.savedBytes!).tables, isNotEmpty);
    });
  });

  group('exportSnapshot', () {
    const snapshotFolder = '20260501-120000-000000000';

    Directory snapshotDir() => Directory(
          '${tempDir.path}${Platform.pathSeparator}snapshots'
          '${Platform.pathSeparator}$snapshotFolder',
        );

    Future<BackupSnapshot> writeSnapshot({bool withExpenses = true}) async {
      final dir = snapshotDir();
      await dir.create(recursive: true);
      await store.writeAll(
        File('${dir.path}${Platform.pathSeparator}budgets.csv'),
        CsvSchema.budgetColumns,
        [
          {'id': 'b1', 'name': 'Groceries'},
        ],
      );
      if (withExpenses) {
        await store.writeAll(
          File('${dir.path}${Platform.pathSeparator}expenses.csv'),
          CsvSchema.expenseColumns,
          [
            {'id': 'e1', 'amount': '12'},
          ],
        );
      }
      return BackupSnapshot(
        directory: dir,
        createdAt: DateTime.utc(2026, 5, 1, 12),
      );
    }

    test(
      'packs the snapshot CSVs into a bundle named after the snapshot',
      () async {
        final snapshot = await writeSnapshot();
        final picker = _FakeBundlePicker();

        final path = await buildService(picker).exportSnapshot(snapshot);

        expect(path, '/chosen/budgetious-snapshot-$snapshotFolder.zip');
        expect(picker.savedFileName, 'budgetious-snapshot-$snapshotFolder.zip');

        // The exported ZIP is a valid Budgetious bundle: re-importable as-is.
        final bundle = codec.decode(picker.savedBytes!);
        expect(bundle.rowsFor('budgets.csv').single['name'], 'Groceries');
        expect(bundle.rowsFor('expenses.csv').single['amount'], '12');
        expect(bundle.exportedAt, DateTime.utc(2026, 5, 1, 12));
      },
    );

    test('tables missing from the snapshot are exported header-only', () async {
      final snapshot = await writeSnapshot(withExpenses: false);
      final picker = _FakeBundlePicker();

      await buildService(picker).exportSnapshot(snapshot);

      final bundle = codec.decode(picker.savedBytes!);
      expect(bundle.rowsFor('budgets.csv'), hasLength(1));
      expect(bundle.rowsFor('expenses.csv'), isEmpty);
      expect(
        bundle.tables.keys,
        containsAll(syncedTables.map((table) => table.fileName)),
      );
      expect(
        await store.readAll(fileFor('budgets.csv')),
        isEmpty,
        reason: 'exporting a snapshot never writes to the live CSVs',
      );
    });

    test('returns null when the save dialog is cancelled', () async {
      final snapshot = await writeSnapshot();

      final path = await buildService(_FakeBundlePicker(cancelledSave: true))
          .exportSnapshot(snapshot);

      expect(path, isNull);
    });
  });

  group('pickBundleForPreview', () {
    test('decodes a ZIP and counts rows per table', () async {
      final bytes = codec.encode(
        tables: {
          'budgets.csv': (
            headers: CsvSchema.budgetColumns,
            rows: [
              {'id': 'b1', 'name': 'A'},
              {'id': 'b2', 'name': 'B'},
            ],
          ),
          'expenses.csv': (
            headers: CsvSchema.expenseColumns,
            rows: [
              {'id': 'e1', 'amount': '5'},
            ],
          ),
        },
      );

      final preview = await buildService(_FakeBundlePicker(picked: bytes))
          .pickBundleForPreview();

      expect(preview, isNotNull);
      expect(preview!.rowCounts['budgets.csv'], 2);
      expect(preview.rowCounts['expenses.csv'], 1);
      expect(preview.totalRows, 3);
      expect(preview.isEmpty, isFalse);
    });

    test('returns null when the picker is cancelled', () async {
      final preview = await buildService(_FakeBundlePicker(cancelledPick: true))
          .pickBundleForPreview();

      expect(preview, isNull);
    });

    test('throws FormatException for corrupt bytes', () async {
      final preview = buildService(
        _FakeBundlePicker(picked: Uint8List.fromList([1, 2, 3, 4])),
      );

      await expectLater(
        preview.pickBundleForPreview(),
        throwsA(isA<FormatException>()),
      );
    });
  });

  group('applyImportedBundle', () {
    test('merges by id, keeping existing rows', () async {
      await writeCsv('budgets.csv', CsvSchema.budgetColumns, [
        {'id': 'b1', 'name': 'Existing'},
      ]);
      final bundle = codec.decode(
        codec.encode(
          tables: {
            'budgets.csv': (
              headers: CsvSchema.budgetColumns,
              rows: [
                {'id': 'b2', 'name': 'Imported'},
              ],
            ),
          },
        ),
      );

      final summary =
          await buildService(_FakeBundlePicker()).applyImportedBundle(bundle);

      expect(summary.counts['budgets.csv'], 2);
      final rows = await store.readAll(fileFor('budgets.csv'));
      expect(rows.map((row) => row['id']), containsAll(['b1', 'b2']));
    });

    test('replace overwrites local rows', () async {
      await writeCsv('budgets.csv', CsvSchema.budgetColumns, [
        {'id': 'b1', 'name': 'Existing'},
      ]);
      final bundle = codec.decode(
        codec.encode(
          tables: {
            'budgets.csv': (
              headers: CsvSchema.budgetColumns,
              rows: [
                {'id': 'b2', 'name': 'Imported'},
              ],
            ),
          },
        ),
      );

      final summary = await buildService(_FakeBundlePicker())
          .applyImportedBundle(bundle, replaceExisting: true);

      expect(summary.counts['budgets.csv'], 1);
      final rows = await store.readAll(fileFor('budgets.csv'));
      expect(rows.single['id'], 'b2');
    });

    test('ignores tables absent from the bundle', () async {
      await writeCsv('savings.csv', CsvSchema.savingsColumns, [
        {'id': 's1', 'name': 'Keep'},
      ]);
      final bundle = codec.decode(
        codec.encode(
          tables: {
            'budgets.csv': (
              headers: CsvSchema.budgetColumns,
              rows: [
                {'id': 'b1', 'name': 'A'},
              ],
            ),
          },
        ),
      );

      final summary =
          await buildService(_FakeBundlePicker()).applyImportedBundle(bundle);

      expect(summary.counts.containsKey('savings.csv'), isFalse);
      final rows = await store.readAll(fileFor('savings.csv'));
      expect(rows.single['name'], 'Keep');
    });
  });
}
