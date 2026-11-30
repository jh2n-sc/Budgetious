import 'package:budgetious/core/csv/csv_schema.dart';
import 'package:budgetious/core/csv/csv_store.dart';
import 'package:budgetious/core/storage/storage_paths.dart';

import '../domain/leftover_pool.dart';

/// Reads and writes the single-row `leftovers.csv` rollover pool.
class LeftoverRepository {
  LeftoverRepository({required CsvStore store, required StoragePaths paths})
      : _store = store,
        _paths = paths;

  final CsvStore _store;
  final StoragePaths _paths;

  Future<LeftoverPool?> fetch() async {
    final file = await _paths.leftoversFile();
    final rows = await _store.readAll(file);
    if (rows.isEmpty) {
      return null;
    }
    return LeftoverPool.fromCsvRow(
      CsvSchema.leftoverColumns
          .map((column) => rows.first[column] ?? '')
          .toList(),
    );
  }

  Future<void> save(LeftoverPool pool) async {
    final file = await _paths.leftoversFile();
    final values = pool.toCsvRow();
    final row = {
      for (var i = 0; i < CsvSchema.leftoverColumns.length; i++)
        CsvSchema.leftoverColumns[i]: values[i],
    };
    await _store.writeAll(file, CsvSchema.leftoverColumns, [row]);
  }
}
