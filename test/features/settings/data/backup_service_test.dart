import 'dart:convert';
import 'dart:io';

import 'package:budgetious/core/storage/storage_paths.dart';
import 'package:budgetious/features/settings/data/backup_service.dart';
import 'package:budgetious/features/settings/domain/app_settings.dart';
import 'package:flutter_test/flutter_test.dart';

/// Points [StoragePaths] at a temporary directory tree.
class _TempStoragePaths extends StoragePaths {
  _TempStoragePaths(this.root);

  final Directory root;

  @override
  Future<Directory> dataDir() async => root;

  @override
  Future<Directory> backupsDir() async {
    final dir = Directory('${root.path}/backups');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }
}

void main() {
  late Directory root;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('budgetious_backup_test');
  });

  tearDown(() async {
    if (await root.exists()) {
      await root.delete(recursive: true);
    }
  });

  Future<void> writeCsv(String name, String content) async {
    await File('${root.path}/$name').writeAsString(content);
  }

  test('createSnapshot copies every existing synced CSV file', () async {
    await writeCsv('budgets.csv', 'id,name\nb1,Food\n');
    await writeCsv('expenses.csv', 'id,amount\ne1,10\n');
    // categories.csv intentionally absent: missing files are skipped.

    final service = BackupService(
      storagePaths: _TempStoragePaths(root),
      clock: () => DateTime.utc(2026, 5, 1, 12, 30),
    );

    final snapshot = await service.createSnapshot(
      strategy: BackupStrategy.timestamped,
      maxCount: 5,
    );

    expect(snapshot, isNotNull);
    final files = snapshot!.directory.listSync().whereType<File>().toList();
    expect(files.map((file) => file.uri.pathSegments.last).toSet(), {
      'budgets.csv',
      'expenses.csv',
    });
    expect(
      await File('${snapshot.directory.path}/budgets.csv').readAsString(),
      'id,name\nb1,Food\n',
    );
  });

  test('createSnapshot stores a local clock as UTC and round-trips', () async {
    await writeCsv('budgets.csv', 'id,name\nb1,Food\n');
    await writeCsv('expenses.csv', 'id,amount\ne1,10\n');

    // A "DateTime.now()"-style local clock: not UTC.
    final local = DateTime(2026, 5, 1, 14, 30, 15, 250, 400);
    final service = BackupService(
      storagePaths: _TempStoragePaths(root),
      clock: () => local,
    );

    final created = await service.createSnapshot(
      strategy: BackupStrategy.timestamped,
      maxCount: 5,
    );

    expect(created, isNotNull);
    // The folder name (and therefore the snapshot) must be true UTC so
    // `_parseFolderName` returns the same instant on the next read.
    expect(created!.createdAt.isUtc, isTrue);
    expect(created.createdAt, local.toUtc());

    final listed = await service.listSnapshots();
    expect(listed, hasLength(1));
    expect(listed.single.name, created.name);
    expect(listed.single.createdAt.isUtc, isTrue);
    expect(listed.single.createdAt, local.toUtc());
    // Backdating is visible through `toLocal()` without timezone drift.
    expect(listed.single.createdAt.toLocal(), local);
    expect(listed.single.fileCount, 2);
  });

  test('listSnapshots counts the CSV files in each snapshot', () async {
    await writeCsv('budgets.csv', 'id,name\nb1,Food\n');
    final service = BackupService(
      storagePaths: _TempStoragePaths(root),
      clock: () => DateTime.utc(2026, 5, 1, 9),
    );

    final created = await service.createSnapshot(
      strategy: BackupStrategy.timestamped,
      maxCount: 5,
    );

    expect(created, isNotNull);
    // The folder really holds one CSV, and both the fresh result and the
    // re-listed snapshot report it.
    expect(created!.fileCount, 1);
    expect(await service.countSnapshotFiles(created), 1);
    expect((await service.listSnapshots()).single.fileCount, 1);
    // The constructor default keeps hand-built snapshots valid.
    expect(
      BackupSnapshot(
        directory: created.directory,
        createdAt: created.createdAt,
      ).fileCount,
      0,
    );
  });

  test('createSnapshot returns null when no CSV files exist', () async {
    final service = BackupService(
      storagePaths: _TempStoragePaths(root),
      clock: () => DateTime.utc(2026, 5, 1),
    );

    expect(
      await service.createSnapshot(
        strategy: BackupStrategy.timestamped,
        maxCount: 5,
      ),
      isNull,
    );
    expect(await service.listSnapshots(), isEmpty);
  });

  test('createSnapshot prunes to the configured maximum', () async {
    await writeCsv('budgets.csv', 'id,name\nb1,Food\n');
    var tick = DateTime.utc(2026, 5, 1, 8);
    final service = BackupService(
      storagePaths: _TempStoragePaths(root),
      clock: () {
        final now = tick;
        tick = tick.add(const Duration(hours: 1));
        return now;
      },
    );

    for (var i = 0; i < 4; i++) {
      await service.createSnapshot(
        strategy: BackupStrategy.timestamped,
        maxCount: 2,
      );
    }

    final snapshots = await service.listSnapshots();
    expect(snapshots, hasLength(2));
    // Newest first: the two latest ticks survive.
    expect(snapshots.first.createdAt, DateTime.utc(2026, 5, 1, 11));
    expect(snapshots.last.createdAt, DateTime.utc(2026, 5, 1, 10));
  });

  test('single strategy keeps only the newest snapshot', () async {
    await writeCsv('budgets.csv', 'id,name\nb1,Food\n');
    var tick = DateTime.utc(2026, 5, 1, 8);
    final service = BackupService(
      storagePaths: _TempStoragePaths(root),
      clock: () {
        final now = tick;
        tick = tick.add(const Duration(hours: 1));
        return now;
      },
    );

    for (var i = 0; i < 3; i++) {
      await service.createSnapshot(
        strategy: BackupStrategy.single,
        maxCount: 10,
      );
    }

    final snapshots = await service.listSnapshots();
    expect(snapshots, hasLength(1));
    expect(snapshots.single.createdAt, DateTime.utc(2026, 5, 1, 10));
  });

  test('deleteSnapshot removes only the targeted snapshot folder', () async {
    final service = BackupService(storagePaths: _TempStoragePaths(root));
    final target = Directory('${root.path}/backups/20260501-090000-000000000');
    final sibling = Directory('${root.path}/backups/20260501-100000-000000000');
    await target.create(recursive: true);
    await File('${target.path}/budgets.csv').writeAsString('id,name\nb1,F\n');
    await sibling.create(recursive: true);
    await File('${sibling.path}/budgets.csv').writeAsString('id,name\nb1,F\n');

    final snapshot = BackupSnapshot(
      directory: target,
      createdAt: DateTime.utc(2026, 5, 1, 9),
      fileCount: 1,
    );

    expect(await service.deleteSnapshot(snapshot), isTrue);
    expect(await target.exists(), isFalse);
    expect(await sibling.exists(), isTrue);
    expect(await File('${sibling.path}/budgets.csv').exists(), isTrue);
    // The surviving snapshot is still listed, so nothing else was touched.
    final listed = await service.listSnapshots();
    expect(listed, hasLength(1));
    expect(listed.single.name, '20260501-100000-000000000');
  });

  test(
    'deleteSnapshot returns false when the folder is already gone',
    () async {
      final service = BackupService(storagePaths: _TempStoragePaths(root));
      final missing = Directory(
        '${root.path}/backups/20260501-090000-000000000',
      );

      final snapshot = BackupSnapshot(
        directory: missing,
        createdAt: DateTime.utc(2026, 5, 1, 9),
      );

      expect(await snapshot.directory.exists(), isFalse);
      expect(await service.deleteSnapshot(snapshot), isFalse);
    },
  );

  test('deleteSnapshot refuses invalid folder names', () async {
    final service = BackupService(storagePaths: _TempStoragePaths(root));
    final backups = Directory('${root.path}/backups');
    await backups.create(recursive: true);
    final notASnapshot = Directory('${backups.path}/not-a-snapshot');
    await notASnapshot.create(recursive: true);
    await File('${notASnapshot.path}/keep.txt').writeAsString('keep');

    for (final name in ['not-a-snapshot', '', '..', '2026-05-01']) {
      final candidate = BackupSnapshot(
        directory: Directory('${backups.path}/$name'),
        createdAt: DateTime.utc(2026, 5, 1),
      );
      expect(
        await service.deleteSnapshot(candidate),
        isFalse,
        reason: 'should refuse "$name"',
      );
    }

    // Nothing was removed by the refused attempts.
    expect(await notASnapshot.exists(), isTrue);
    expect(await File('${notASnapshot.path}/keep.txt').readAsString(), 'keep');
    expect(await backups.exists(), isTrue);
  });

  test('prune keeps the newest snapshots and reports deletions', () async {
    final service = BackupService(storagePaths: _TempStoragePaths(root));
    expect(await service.listSnapshots(), isEmpty);

    for (final hour in [8, 9, 10]) {
      final dir = Directory(
        '${root.path}/backups/20260501-${hour.toString().padLeft(2, '0')}'
        '0000-000000000',
      );
      await dir.create(recursive: true);
    }

    final deleted = await service.prune(maxCount: 1);

    expect(deleted, 2);
    expect(await service.listSnapshots(), hasLength(1));
  });

  test('prune never deletes below the minimum count', () async {
    final service = BackupService(storagePaths: _TempStoragePaths(root));
    final dir = Directory('${root.path}/backups/20260501-080000-000000000');
    await dir.create(recursive: true);

    expect(await service.prune(maxCount: 0), 0);
    expect(await service.listSnapshots(), hasLength(1));
  });

  group('custom backups directory', () {
    test('createSnapshot creates and writes into a missing custom dir',
        () async {
      await writeCsv('budgets.csv', 'id,name\nb1,Food\n');
      final customPath = '${root.path}/custom_backups';
      final service = BackupService(
        storagePaths: _TempStoragePaths(root),
        clock: () => DateTime.utc(2026, 5, 1, 9),
        customBackupsDirPath: '  $customPath  ',
      );

      final resolved = await service.currentBackupsDir();
      expect(resolved.path, customPath);

      final created = await service.createSnapshot(
        strategy: BackupStrategy.timestamped,
        maxCount: 5,
      );

      expect(created, isNotNull);
      expect(created!.directory.parent.path, customPath);
      expect(
        await File('${created.directory.path}/budgets.csv').readAsString(),
        'id,name\nb1,Food\n',
      );
      // The default location is never resolved, so it is not even created.
      expect(await Directory('${root.path}/backups').exists(), isFalse);
      expect((await service.listSnapshots()).single.name, created.name);
    });

    test('listSnapshots returns an empty list for a missing custom dir',
        () async {
      final service = BackupService(
        storagePaths: _TempStoragePaths(root),
        customBackupsDirPath: '${root.path}/gone',
      );

      expect(await service.listSnapshots(), const <BackupSnapshot>[]);
      // Listing must not resurrect the folder.
      expect(await Directory('${root.path}/gone').exists(), isFalse);
    });

    test('prune and deleteSnapshot work inside the custom dir', () async {
      final customPath = '${root.path}/custom_backups';
      final service = BackupService(
        storagePaths: _TempStoragePaths(root),
        customBackupsDirPath: customPath,
      );

      for (final hour in [8, 9, 10]) {
        final dir = Directory(
          '$customPath/20260501-${hour.toString().padLeft(2, '0')}'
          '0000-000000000',
        );
        await dir.create(recursive: true);
      }

      expect(await service.listSnapshots(), hasLength(3));
      expect(await service.prune(maxCount: 2), 1);

      final remaining = await service.listSnapshots();
      expect(remaining, hasLength(2));
      expect(remaining.first.name, '20260501-100000-000000000');

      expect(await service.deleteSnapshot(remaining.first), isTrue);
      expect(
        await Directory('$customPath/20260501-100000-000000000').exists(),
        isFalse,
      );
      expect(await service.listSnapshots(), hasLength(1));
    });

    test('an empty or blank custom path falls back to the default dir',
        () async {
      final service = BackupService(
        storagePaths: _TempStoragePaths(root),
        customBackupsDirPath: '   ',
      );

      expect((await service.currentBackupsDir()).path, '${root.path}/backups');
    });

    test('currentBackupsDir does not create a missing custom dir', () async {
      final service = BackupService(
        storagePaths: _TempStoragePaths(root),
        customBackupsDirPath: '${root.path}/not_yet',
      );

      await service.currentBackupsDir();
      expect(await Directory('${root.path}/not_yet').exists(), isFalse);
    });
  });

  group('synced settings snapshot', () {
    test('names the settings snapshot file settings.json', () {
      expect(BackupService.settingsFileName, 'settings.json');
    });

    test('createSnapshot writes settings.json next to the CSVs', () async {
      await writeCsv('budgets.csv', 'id,name\nb1,Food\n');
      final service = BackupService(
        storagePaths: _TempStoragePaths(root),
        clock: () => DateTime.utc(2026, 5, 1, 12),
      );

      final snapshot = await service.createSnapshot(
        strategy: BackupStrategy.timestamped,
        maxCount: 5,
        settings: SyncedSettings(
          currencyCode: 'PHP',
          monthStartDay: 20,
          updatedAt: DateTime.utc(2026, 4, 1, 7),
        ),
      );

      expect(snapshot, isNotNull);
      final settingsFile = File(
        '${snapshot!.directory.path}/${BackupService.settingsFileName}',
      );
      expect(await settingsFile.exists(), isTrue);

      final decoded =
          jsonDecode(await settingsFile.readAsString()) as Map<String, dynamic>;
      expect(decoded['currencyCode'], 'PHP');
      expect(decoded['monthStartDay'], 20);
      expect(
        decoded['updatedAt'],
        DateTime.utc(2026, 4, 1, 7).toIso8601String(),
      );
      // The JSON file does not inflate the CSV file count.
      expect(snapshot.fileCount, 1);
      expect(await service.countSnapshotFiles(snapshot), 1);
      expect((await service.listSnapshots()).single.fileCount, 1);
    });

    test('createSnapshot omits settings.json when settings are empty',
        () async {
      await writeCsv('budgets.csv', 'id,name\nb1,Food\n');
      final service = BackupService(
        storagePaths: _TempStoragePaths(root),
        clock: () => DateTime.utc(2026, 5, 1, 12),
      );

      final snapshot = await service.createSnapshot(
        strategy: BackupStrategy.timestamped,
        maxCount: 5,
        // Only a timestamp: nothing worth syncing, so no file is written.
        settings: SyncedSettings(updatedAt: DateTime.utc(2026, 4, 1)),
      );

      expect(snapshot, isNotNull);
      expect(
        await File(
          '${snapshot!.directory.path}/${BackupService.settingsFileName}',
        ).exists(),
        isFalse,
      );
      expect(snapshot.fileCount, 1);
    });

    test('createSnapshot omits settings.json when no settings are passed',
        () async {
      await writeCsv('budgets.csv', 'id,name\nb1,Food\n');
      final service = BackupService(
        storagePaths: _TempStoragePaths(root),
        clock: () => DateTime.utc(2026, 5, 1, 12),
      );

      final snapshot = await service.createSnapshot(
        strategy: BackupStrategy.timestamped,
        maxCount: 5,
      );

      expect(snapshot, isNotNull);
      expect(
        await File(
          '${snapshot!.directory.path}/${BackupService.settingsFileName}',
        ).exists(),
        isFalse,
      );
      expect(snapshot.fileCount, 1);
    });

    test('pruning keeps the newest snapshot with its settings file', () async {
      await writeCsv('budgets.csv', 'id,name\nb1,Food\n');
      var tick = DateTime.utc(2026, 5, 1, 8);
      final service = BackupService(
        storagePaths: _TempStoragePaths(root),
        clock: () {
          final now = tick;
          tick = tick.add(const Duration(hours: 1));
          return now;
        },
      );

      for (var i = 0; i < 3; i++) {
        await service.createSnapshot(
          strategy: BackupStrategy.timestamped,
          maxCount: 2,
          settings: const SyncedSettings(currencyCode: 'EUR'),
        );
      }

      final snapshots = await service.listSnapshots();
      expect(snapshots, hasLength(2));
      for (final snapshot in snapshots) {
        expect(
          await File(
            '${snapshot.directory.path}/${BackupService.settingsFileName}',
          ).exists(),
          isTrue,
        );
        expect(snapshot.fileCount, 1);
      }
    });
  });
}
