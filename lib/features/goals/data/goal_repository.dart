import 'package:budgetious/core/csv/csv_schema.dart';
import 'package:budgetious/core/csv/csv_store.dart';
import 'package:budgetious/core/storage/storage_paths.dart';

import '../domain/monthly_goal.dart';

/// Reads and writes monthly goals (`goals.csv`), one row per month.
class GoalRepository {
  GoalRepository({required CsvStore store, required StoragePaths paths})
      : _store = store,
        _paths = paths;

  final CsvStore _store;
  final StoragePaths _paths;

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
  }

  Future<void> delete(DateTime month) async {
    final file = await _paths.goalsFile();
    final rows = await _store.readAll(file);
    final key = MonthlyGoal.monthKey(month);
    final remaining = rows.where((row) => (row['month'] ?? '') != key).toList();
    await _store.writeAll(file, CsvSchema.goalColumns, remaining);
  }

  Map<String, String> _rowFromGoal(MonthlyGoal goal) {
    final values = goal.toCsvRow();
    return {
      for (var i = 0; i < CsvSchema.goalColumns.length; i++)
        CsvSchema.goalColumns[i]: values[i],
    };
  }
}
