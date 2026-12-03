import 'package:budgetious/core/csv/csv_schema.dart';
import 'package:budgetious/core/csv/csv_store.dart';
import 'package:budgetious/core/csv/deletion_tracker.dart';
import 'package:budgetious/core/storage/storage_paths.dart';

import '../domain/monthly_goal.dart';

/// Reads and writes monthly goals (`goals.csv`), one row per month.
/// File name used for this table's tombstones in `deleted_records.csv`.
const String _goalsTable = 'goals.csv';

class GoalRepository {
  GoalRepository({required CsvStore store, required StoragePaths paths})
      : _store = store,
        _paths = paths;

  final CsvStore _store;
  final StoragePaths _paths;

  DeletionTracker get _tracker => DeletionTracker(store: _store, paths: _paths);

  Future<List<MonthlyGoal>> fetchAll() async {
    final file = await _paths.goalsFile();
    final rows = await _store.readAll(file);
    return [
      for (final row in rows)
        MonthlyGoal.fromCsvRow(
          CsvSchema.goalColumns.map((column) => row[column] ?? '').toList(),
        ),
    ];
  }

  Future<MonthlyGoal?> fetchForMonth(DateTime month) async {
    final key = MonthlyGoal.monthKey(month);
    for (final goal in await fetchAll()) {
      if (goal.csvMonth == key) {
        return goal;
      }
    }
    return null;
  }

  /// Upserts [goal], replacing any existing goal for the same month.
  Future<void> save(MonthlyGoal goal) async {
    final file = await _paths.goalsFile();
    final rows = await _store.readAll(file);
    final byMonth = <String, Map<String, String>>{
      for (final row in rows)
        if ((row['month'] ?? '').isNotEmpty) row['month']!: row,
    };
    byMonth[goal.csvMonth] = _rowFromGoal(goal);
    await _store.writeAll(file, CsvSchema.goalColumns, byMonth.values.toList());
    // Re-saving a goal clears any tombstone from an earlier delete.
    await _tracker.clearDeletion(tableName: _goalsTable, recordId: goal.id);
  }

  Future<void> delete(DateTime month) async {
    final file = await _paths.goalsFile();
    final rows = await _store.readAll(file);
    final key = MonthlyGoal.monthKey(month);
    final deleted = rows
        .where((row) => (row['month'] ?? '') == key)
        .toList(growable: false);
    final remaining = rows.where((row) => (row['month'] ?? '') != key).toList();
    await _store.writeAll(file, CsvSchema.goalColumns, remaining);
    // The row is removed by month, so the ids are read first and each one is
    // tombstoned so a sync cannot resurrect the goal from the remote copy.
    for (final row in deleted) {
      await _tracker.recordDeletion(
        tableName: _goalsTable,
        recordId: row['id'] ?? '',
      );
    }
  }

  Map<String, String> _rowFromGoal(MonthlyGoal goal) {
    final values = goal.toCsvRow();
    return {
      for (var i = 0; i < CsvSchema.goalColumns.length; i++)
        CsvSchema.goalColumns[i]: values[i],
    };
  }
}
