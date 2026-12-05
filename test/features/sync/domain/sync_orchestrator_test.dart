import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:budgetious/core/csv/csv_schema.dart';
import 'package:budgetious/core/csv/csv_store.dart';
import 'package:budgetious/core/storage/storage_paths.dart';
import 'package:budgetious/features/settings/domain/app_settings.dart';
import 'package:budgetious/features/sync/data/remote_csv_store.dart';
import 'package:budgetious/features/sync/data/sync_bundle_codec.dart';
import 'package:budgetious/features/sync/data/sync_tables.dart';
import 'package:budgetious/features/sync/domain/sync_engine.dart';
import 'package:budgetious/features/sync/domain/sync_orchestrator.dart';
import 'package:flutter_test/flutter_test.dart';

/// [StoragePaths] rooted in a temp directory instead of `path_provider`.
class _TempStoragePaths extends StoragePaths {
  _TempStoragePaths(this.directory);

  final Directory directory;

  @override
  Future<Directory> dataDir() async => directory;
}

/// In-memory remote store, so the orchestrator is tested without a network or
/// a mocked `ProviderContainer`.
class _FakeRemoteStore implements RemoteCsvStore {
  /// Legacy per-file CSVs, keyed by file name.
  final Map<String, List<Map<String, String>>> legacyFiles =
      <String, List<Map<String, String>>>{};

  /// The single bundle, exactly as another device would have written it.
  Uint8List? bundle;
  RemoteBundleMetadata? metadata;

  int metadataFetches = 0;
  int bundleDownloads = 0;
  int bundleUploads = 0;
  final List<String> legacyDownloads = <String>[];

  /// Seeds the bundle as if a second device had uploaded [tables].
  void seedBundle(
    Map<String, CsvTable> tables, {
    SyncedSettings? settings,
  }) {
    bundle = const SyncBundleCodec().encode(tables: tables, settings: settings);
    metadata = const RemoteBundleMetadata(
      revision: 'remote-rev',
      contentHash: 'remote-hash',
    );
  }

  /// The tables in the bundle this store last received.
  Map<String, List<Map<String, String>>> get uploadedTables =>
      const SyncBundleCodec().decode(bundle!).tables;

  /// The synced settings in the bundle this store last received.
  SyncedSettings? get uploadedSettings =>
      const SyncBundleCodec().decode(bundle!).settings;

  /// The raw `manifest.json` of the bundle this store last received.
  Map<String, dynamic> get uploadedManifest {
    final archive = ZipDecoder().decodeBytes(bundle!);
    final manifest = archive.findFile(SyncBundleCodec.manifestFileName)!;
    final content = manifest.content;
    final bytes = content is Uint8List
        ? content
        : Uint8List.fromList(content as List<int>);
    return jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
  }

  @override
  Future<List<Map<String, String>>> download(String fileName) async {
    legacyDownloads.add(fileName);
    return legacyFiles[fileName] ?? const <Map<String, String>>[];
  }

  @override
  Future<void> upload(
    String fileName,
    List<String> headers,
    List<Map<String, String>> rows,
  ) async {
    legacyFiles[fileName] = rows;
  }

  @override
  Future<RemoteBundleMetadata?> fetchBundleMetadata(String fileName) async {
    metadataFetches++;
    return bundle == null ? null : metadata;
  }

  @override
  Future<RemoteBundleDownload?> downloadBundle(String fileName) async {
    bundleDownloads++;
    final bytes = bundle;
    if (bytes == null) {
      return null;
    }
    return RemoteBundleDownload(bytes: bytes, metadata: metadata);
  }

  @override
  Future<RemoteBundleMetadata?> uploadBundle(
    String fileName,
    Uint8List bytes,
  ) async {
    bundleUploads++;
    bundle = bytes;
    metadata = RemoteBundleMetadata(
      revision: 'rev-$bundleUploads',
      contentHash: 'hash-$bundleUploads',
    );
    return metadata;
  }
}

