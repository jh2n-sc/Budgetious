import 'dart:io';

import 'package:budgetious/core/storage/storage_paths.dart';
import 'package:budgetious/core/storage/table_registry.dart';

export 'package:budgetious/core/storage/table_registry.dart'
    show deletedRecordsFileName;

/// One local CSV file that participates in cloud sync and whole-app backups.
///
/// [headers] is the canonical column order and [resolve] maps the file name to
/// its on-disk location through [StoragePaths].
class SyncTable {
  const SyncTable({
    required this.fileName,
    required this.headers,
    required this.resolve,
  });

  final String fileName;
  final List<String> headers;
  final Future<File> Function(StoragePaths paths) resolve;
}

/// The nine CSV tables synced via `budgetious_sync.zip` and bundled by the
/// whole-app import/export card.
///
/// Built from [appDataTables] so sync and local storage can never disagree
/// about which files exist. `deleted_records.csv` is first in spirit: sync and
/// import merge it before every other table so tombstones suppress re-inserted
/// rows.
final List<SyncTable> syncedTables = [
  for (final table in appDataTables)
    SyncTable(
      fileName: table.fileName,
      headers: table.headers,
      resolve: table.resolve,
    ),
];
