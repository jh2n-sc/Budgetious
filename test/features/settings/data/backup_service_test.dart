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
    expect(
      files.map((file) => file.uri.pathSegments.last).toSet(),
      {'budgets.csv', 'expenses.csv'},
    );
    expect(
      await File('${snapshot.directory.path}/budgets.csv').readAsString(),
      'id,name\nb1,Food\n',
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
}
