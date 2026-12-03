import 'dart:io';

import 'package:budgetious/core/csv/csv_schema.dart';
import 'package:budgetious/core/csv/csv_store.dart';
import 'package:budgetious/core/storage/storage_paths.dart';

/// Records and clears tombstones for deleted rows in `deleted_records.csv`.
///
/// A hard delete leaves no trace in the table's own CSV, so a later cloud sync
/// would treat the remote copy of the row as new and re-insert it. Every delete
/// therefore writes a tombstone here, and the sync merge drops any row whose
/// id has a tombstone at least as new as the row's own `updatedAt`.
///
/// Re-saving (or re-importing) a record clears its tombstone so an item can be
/// legitimately brought back.
class DeletionTracker {
  DeletionTracker({required CsvStore store, required StoragePaths paths})
      : _store = store,
        _paths = paths;

  final CsvStore _store;
  final StoragePaths _paths;

  /// The stable key of a tombstone row: `'$tableName:$recordId'`.
  static String compositeId(String tableName, String recordId) =>
      '$tableName:$recordId';

  /// Resolves `deleted_records.csv`, or `null` when the app documents
  /// directory is unavailable.
  ///
  /// Tombstones are best-effort on purpose: a storage hiccup must never fail
  /// the save or delete the user actually asked for.
  Future<File?> _deletedRecordsPath() async {
    try {
      return await _paths.deletedRecordsFile();
    } catch (_) {
      return null;
    }
  }

  /// Upserts a tombstone for [recordId] in [tableName].
  ///
  /// Empty [recordId]s are ignored because they cannot be matched back to a
  /// row (tie in with `SyncEngine.mergeRows` skipping id-less rows).
  Future<void> recordDeletion({
    required String tableName,
    required String recordId,
    DateTime? deletedAt,
  }) async {
    if (recordId.isEmpty) {
      return;
    }

    final file = await _deletedRecordsPath();
    if (file == null) {
      return;
    }

    final rows = await _store.readAll(file);
    final id = compositeId(tableName, recordId);
    final row = <String, String>{
      'id': id,
      'tableName': tableName,
      'recordId': recordId,
      'updatedAt': (deletedAt ?? DateTime.now()).toUtc().toIso8601String(),
    };

    final merged = <String, Map<String, String>>{
      for (final existing in rows)
        if ((existing['id'] ?? '').isNotEmpty) existing['id']!: existing,
    };
    merged[id] = row;

    await _store.writeAll(
      file,
      CsvSchema.deletedRecordColumns,
      merged.values.toList(growable: false),
    );
  }

  /// Removes the tombstone for a single record, if any.
  Future<void> clearDeletion({
    required String tableName,
    required String recordId,
  }) =>
      clearDeletions(tableName: tableName, recordIds: [recordId]);

  /// Removes the tombstones for [recordIds], if any.
  ///
  /// A missing or empty `deleted_records.csv` is left untouched, so a re-save
  /// of an existing record does not create the file.
  Future<void> clearDeletions({
    required String tableName,
    required Iterable<String> recordIds,
  }) async {
    final ids = <String>{
      for (final recordId in recordIds)
        if (recordId.isNotEmpty) compositeId(tableName, recordId),
    };
    if (ids.isEmpty) {
      return;
    }

    final file = await _deletedRecordsPath();
    if (file == null) {
      return;
    }

    final rows = await _store.readAll(file);
    if (rows.isEmpty) {
      return;
    }

    final remaining = rows
        .where((row) => !ids.contains(row['id'] ?? ''))
        .toList(growable: false);
    if (remaining.length == rows.length) {
      return;
    }

    await _store.writeAll(file, CsvSchema.deletedRecordColumns, remaining);
  }
}
