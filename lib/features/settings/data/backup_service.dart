import 'dart:convert';
import 'dart:io';

import 'package:budgetious/core/storage/storage_paths.dart';

import '../domain/app_settings.dart';

/// Snapshot of the CSV files written before a cloud sync.
class BackupSnapshot {
  const BackupSnapshot({
    required this.directory,
    required this.createdAt,
    this.fileCount = 0,
  });

  final Directory directory;

  /// UTC creation time parsed from the snapshot folder name.
  final DateTime createdAt;

  /// Number of `.csv` files stored inside the snapshot folder.
  ///
  /// Defaults to `0` so callers that build a snapshot without scanning the
  /// disk stay valid; [BackupService.listSnapshots] fills it in.
  final int fileCount;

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
    String? customBackupsDirPath,
  })  : _storagePaths = storagePaths,
        _clock = clock ?? DateTime.now,
        _customBackupsDirPath = _normalize(customBackupsDirPath);

  final StoragePaths _storagePaths;
  final DateTime Function() _clock;

  /// User-chosen absolute path for snapshots; `null` keeps the app documents
  /// directory.
  final String? _customBackupsDirPath;

  /// Name of the synced-settings file stored inside a snapshot folder.
  static const String settingsFileName = 'settings.json';

  /// The folder snapshots are read from and written to.
  ///
  /// A custom folder is returned without creating it: a folder the user has
  /// since deleted or unmounted must stay absent, so [listSnapshots] can report
  /// an empty list instead of silently recreating it on a dead path.
  Future<Directory> currentBackupsDir() async {
    final custom = _customBackupsDirPath;
    if (custom == null) {
      return _storagePaths.backupsDir();
    }
    return Directory(custom);
  }

  static String? _normalize(String? path) {
    if (path == null) {
      return null;
    }
    final trimmed = path.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  /// Writes a snapshot of every synced CSV file and prunes older snapshots.
  ///
  /// When [settings] carries a synced value it is written as `settings.json`
  /// beside the CSVs, so a restore brings the currency and month start day
  /// back with the data. It is not counted as a CSV by [countCsvFiles].
  ///
  /// Returns the new snapshot, or `null` when none of the source files exist
  /// yet (a brand-new install has nothing worth backing up).
  Future<BackupSnapshot?> createSnapshot({
    required BackupStrategy strategy,
    required int maxCount,
    SyncedSettings? settings,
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

    final createdAt = _clock().toUtc();
    final backupsDir = await currentBackupsDir();
    await backupsDir.create(recursive: true);
    final snapshotDir = Directory(
      '${backupsDir.path}${Platform.pathSeparator}${_folderName(createdAt)}',
    );
    await snapshotDir.create(recursive: true);

    for (final file in existing) {
      final name = file.uri.pathSegments.last;
      await file.copy('${snapshotDir.path}${Platform.pathSeparator}$name');
    }

    if (settings != null && !settings.isEmpty) {
      final target =
          '${snapshotDir.path}${Platform.pathSeparator}$settingsFileName';
      await File(target).writeAsString(jsonEncode(settings.toJson()));
    }

    await prune(
      maxCount:
          strategy == BackupStrategy.single ? singleBackupCount : maxCount,
    );

    return BackupSnapshot(
      directory: snapshotDir,
      createdAt: createdAt,
      fileCount: existing.length,
    );
  }

  /// Lists snapshots newest first.
  Future<List<BackupSnapshot>> listSnapshots() async {
    final backupsDir = await currentBackupsDir();
    if (!await backupsDir.exists()) {
      return const [];
    }
    final snapshots = <BackupSnapshot>[];
    await for (final entity in backupsDir.list()) {
      if (entity is! Directory) {
        continue;
      }
      final createdAt = _parseFolderName(
        entity.uri.pathSegments.where((segment) => segment.isNotEmpty).last,
      );
      if (createdAt == null) {
        continue;
      }
      snapshots.add(
        BackupSnapshot(
          directory: entity,
          createdAt: createdAt,
          fileCount: await countCsvFiles(entity),
        ),
      );
    }
    snapshots.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return snapshots;
  }

  /// Counts the `.csv` files stored inside [snapshot]'s folder.
  Future<int> countSnapshotFiles(BackupSnapshot snapshot) =>
      countCsvFiles(snapshot.directory);

  /// Counts the `.csv` files inside [directory].
  ///
  /// Read-only and tolerant: a missing or unreadable folder counts as `0` so
  /// listing snapshots never throws in the Settings UI.
  Future<int> countCsvFiles(Directory directory) async {
    try {
      if (!await directory.exists()) {
        return 0;
      }
      var count = 0;
      await for (final entity in directory.list()) {
        if (entity is File && entity.path.toLowerCase().endsWith('.csv')) {
          count++;
        }
      }
      return count;
    } catch (_) {
      return 0;
    }
  }

  /// Deletes [snapshot] from disk.
  ///
  /// Returns `true` when a folder was removed and `false` when there was
  /// nothing to delete. Only timestamped snapshot folders inside the backups
  /// directory are ever eligible, so an invalid or unexpected name can never
  /// point the deletion at another path.
  Future<bool> deleteSnapshot(BackupSnapshot snapshot) async {
    if (_parseFolderName(snapshot.name) == null) {
      return false;
    }
    final backupsDir = await currentBackupsDir();
    final target = Directory(
      '${backupsDir.path}${Platform.pathSeparator}${snapshot.name}',
    );
    if (!await target.exists()) {
      return false;
    }
    await target.delete(recursive: true);
    return true;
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
