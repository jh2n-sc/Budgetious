import 'package:budgetious/core/csv/csv_store.dart';
import 'package:budgetious/core/storage/storage_paths.dart';
import 'package:budgetious/features/settings/domain/app_settings.dart';

import '../data/remote_csv_store.dart';
import '../data/sync_bundle_codec.dart';
import '../data/sync_tables.dart';
import 'sync_engine.dart';

/// Headers plus rows for one CSV table, as the bundle codec expects them.
typedef CsvTable = ({List<String> headers, List<Map<String, String>> rows});

/// Runs before the local CSVs are touched so the caller can snapshot them.
///
/// Returns a warning to surface next to the run result, or `null` when the
/// snapshot succeeded (or was skipped). A backup must never block a sync.
typedef PreSyncBackup = Future<String?> Function();

/// What one bundle sync merged, per table, plus what it noticed on the way.
class SyncRunResult {
  const SyncRunResult({
    required this.mergedRows,
    required this.conflicts,
    required this.remoteUnchanged,
    this.backupWarning,
    this.mergedSettings,
  });

  /// Resulting local row count per CSV file name.
  final Map<String, int> mergedRows;

  /// Rows that existed on both sides with different content.
  final List<SyncConflict> conflicts;

  /// True when the remote bundle was already the one this device uploaded, so
  /// it was not downloaded again.
  final bool remoteUnchanged;

  /// Set when the pre-sync snapshot failed; the sync still ran.
  final String? backupWarning;

  /// The synced preferences the bundle ended up carrying, or `null` when the
  /// caller passed no local settings.
  final SyncedSettings? mergedSettings;

  int get totalRows => mergedRows.values.fold(0, (sum, rows) => sum + rows);
}

/// Rows written per CSV file after an archive import merge.
class SyncMergeSummary {
  const SyncMergeSummary({required this.counts});

  /// Resulting local row count per CSV file name.
  final Map<String, int> counts;

  int get total => counts.values.fold(0, (sum, count) => sum + count);
}

/// Remembers the metadata of the bundle this device last wrote to a target.
///
/// A repeat sync can then skip downloading a bundle it already has: when the
/// remote still reports the hash (or revision, for vendors without a hash) of
/// our own upload, its content cannot be newer than the rows we merged there.
class SyncFingerprint {
  final Map<String, RemoteBundleMetadata> _lastWritten =
      <String, RemoteBundleMetadata>{};

  /// Whether a bundle was recorded for [targetKey] at all.
  bool hasRecordFor(String targetKey) => _lastWritten.containsKey(targetKey);

  /// Whether [current] still describes the bundle this device last wrote.
  bool matches(String targetKey, RemoteBundleMetadata? current) {
    final last = _lastWritten[targetKey];
    if (last == null || current == null) {
      return false;
    }

    final lastHash = last.contentHash;
    final currentHash = current.contentHash;
    if (lastHash != null && currentHash != null) {
      return lastHash == currentHash;
    }
    final lastRevision = last.revision;
    return lastRevision != null && lastRevision == current.revision;
  }

  void record(String targetKey, RemoteBundleMetadata? metadata) {
    if (metadata == null) {
      _lastWritten.remove(targetKey);
      return;
    }
    _lastWritten[targetKey] = metadata;
  }

  void forget(String targetKey) => _lastWritten.remove(targetKey);
}

/// The single multi-table, tombstone-first merge protocol for every path that
/// brings remote CSV rows onto this device: cloud/folder sync and whole-app ZIP
/// import.
///
/// The protocol is the same in both cases: `deleted_records.csv` is merged and
/// persisted first, then every data table is merged row-by-row on its `id`,
/// filtered through the resulting tombstones (so a hard delete can never be
/// resurrected by a stale remote copy), and written back through [CsvStore].
///
/// Pure Dart: it reads and writes through a [CsvStore] and a
/// [StoragePaths]-resolved file, and reaches the outside world only through the
/// injected [RemoteCsvStore] and [PreSyncBackup] callback, so it is unit-tested
/// without Riverpod.
class SyncOrchestrator {
  SyncOrchestrator({
    required this.paths,
    required this.store,
    SyncEngine? engine,
    SyncBundleCodec? codec,
    SyncFingerprint? fingerprint,
  })  : _engine = engine ?? const SyncEngine(),
        _codec = codec ?? const SyncBundleCodec(),
        _fingerprint = fingerprint ?? SyncFingerprint();