void main() {
  late Directory tempDir;
  late StoragePaths paths;
  late CsvStore store;
  late _FakeRemoteStore remote;

  SyncOrchestrator buildOrchestrator({SyncFingerprint? fingerprint}) =>
      SyncOrchestrator(
        paths: paths,
        store: store,
        fingerprint: fingerprint,
      );

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('sync_orchestrator_');
    paths = _TempStoragePaths(tempDir);
    store = CsvStore();
    remote = _FakeRemoteStore();
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  File fileFor(String fileName) =>
      File('${tempDir.path}${Platform.pathSeparator}$fileName');

  Future<void> writeTable(
    String fileName,
    List<String> headers,
    List<Map<String, String>> rows,
  ) =>
      store.writeAll(fileFor(fileName), headers, rows);

  Future<List<Map<String, String>>> readTable(String fileName) =>
      store.readAll(fileFor(fileName));

  Map<String, String> tombstone({
    required String tableName,
    required String recordId,
    required String deletedAt,
  }) =>
      {
        'id': '$tableName:$recordId',
        'tableName': tableName,
        'recordId': recordId,
        'updatedAt': deletedAt,
      };

  test(
    'merges tombstones first and keeps deleted rows out of every table',
    () async {
      // Both tables already hold tombstones for rows the remote still carries.
      await writeTable(deletedRecordsFileName, CsvSchema.deletedRecordColumns, [
        tombstone(
          tableName: 'budgets.csv',
          recordId: 'b1',
          deletedAt: '2021-01-01T00:00:00.000Z',
        ),
        tombstone(
          tableName: 'expenses.csv',
          recordId: 'e1',
          deletedAt: '2021-01-01T00:00:00.000Z',
        ),
      ]);
      remote.seedBundle({
        'budgets.csv': (
          headers: CsvSchema.budgetColumns,
          rows: [
            {
              'id': 'b1',
              'name': 'Stale budget',
              'updatedAt': '2020-01-02T00:00:00.000Z',
            },
          ],
        ),
        'expenses.csv': (
          headers: CsvSchema.expenseColumns,
          rows: [
            {
              'id': 'e1',
              'amount': '12',
              'updatedAt': '2020-01-02T00:00:00.000Z',
            },
          ],
        ),
        'savings.csv': (
          headers: CsvSchema.savingsColumns,
          rows: [
            {
              'id': 's1',
              'name': 'Holiday',
              'updatedAt': '2020-01-02T00:00:00.000Z',
            },
          ],
        ),
      });

      final result = await buildOrchestrator().syncWith(remote);

      expect(await readTable('budgets.csv'), isEmpty);
      expect(await readTable('expenses.csv'), isEmpty);
      expect(
        (await readTable('savings.csv')).single['id'],
        's1',
        reason: 'a live remote row still arrives',
      );
      expect(await readTable(deletedRecordsFileName), hasLength(2));

      final uploaded = remote.uploadedTables;
      expect(uploaded['budgets.csv'], isEmpty);
      expect(uploaded['expenses.csv'], isEmpty);
      expect(uploaded['savings.csv'], hasLength(1));
      expect(
        uploaded[deletedRecordsFileName],
        hasLength(2),
        reason: 'tombstones travel to the next device',
      );
      expect(result.mergedRows['budgets.csv'], 0);
      expect(result.mergedRows['savings.csv'], 1);
      expect(result.conflicts, isEmpty, reason: 'a delete is not a conflict');
    },
  );

  test('skips the download when the remote bundle is unchanged', () async {
    remote.seedBundle({
      'budgets.csv': (
        headers: CsvSchema.budgetColumns,
        rows: [
          {
            'id': 'b1',
            'name': 'Remote',
            'updatedAt': '2020-01-02T00:00:00.000Z',
          },
        ],
      ),
    });

    final orchestrator = buildOrchestrator();
    await orchestrator.syncWith(remote);
    expect(remote.bundleDownloads, 1);

    remote.bundleDownloads = 0;
    remote.metadataFetches = 0;
    final result = await orchestrator.syncWith(remote);

    expect(remote.metadataFetches, 1, reason: 'metadata is checked first');
    expect(remote.bundleDownloads, 0, reason: 'our own bundle is not fetched');
    expect(result.remoteUnchanged, isTrue);
    expect(
      result.mergedRows['budgets.csv'],
      1,
      reason: 'the local rows are still merged and re-uploaded',
    );
    expect(remote.bundleUploads, 2);
    expect((await readTable('budgets.csv')).single['name'], 'Remote');
  });

  test('reports conflicting rows and keeps both sides', () async {
    await writeTable('budgets.csv', CsvSchema.budgetColumns, [
      {
        'id': 'b1',
        'name': 'Local',
        'amount': '100',
        'updatedAt': '2022-01-01T00:00:00.000Z',
      },
    ]);
    remote.seedBundle({
      'budgets.csv': (
        headers: CsvSchema.budgetColumns,
        rows: [
          {
            'id': 'b1',
            'name': 'Remote',
            'amount': '50',
            'updatedAt': '2021-01-01T00:00:00.000Z',
          },
          {
            'id': 'b2',
            'name': 'Remote only',
            'amount': '20',
            'updatedAt': '2021-01-01T00:00:00.000Z',
          },
        ],
      ),
    });

    final result = await buildOrchestrator().syncWith(remote);

    expect(result.conflicts, hasLength(1));
    final conflict = result.conflicts.single;
    expect(conflict.fileName, 'budgets.csv');
    expect(conflict.id, 'b1');
    expect(conflict.winner, ConflictResolution.keepLocal);
    expect(conflict.resolved['name'], 'Local');

    final local = await readTable('budgets.csv');
    expect(
      local.map((row) => row['id']),
      containsAll(<String>['b1', 'b2']),
      reason: 'no row is lost to a conflict',
    );
    expect(
      local.firstWhere((row) => row['id'] == 'b1')['name'],
      'Local',
      reason: 'the newest edit wins',
    );
    expect(remote.uploadedTables['budgets.csv'], hasLength(2));
  });

  test('migrates legacy per-file CSVs into the bundle format', () async {
    remote.legacyFiles['budgets.csv'] = [
      {
        'id': 'b1',
        'name': 'Legacy remote',
        'updatedAt': '2020-01-02T00:00:00.000Z',
      },
    ];
    await writeTable('budgets.csv', CsvSchema.budgetColumns, [
      {
        'id': 'b2',
        'name': 'Local',
        'updatedAt': '2020-01-03T00:00:00.000Z',
      },
    ]);

    final result = await buildOrchestrator().syncWith(remote);

    // Every table is pulled once from the old layout...
    expect(
      remote.legacyDownloads,
      containsAll(syncedTables.map((table) => table.fileName)),
    );
    expect(remote.legacyDownloads, hasLength(syncedTables.length));
    // ...and the merged result is written back as a single bundle.
    expect(remote.bundle, isNotNull, reason: 'one bundle replaces them');
    expect(result.mergedRows['budgets.csv'], 2);
    expect(
      remote.uploadedTables.keys,
      containsAll(syncedTables.map((table) => table.fileName)),
    );
    expect(
      remote.uploadedTables['budgets.csv']!.map((row) => row['id']),
      containsAll(<String>['b1', 'b2']),
    );
  });

  test('runs the pre-sync backup before touching local files', () async {
    await writeTable('budgets.csv', CsvSchema.budgetColumns, [
      {
        'id': 'b1',
        'name': 'Local',
        'updatedAt': '2020-01-02T00:00:00.000Z',
      },
    ]);
    remote.seedBundle({
      'budgets.csv': (
        headers: CsvSchema.budgetColumns,
        rows: [
          {
            'id': 'b2',
            'name': 'Remote',
            'updatedAt': '2020-01-03T00:00:00.000Z',
          },
        ],
      ),
    });

    // A snapshot taken by the callback must still see the pre-merge CSV.
    final backupSaw = <String>[];
    final result = await buildOrchestrator().syncWith(
      remote,
      backup: () async {
        backupSaw.add(fileFor('budgets.csv').readAsStringSync());
        return null;
      },
    );

    expect(backupSaw, hasLength(1));
    expect(backupSaw.single, contains('b1'));
    expect(
      backupSaw.single,
      isNot(contains('b2')),
      reason: 'the backup runs before remote rows are applied',
    );
    expect(result.backupWarning, isNull);
    expect(await readTable('budgets.csv'), hasLength(2));
  });

  test('surfaces a backup warning without blocking the sync', () async {
    remote.seedBundle({
      'budgets.csv': (
        headers: CsvSchema.budgetColumns,
        rows: [
          {
            'id': 'b1',
            'name': 'Remote',
            'updatedAt': '2020-01-02T00:00:00.000Z',
          },
        ],
      ),
    });

    final result = await buildOrchestrator().syncWith(
      remote,
      backup: () async => 'Local backup failed: disk full.',
    );

    expect(result.backupWarning, 'Local backup failed: disk full.');
    expect(await readTable('budgets.csv'), hasLength(1));
  });

  group('synced settings', () {
    final table = (
      headers: CsvSchema.budgetColumns,
      rows: [
        {
          'id': 'b1',
          'name': 'Remote',
          'updatedAt': '2020-01-02T00:00:00.000Z',
        },
      ],
    );

    test('embeds localSettings into the uploaded manifest', () async {
      final localSettings = SyncedSettings(
        currencyCode: 'EUR',
        monthStartDay: 5,
        updatedAt: DateTime.utc(2026, 1, 1),
      );

      final result = await buildOrchestrator().syncWith(
        remote,
        localSettings: localSettings,
      );

      expect(result.mergedSettings, localSettings);
      expect(remote.uploadedSettings, localSettings);
      expect(
        remote.uploadedManifest['settings'],
        localSettings.toJson(),
        reason: 'the manifest carries the synced preferences',
      );
    });

    test('adopts newer remote settings, reports them and uploads them',
        () async {
      remote.seedBundle(
        {'budgets.csv': table},
        settings: SyncedSettings(
          currencyCode: 'PHP',
          monthStartDay: 15,
          updatedAt: DateTime.utc(2026, 1, 2),
        ),
      );
      final localSettings = SyncedSettings(
        currencyCode: 'EUR',
        monthStartDay: 5,
        updatedAt: DateTime.utc(2026, 1, 1),
      );

      final merged = <SyncedSettings>[];
      final result = await buildOrchestrator().syncWith(
        remote,
        localSettings: localSettings,
        onSettingsMerged: (settings) async => merged.add(settings),
      );

      expect(merged, hasLength(1), reason: 'the caller adopts the merge');
      expect(merged.single.currencyCode, 'PHP');
      expect(merged.single.monthStartDay, 15);
      expect(result.mergedSettings?.currencyCode, 'PHP');
      expect(result.mergedSettings?.monthStartDay, 15);
      expect(remote.uploadedSettings?.currencyCode, 'PHP');
      expect(
        remote.uploadedManifest['settings']['currencyCode'],
        'PHP',
        reason: 'the next device must see the merged values',
      );
    });

    test('keeps newer local settings without reporting a merge', () async {
      remote.seedBundle(
        {'budgets.csv': table},
        settings: SyncedSettings(
          currencyCode: 'PHP',
          monthStartDay: 15,
          updatedAt: DateTime.utc(2026, 1, 2),
        ),
      );
      final localSettings = SyncedSettings(
        currencyCode: 'EUR',
        monthStartDay: 5,
        updatedAt: DateTime.utc(2026, 3, 1),
      );

      var merges = 0;
      final result = await buildOrchestrator().syncWith(
        remote,
        localSettings: localSettings,
        onSettingsMerged: (_) async => merges++,
      );

      expect(merges, 0);
      expect(result.mergedSettings, localSettings);
      expect(remote.uploadedSettings, localSettings);
    });

    test('keeps local settings when the remote manifest has none', () async {
      // A bundle written by a build that did not sync settings yet.
      remote.seedBundle({'budgets.csv': table});
      final localSettings = SyncedSettings(
        currencyCode: 'EUR',
        monthStartDay: 5,
        updatedAt: DateTime.utc(2026, 1, 1),
      );

      var merges = 0;
      final result = await buildOrchestrator().syncWith(
        remote,
        localSettings: localSettings,
        onSettingsMerged: (_) async => merges++,
      );

      expect(merges, 0);
      expect(result.mergedSettings, localSettings);
      expect(remote.uploadedSettings, localSettings);
    });

    test('uploads local settings even when the remote is unchanged', () async {
      remote.seedBundle({'budgets.csv': table});
      final localSettings = SyncedSettings(
        currencyCode: 'EUR',
        monthStartDay: 5,
        updatedAt: DateTime.utc(2026, 1, 1),
      );
      final orchestrator = buildOrchestrator();

      await orchestrator.syncWith(remote, localSettings: localSettings);
      remote.bundleUploads = 0;

      final result = await orchestrator.syncWith(
        remote,
        localSettings: localSettings,
      );

      expect(result.remoteUnchanged, isTrue);
      expect(remote.bundleUploads, 1);
      expect(remote.uploadedSettings, localSettings);
    });
  });

  group('mergeBundle', () {
    SyncBundle bundleWith(Map<String, CsvTable> tables) =>
        const SyncBundleCodec().decode(
          const SyncBundleCodec().encode(tables: tables),
        );

    test('runs the same tombstone-first protocol as a sync', () async {
      await writeTable('budgets.csv', CsvSchema.budgetColumns, [
        {
          'id': 'b1',
          'name': 'Deleted here',
          'updatedAt': '2020-01-02T00:00:00.000Z',
        },
      ]);
      await writeTable(deletedRecordsFileName, CsvSchema.deletedRecordColumns, [
        tombstone(
          tableName: 'budgets.csv',
          recordId: 'b1',
          deletedAt: '2021-01-01T00:00:00.000Z',
        ),
      ]);

      // The bundle was exported before the delete, so it still has b1.
      final summary = await buildOrchestrator().mergeBundle(
        bundleWith({
          'budgets.csv': (
            headers: CsvSchema.budgetColumns,
            rows: [
              {
                'id': 'b1',
                'name': 'Deleted here',
                'updatedAt': '2020-01-02T00:00:00.000Z',
              },
            ],
          ),
          'expenses.csv': (
            headers: CsvSchema.expenseColumns,
            rows: [
              {
                'id': 'e1',
                'amount': '12',
                'updatedAt': '2020-01-03T00:00:00.000Z',
              },
            ],
          ),
        }),
      );

      expect(
        await readTable('budgets.csv'),
        isEmpty,
        reason: 'the local tombstone suppresses the imported row',
      );
      expect(await readTable('expenses.csv'), hasLength(1));
      expect(summary.counts['budgets.csv'], 0);
      expect(summary.counts['expenses.csv'], 1);
      expect(summary.total, 1);
      expect(
        (await readTable(deletedRecordsFileName)).single['recordId'],
        'b1',
        reason: 'the tombstone is kept so other devices learn the delete',
      );
    });

    test('leaves tables the bundle does not carry untouched', () async {
      await writeTable('savings.csv', CsvSchema.savingsColumns, [
        {
          'id': 's1',
          'name': 'Keep me',
          'updatedAt': '2020-01-02T00:00:00.000Z',
        },
      ]);

      final summary = await buildOrchestrator().mergeBundle(
        bundleWith({
          'budgets.csv': (
            headers: CsvSchema.budgetColumns,
            rows: [
              {
                'id': 'b1',
                'name': 'Imported',
                'updatedAt': '2020-01-02T00:00:00.000Z',
              },
            ],
          ),
        }),
      );

      expect(summary.counts.keys, ['budgets.csv']);
      expect(await readTable('savings.csv'), hasLength(1));
    });

    test('replaceExisting swaps rows and clears stale tombstones', () async {
      await writeTable(deletedRecordsFileName, CsvSchema.deletedRecordColumns, [
        tombstone(
          tableName: 'savings.csv',
          recordId: 's1',
          deletedAt: '2021-01-01T00:00:00.000Z',
        ),
      ]);

      final summary = await buildOrchestrator().mergeBundle(
        bundleWith({
          'savings.csv': (
            headers: CsvSchema.savingsColumns,
            rows: [
              {
                'id': 's1',
                'name': 'Restored',
                'updatedAt': '2020-01-02T00:00:00.000Z',
              },
            ],
          ),
        }),
        replaceExisting: true,
      );

      expect(summary.counts['savings.csv'], 1);
      expect(await readTable('savings.csv'), hasLength(1));
      expect(
        await readTable(deletedRecordsFileName),
        isEmpty,
        reason: 'a stale tombstone would suppress the row on the next sync',
      );
    });
  });
}
