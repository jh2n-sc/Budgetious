import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:budgetious/core/csv/csv_schema.dart';
import 'package:budgetious/core/csv/csv_store.dart';
import 'package:budgetious/core/storage/storage_paths.dart';
import 'package:budgetious/features/settings/data/backup_service.dart';
import 'package:budgetious/features/settings/domain/app_settings.dart';
import 'package:budgetious/features/sync/data/csv_archive_service.dart';
import 'package:budgetious/features/sync/data/sync_bundle_codec.dart';
import 'package:budgetious/features/sync/data/sync_tables.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockStoragePaths extends Mock implements StoragePaths {}

class MockBackupService extends Mock implements BackupService {}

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

  setUpAll(() {
    registerFallbackValue(const SyncedSettings());
    registerFallbackValue(BackupStrategy.timestamped);
  });

  setUp(() async {
    paths = MockStoragePaths();
    tempDir = await Directory.systemTemp.createTemp('app_data_archive_test_');
    store = CsvStore();

    when(() => paths.fileFor(any())).thenAnswer(
      (invocation) async =>
          fileFor(invocation.positionalArguments.first as String),
    );
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  AppDataArchiveService buildService(
    BundleArchivePicker picker, {
    Future<SyncedSettings?> Function()? readSettings,
    Future<void> Function(SyncedSettings settings)? writeSettings,
  }) {
    return AppDataArchiveService(
      paths: paths,
      store: store,
      picker: picker,
      clock: () => DateTime.utc(2026, 5, 1),
      readSettings: readSettings,
      writeSettings: writeSettings,
    );
  }

  Future<void> writeCsv(
    String name,
    List<String> headers,
    List<Map<String, String>> rows,
  ) async {
    await store.writeAll(fileFor(name), headers, rows);
  }

  /// The raw `manifest.json` map inside an encoded bundle.
  Map<String, dynamic> manifestOf(Uint8List bytes) {
    final archive = ZipDecoder().decodeBytes(bytes);
    final file = archive.findFile(SyncBundleCodec.manifestFileName);
    return jsonDecode(utf8.decode(file!.content as List<int>))
        as Map<String, dynamic>;
  }

  /// A one-table bundle, with [settings] when supplied (a legacy bundle when
  /// `null`).
  SyncBundle bundleWithSettings(SyncedSettings? settings) {
    return codec.decode(
      codec.encode(
        tables: {
          'budgets.csv': (
            headers: CsvSchema.budgetColumns,
            rows: [
              {'id': 'b1', 'name': 'A'},
            ],
          ),
        },
        exportedAt: DateTime.utc(2026, 5, 1),
        settings: settings,
      ),
    );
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

    test('embeds the synced settings in manifest.json', () async {
      await writeCsv('budgets.csv', CsvSchema.budgetColumns, [
        {'id': 'b1', 'name': 'Groceries'},
      ]);
      final picker = _FakeBundlePicker();
      final settings = SyncedSettings(
        currencyCode: 'EUR',
        monthStartDay: 15,
        updatedAt: DateTime.utc(2026, 4, 30),
      );

      await buildService(picker, readSettings: () async => settings)
          .exportBundle();

      final manifest = manifestOf(picker.savedBytes!);
      expect(manifest['settings'], {
        'currencyCode': 'EUR',
        'monthStartDay': 15,
        'updatedAt': '2026-04-30T00:00:00.000Z',
      });
      expect(codec.decode(picker.savedBytes!).settings, settings);
    });

    test('omits settings from the manifest when none are readable', () async {
      final picker = _FakeBundlePicker();

      await buildService(picker, readSettings: () async => null).exportBundle();

      expect(manifestOf(picker.savedBytes!).containsKey('settings'), isFalse);
      expect(codec.decode(picker.savedBytes!).settings, isNull);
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

    Future<void> writeSnapshotSettings(
      BackupSnapshot snapshot,
      String content,
    ) async {
      await File(
        '${snapshot.directory.path}${Platform.pathSeparator}'
        '${BackupService.settingsFileName}',
      ).writeAsString(content);
    }

    test('embeds the snapshot settings.json in the exported manifest',
        () async {
      final snapshot = await writeSnapshot();
      final settings = SyncedSettings(
        currencyCode: 'GBP',
        monthStartDay: 20,
        updatedAt: DateTime.utc(2026, 4, 1),
      );
      await writeSnapshotSettings(snapshot, jsonEncode(settings.toJson()));
      final picker = _FakeBundlePicker();

      await buildService(picker).exportSnapshot(snapshot);

      final bundle = codec.decode(picker.savedBytes!);
      expect(bundle.settings, settings);
      expect(manifestOf(picker.savedBytes!)['settings'], settings.toJson());
    });

    test('an older snapshot without settings.json still exports cleanly',
        () async {
      final snapshot = await writeSnapshot();
      final picker = _FakeBundlePicker();

      await buildService(picker).exportSnapshot(snapshot);

      final bundle = codec.decode(picker.savedBytes!);
      expect(bundle.settings, isNull);
      expect(bundle.rowsFor('budgets.csv').single['name'], 'Groceries');
      expect(
        manifestOf(picker.savedBytes!).containsKey('settings'),
        isFalse,
      );
    });

    test('an unreadable settings.json is ignored instead of failing', () async {
      final snapshot = await writeSnapshot();
      await writeSnapshotSettings(snapshot, 'not json');
      final picker = _FakeBundlePicker();

      final path = await buildService(picker).exportSnapshot(snapshot);

      expect(path, '/chosen/budgetious-snapshot-$snapshotFolder.zip');
      expect(codec.decode(picker.savedBytes!).settings, isNull);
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

    test('a bundle carrying only settings is not empty', () {
      const settings = SyncedSettings(currencyCode: 'EUR');
      final preview = BundleImportPreview(
        bundle: SyncBundle(
          bundleVersion: SyncBundleCodec.currentBundleVersion,
          schemaVersion: CsvSchema.schemaVersion,
          exportedAt: DateTime.utc(2026, 5, 1),
          tables: const {},
          settings: settings,
        ),
        rowCounts: const {},
      );

      expect(preview.settings, settings);
      expect(preview.totalRows, 0);
      expect(preview.isEmpty, isFalse);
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

    test('a merge import respects local tombstones', () async {
      await writeCsv(deletedRecordsFileName, CsvSchema.deletedRecordColumns, [
        {
          'id': 'budgets.csv:b1',
          'tableName': 'budgets.csv',
          'recordId': 'b1',
          'updatedAt': '2026-05-02T00:00:00Z',
        },
      ]);
      final bundle = codec.decode(
        codec.encode(
          tables: {
            'budgets.csv': (
              headers: CsvSchema.budgetColumns,
              rows: [
                {
                  'id': 'b1',
                  'name': 'Deleted elsewhere',
                  'updatedAt': '2026-05-01T00:00:00Z',
                },
                {
                  'id': 'b2',
                  'name': 'New',
                  'updatedAt': '2026-05-01T00:00:00Z',
                },
              ],
            ),
          },
        ),
      );

      await buildService(_FakeBundlePicker()).applyImportedBundle(bundle);

      final rows = await store.readAll(fileFor('budgets.csv'));
      expect(rows.map((row) => row['id']), ['b2']);
    });

    test('a merge import also applies tombstones from the bundle', () async {
      await writeCsv('budgets.csv', CsvSchema.budgetColumns, [
        {'id': 'b1', 'name': 'Stale', 'updatedAt': '2026-05-01T00:00:00Z'},
      ]);
      final bundle = codec.decode(
        codec.encode(
          tables: {
            'budgets.csv': (
              headers: CsvSchema.budgetColumns,
              rows: [
                {
                  'id': 'b1',
                  'name': 'Stale',
                  'updatedAt': '2026-05-01T00:00:00Z',
                },
              ],
            ),
            deletedRecordsFileName: (
              headers: CsvSchema.deletedRecordColumns,
              rows: [
                {
                  'id': 'budgets.csv:b1',
                  'tableName': 'budgets.csv',
                  'recordId': 'b1',
                  'updatedAt': '2026-05-03T00:00:00Z',
                },
              ],
            ),
          },
        ),
      );

      await buildService(_FakeBundlePicker()).applyImportedBundle(bundle);

      expect(await store.readAll(fileFor('budgets.csv')), isEmpty);
      expect(
        await store.readAll(fileFor(deletedRecordsFileName)),
        hasLength(1),
      );
    });

    test('replace clears local tombstones when the bundle has none', () async {
      await writeCsv(deletedRecordsFileName, CsvSchema.deletedRecordColumns, [
        {
          'id': 'budgets.csv:b1',
          'tableName': 'budgets.csv',
          'recordId': 'b1',
          'updatedAt': '2026-05-02T00:00:00Z',
        },
      ]);
      final bundle = codec.decode(
        codec.encode(
          tables: {
            'budgets.csv': (
              headers: CsvSchema.budgetColumns,
              rows: [
                {
                  'id': 'b1',
                  'name': 'Restored',
                  'updatedAt': '2026-05-01T00:00:00Z',
                },
              ],
            ),
          },
        ),
      );

      await buildService(_FakeBundlePicker())
          .applyImportedBundle(bundle, replaceExisting: true);

      final tombstones = await store.readAll(fileFor(deletedRecordsFileName));
      expect(tombstones, isEmpty);
      expect(await store.readAll(fileFor('budgets.csv')), hasLength(1));
    });
  });

  group('applyImportedBundle settings', () {
    test('replace applies the bundle settings even when local is newer',
        () async {
      final local = SyncedSettings(
        currencyCode: 'GBP',
        monthStartDay: 3,
        updatedAt: DateTime.utc(2026, 5, 9),
      );
      final incoming = SyncedSettings(
        currencyCode: 'EUR',
        monthStartDay: 10,
        updatedAt: DateTime.utc(2026, 5, 1),
      );
      final written = <SyncedSettings>[];
      final service = buildService(
        _FakeBundlePicker(),
        readSettings: () async => local,
        writeSettings: (settings) async => written.add(settings),
      );

      final summary = await service.applyImportedBundle(
        bundleWithSettings(incoming),
        replaceExisting: true,
      );

      expect(summary.settingsApplied, isTrue);
      expect(written.single, incoming);
    });

    test('replace stamps the bundle export time when the incoming has none',
        () async {
      final written = <SyncedSettings>[];
      final service = buildService(
        _FakeBundlePicker(),
        readSettings: () async => const SyncedSettings(),
        writeSettings: (settings) async => written.add(settings),
      );

      await service.applyImportedBundle(
        bundleWithSettings(const SyncedSettings(currencyCode: 'JPY')),
        replaceExisting: true,
      );

      expect(written.single.currencyCode, 'JPY');
      expect(written.single.updatedAt, DateTime.utc(2026, 5, 1));
    });

    test('merge adopts newer remote settings on a fresh device', () async {
      final remote = SyncedSettings(
        currencyCode: 'EUR',
        monthStartDay: 15,
        updatedAt: DateTime.utc(2026, 5, 1),
      );
      final written = <SyncedSettings>[];
      final service = buildService(
        _FakeBundlePicker(),
        readSettings: () async => const SyncedSettings(),
        writeSettings: (settings) async => written.add(settings),
      );

      final summary = await service.applyImportedBundle(
        bundleWithSettings(remote),
      );

      expect(summary.settingsApplied, isTrue);
      expect(written.single, remote);
    });

    test('merge keeps newer local settings and reports nothing applied',
        () async {
      final local = SyncedSettings(
        currencyCode: 'GBP',
        monthStartDay: 3,
        updatedAt: DateTime.utc(2026, 5, 9),
      );
      final remote = SyncedSettings(
        currencyCode: 'EUR',
        monthStartDay: 15,
        updatedAt: DateTime.utc(2026, 5, 1),
      );
      final written = <SyncedSettings>[];
      final service = buildService(
        _FakeBundlePicker(),
        readSettings: () async => local,
        writeSettings: (settings) async => written.add(settings),
      );

      final summary = await service.applyImportedBundle(
        bundleWithSettings(remote),
      );

      expect(summary.settingsApplied, isFalse);
      expect(written, isEmpty);
    });

    test('a legacy ZIP without settings leaves local settings untouched',
        () async {
      final local = SyncedSettings(
        currencyCode: 'GBP',
        monthStartDay: 3,
        updatedAt: DateTime.utc(2026, 5, 9),
      );
      final written = <SyncedSettings>[];
      final service = buildService(
        _FakeBundlePicker(),
        readSettings: () async => local,
        writeSettings: (settings) async => written.add(settings),
      );

      final summary =
          await service.applyImportedBundle(bundleWithSettings(null));

      expect(bundleWithSettings(null).settings, isNull);
      expect(summary.settingsApplied, isFalse);
      expect(written, isEmpty);
    });

    test('nothing is applied when no writeSettings callback is wired',
        () async {
      final service = buildService(
        _FakeBundlePicker(),
        readSettings: () async => const SyncedSettings(),
      );

      final summary = await service.applyImportedBundle(
        bundleWithSettings(const SyncedSettings(currencyCode: 'EUR')),
      );

      expect(summary.settingsApplied, isFalse);
    });
  });

  group('pre-import snapshot', () {
    test('passes the current synced settings into the snapshot', () async {
      final backup = MockBackupService();
      const settings = SyncedSettings(currencyCode: 'JPY', monthStartDay: 5);
      when(
        () => backup.createSnapshot(
          strategy: any(named: 'strategy'),
          maxCount: any(named: 'maxCount'),
          settings: any(named: 'settings'),
        ),
      ).thenAnswer((_) async => null);

      final service = AppDataArchiveService(
        paths: paths,
        store: store,
        picker: _FakeBundlePicker(),
        clock: () => DateTime.utc(2026, 5, 1),
        backupService: backup,
        readSettings: () async => settings,
      );

      await service.applyImportedBundle(bundleWithSettings(null));

      verify(
        () => backup.createSnapshot(
          strategy: BackupStrategy.timestamped,
          maxCount: defaultBackupCount,
          settings: settings,
        ),
      ).called(1);
    });
  });
}
