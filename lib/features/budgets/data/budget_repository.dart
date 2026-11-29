import 'package:budgetious/core/csv/csv_schema.dart';
import 'package:budgetious/core/csv/csv_store.dart';
import 'package:budgetious/core/storage/storage_paths.dart';

import '../domain/budget.dart';

class BudgetRepository {
  BudgetRepository({required CsvStore store, required StoragePaths paths})
    : _store = store,
      _paths = paths;

  final CsvStore _store;
  final StoragePaths _paths;

  Future<List<Budget>> fetchBudgets() async {
    final file = await _paths.budgetsFile();
    final rows = await _store.readAll(file);
    return rows.map(_budgetFromRow).toList();
  }

  Future<void> saveBudget(Budget budget) async {
    final file = await _paths.budgetsFile();
    final rows = await _store.readAll(file);
    final byId = <String, Map<String, String>>{
      for (final row in rows) row['id'] ?? '': row,
    };
    byId[budget.id] = _rowFromBudget(budget);
    await _store.writeAll(file, CsvSchema.budgetColumns, byId.values.toList());
  }

  Future<void> deleteBudget(String id) async {
    final file = await _paths.budgetsFile();
    final rows = await _store.readAll(file);
    final remaining = rows.where((row) => row['id'] != id).toList();
    await _store.writeAll(file, CsvSchema.budgetColumns, remaining);
  }

  Budget _budgetFromRow(Map<String, String> row) {
    final values = CsvSchema.budgetColumns
        .map((column) => row[column] ?? '')
        .toList();
    return Budget.fromCsvRow(values);
  }

  Map<String, String> _rowFromBudget(Budget budget) {
    final values = budget.toCsvRow();
    return {
      for (var i = 0; i < CsvSchema.budgetColumns.length; i++)
        CsvSchema.budgetColumns[i]: values[i],
    };
  }
}
