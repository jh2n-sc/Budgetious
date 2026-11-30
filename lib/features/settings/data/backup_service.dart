import 'dart:io';

import 'package:budgetious/core/storage/storage_paths.dart';

import '../domain/app_settings.dart';

/// Snapshot of the CSV files written before a cloud sync.
class BackupSnapshot {
  const BackupSnapshot({required this.directory, required this.createdAt});

  final Directory directory;
  final DateTime createdAt;

  /// Timestamped folder name inside the backups directory.
  String get name =>
      directory.uri.pathSegments.where((segment) => segment.isNotEmpty).last;
}

/// Copies the local CSV files into a timestamped folder before a cloud sync,
/// then prunes old snapshots down to the configured retention count.
///
/// Runs entirely on local disk so a failed sync can never lose local data.
class BackupService {
  BackupService({
    required StoragePaths storagePaths,
    DateTime Function()? clock,
  })  : _storagePaths = storagePaths,
        _clock = clock ?? DateTime.now;

  final StoragePaths _storagePaths;
  final DateTime Function() _clock;

  /// Writes a snapshot of every synced CSV file and prunes older snapshots.
  ///
  /// Returns the new snapshot, or `null` when none of the source files exist
  /// yet (a brand-new install has nothing worth backing up).
  Future<BackupSnapshot?> createSnapshot({
    required BackupStrategy strategy,
    required int maxCount,
  }) async {
    final files = await _storagePaths.syncedFiles();
    final existing = <File>[];
    for (final file in files) {
      if (await file.exists()) {
        existing.add(file);
      }
    }
    if (existing.isEmpty) {
      return null;
    }

    final createdAt = _clock();
    final backupsDir = await _storagePaths.backupsDir();
    final snapshotDir = Directory(
      '${backupsDir.path}${Platform.pathSeparator}${_folderName(createdAt)}',
    );
    await snapshotDir.create(recursive: true);

    for (final file in existing) {
      final name = file.uri.pathSegments.last;
      await file.copy(
        '${snapshotDir.path}${Platform.pathSeparator}$name',
      );
    }

    await prune(
      maxCount:
          strategy == BackupStrategy.single ? singleBackupCount : maxCount,
    );

    return BackupSnapshot(directory: snapshotDir, createdAt: createdAt);
  }

  /// Lists snapshots newest first.
  Future<List<BackupSnapshot>> listSnapshots() async {
    final backupsDir = await _storagePaths.backupsDir();
    final snapshots = <BackupSnapshot>[];
    await for (final entity in backupsDir.list()) {
      if (entity is! Directory) {
        continue;
      }
      final createdAt = _parseFolderName(
          entity.uri.pathSegments.where((segment) => segment.isNotEmpty).last);
      if (createdAt == null) {
        continue;
      }
      snapshots.add(BackupSnapshot(directory: entity, createdAt: createdAt));
    }
    snapshots.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return snapshots;
  }

  /// Deletes every snapshot beyond the newest [maxCount].
  ///
  /// Returns the number of deleted snapshots.
  Future<int> prune({required int maxCount}) async {
    final keep = maxCount < minBackupCount ? minBackupCount : maxCount;
    final snapshots = await listSnapshots();
    var deleted = 0;
    for (final snapshot in snapshots.skip(keep)) {
      if (await snapshot.directory.exists()) {
        await snapshot.directory.delete(recursive: true);
        deleted++;
      }
    }
    return deleted;
  }

  static String _folderName(DateTime time) {
    String two(int value) => value.toString().padLeft(2, '0');
    String three(int value) => value.toString().padLeft(3, '0');
    String six(int value) => value.toString().padLeft(6, '0');
    return '${time.year}${two(time.month)}${two(time.day)}'
        '-${two(time.hour)}${two(time.minute)}${two(time.second)}'
        '-${three(time.millisecond)}${six(time.microsecond)}';
  }

  static DateTime? _parseFolderName(String name) {
    final match = RegExp(
      r'^(\d{4})(\d{2})(\d{2})-(\d{2})(\d{2})(\d{2})-(\d{3})(\d{6})$',
    ).firstMatch(name);
    if (match == null) {
      return null;
    }
    int group(int index) => int.parse(match.group(index)!);
    return DateTime.utc(
      group(1),
      group(2),
      group(3),
      group(4),
      group(5),
      group(6),
      group(7),
      group(8),
    );
  }
}