  final StoragePaths paths;
  final CsvStore store;

  final SyncEngine _engine;
  final SyncBundleCodec _codec;
  final SyncFingerprint _fingerprint;

  /// Merges the local CSVs with [remote] (a cloud drive or a folder) and
  /// writes the merged result back both locally and remotely.
  ///
  /// [targetKey] identifies the destination in the [SyncFingerprint] cache, so
  /// switching targets never reuses another vendor's metadata. [backup] runs
  /// before any local file is touched.
  ///
  /// The single `.zip` bundle is preferred. When it does not exist remotely
  /// yet, the legacy per-file CSVs are pulled once so existing cloud users
  /// migrate seamlessly: the merged result is written back as a bundle.
  ///
  /// [localSettings] is merged with the settings the remote manifest carries
  /// and the winner is written back into the uploaded manifest, so synced
  /// preferences follow the same last-write-wins rule as the rows.
  /// [onSettingsMerged] is called only when that merge changed something, so a
  /// caller can persist the adopted values without a write on every sync.
  Future<SyncRunResult> syncWith(
    RemoteCsvStore remote, {
    String targetKey = '',
    PreSyncBackup? backup,
    String bundleFileName = SyncBundleCodec.bundleFileName,
    SyncedSettings? localSettings,
    Future<void> Function(SyncedSettings settings)? onSettingsMerged,
  }) async {
    final backupWarning = await backup?.call();

    final conflicts = <SyncConflict>[];
    final remoteUnchanged = await _remoteBundleUnchanged(
      remote,
      targetKey,
      bundleFileName,
    );

    final Map<String, List<Map<String, String>>> remoteTables;
    SyncedSettings? remoteSettings;
    if (remoteUnchanged) {
      remoteTables = const <String, List<Map<String, String>>>{};
    } else {
      final download = await remote.downloadBundle(bundleFileName);
      if (download == null) {
        remoteTables = await _downloadLegacyTables(remote);
      } else {
        final decodedBundle = _codec.decode(download.bytes);
        remoteTables = decodedBundle.tables;
        remoteSettings = decodedBundle.settings;
      }
    }

    final merged = await _mergeTables(
      incoming: remoteTables,
      tables: syncedTables,
      conflicts: conflicts,
    );

    SyncedSettings? mergedSettings;
    if (localSettings != null) {
      mergedSettings = _engine.mergeSyncedSettings(
        local: localSettings,
        remote: remoteSettings,
      );
      if (mergedSettings != localSettings) {
        await onSettingsMerged?.call(mergedSettings);
      }
    }

    final metadata = await remote.uploadBundle(
      bundleFileName,
      _codec.encode(tables: merged, settings: mergedSettings),
    );
    _fingerprint.record(targetKey, metadata);

    return SyncRunResult(
      mergedRows: {
        for (final entry in merged.entries) entry.key: entry.value.rows.length,
      },
      conflicts: conflicts,
      remoteUnchanged: remoteUnchanged,
      backupWarning: backupWarning,
      mergedSettings: mergedSettings,
    );
  }

  /// Merges an imported [bundle] into the local CSVs, returning the resulting
  /// row count per table.
  ///
  /// Only tables present in [bundle] are written. When [replaceExisting] is
  /// `false` (the default) the rows go through the exact same tombstone-first
  /// merge as a sync; when `true` the bundle's rows replace the local ones.
  /// [backup] runs before anything is written.
  Future<SyncMergeSummary> mergeBundle(
    SyncBundle bundle, {
    bool replaceExisting = false,
    PreSyncBackup? backup,
  }) async {
    await backup?.call();

    final merged = await _mergeTables(
      incoming: bundle.tables,
      tables: syncedTables.where(
        (table) => bundle.tables.containsKey(table.fileName),
      ),
      replaceExisting: replaceExisting,
    );

    // Replacing every table with a bundle that carries no tombstones must not
    // leave local tombstones behind: they would suppress the imported rows on
    // the next sync.
    if (replaceExisting && !bundle.tables.containsKey(deletedRecordsFileName)) {
      final tombstoneTable = _tombstoneTable;
      await store.writeAll(
        await tombstoneTable.resolve(paths),
        tombstoneTable.headers,
        const <Map<String, String>>[],
      );
    }

    return SyncMergeSummary(
      counts: {
        for (final entry in merged.entries) entry.key: entry.value.rows.length,
      },
    );
  }

  /// Whether the remote still holds the bundle this device last uploaded.
  Future<bool> _remoteBundleUnchanged(
    RemoteCsvStore remote,
    String targetKey,
    String bundleFileName,
  ) async {
    if (!_fingerprint.hasRecordFor(targetKey)) {
      return false;
    }
    final metadata = await remote.fetchBundleMetadata(bundleFileName);
    return _fingerprint.matches(targetKey, metadata);
  }

  /// Fetches the legacy per-file CSVs so an existing cloud account migrates
  /// into a single bundle on its first sync.
  Future<Map<String, List<Map<String, String>>>> _downloadLegacyTables(
    RemoteCsvStore remote,
  ) async {
    final tables = <String, List<Map<String, String>>>{};
    for (final table in syncedTables) {
      tables[table.fileName] = await remote.download(table.fileName);
    }
    return tables;
  }

  /// The tombstone-first merge itself.
  ///
  /// `deleted_records.csv` is merged and written first; the tombstones it ends
  /// up with are then used to filter every data table, which both keeps a
  /// deleted row out of the local CSVs and strips it from the merged bundle.
  Future<Map<String, CsvTable>> _mergeTables({
    required Map<String, List<Map<String, String>>> incoming,
    required Iterable<SyncTable> tables,
    List<SyncConflict>? conflicts,
    bool replaceExisting = false,
  }) async {
    final selected = tables.toList(growable: false);
    final merged = <String, CsvTable>{};

    final tombstoneTable = _tombstoneTable;
    final persistTombstones = selected.any(
      (table) => table.fileName == deletedRecordsFileName,
    );
    final tombstones = await _mergeTombstones(
      tombstoneTable,
      incoming[deletedRecordsFileName] ?? const <Map<String, String>>[],
      replaceExisting: replaceExisting,
      persist: persistTombstones,
    );

    for (final table in selected) {
      if (table.fileName == deletedRecordsFileName) {
        merged[deletedRecordsFileName] = (
          headers: tombstoneTable.headers,
          rows: tombstones,
        );
        continue;
      }

      final file = await table.resolve(paths);
      final incomingRows =
          incoming[table.fileName] ?? const <Map<String, String>>[];

      final List<Map<String, String>> rows;
      if (replaceExisting) {
        rows = incomingRows;
      } else {
        final local = await store.readAll(file);
        conflicts?.addAll(
          _engine.detectConflicts(
            local,
            incomingRows,
            'id',
            fileName: table.fileName,
            tableName: table.fileName,
            tombstones: tombstones,
          ),
        );
        rows = _engine
            .filterTombstoned(
              _engine.mergeRows(local, incomingRows, 'id'),
              tableName: table.fileName,
              tombstones: tombstones,
            )
            .values
            .toList(growable: false);
      }

      await store.writeAll(file, table.headers, rows);
      merged[table.fileName] = (headers: table.headers, rows: rows);
    }

    return merged;
  }

  /// Merges `deleted_records.csv`, writing it back only when [persist] is set.
  ///
  /// Tombstones are still read when they are not persisted, because an import
  /// that carries no tombstone table must honour the deletes this device
  /// already knows about.
  Future<List<Map<String, String>>> _mergeTombstones(
    SyncTable table,
    List<Map<String, String>> incoming, {
    required bool replaceExisting,
    required bool persist,
  }) async {
    final file = await table.resolve(paths);
    final rows = replaceExisting
        ? incoming
        : _engine
            .mergeRows(await store.readAll(file), incoming, 'id')
            .values
            .toList(growable: false);

    if (persist) {
      await store.writeAll(file, table.headers, rows);
    }
    return rows;
  }

  SyncTable get _tombstoneTable => syncedTables.firstWhere(
        (table) => table.fileName == deletedRecordsFileName,
      );
}
