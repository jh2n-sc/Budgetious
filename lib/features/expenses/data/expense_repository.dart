import 'package:budgetious/core/csv/csv_schema.dart';
import 'package:budgetious/core/csv/csv_store.dart';
import 'package:budgetious/core/csv/deletion_tracker.dart';
import 'package:budgetious/core/storage/storage_paths.dart';

import '../domain/expense.dart';

/// File name used for this table's tombstones in `deleted_records.csv`.
const String _expensesTable = 'expenses.csv';

class ExpenseRepository {
  ExpenseRepository({
    required CsvStore csvStore,
    required StoragePaths storagePaths,
  })  : _csvStore = csvStore,
        _storagePaths = storagePaths;

  final CsvStore _csvStore;
  final StoragePaths _storagePaths;

  DeletionTracker get _tracker =>
      DeletionTracker(store: _csvStore, paths: _storagePaths);

  Future<List<Expense>> fetchExpenses() async {
    final file = await _storagePaths.expensesFile();
    final rows = await _csvStore.readAll(file);
    return rows.map(_expenseFromRow).toList(growable: false);
  }

  Future<void> saveExpense(Expense expense) async {
    final expenses = await fetchExpenses();
    final updated = <Expense>[];
    var replaced = false;

    for (final existing in expenses) {
      if (existing.id == expense.id) {
        updated.add(expense);
        replaced = true;
      } else {
        updated.add(existing);
      }
    }

    if (!replaced) {
      updated.add(expense);
    }

    await _writeAll(updated);
    // Re-saving an expense must clear any tombstone from an earlier delete.
    await _tracker.clearDeletion(
        tableName: _expensesTable, recordId: expense.id);
  }

  Future<void> deleteExpense(String id) async {
    final expenses = await fetchExpenses();
    final remaining =
        expenses.where((expense) => expense.id != id).toList(growable: false);
    await _writeAll(remaining);
    // Tombstone the delete so a sync cannot re-insert the remote copy.
    await _tracker.recordDeletion(tableName: _expensesTable, recordId: id);
  }

  Future<void> _writeAll(List<Expense> expenses) async {
    final file = await _storagePaths.expensesFile();
    final rows = expenses.map(_expenseToRow).toList(growable: false);
    await _csvStore.writeAll(
      file,
      CsvSchema.expenseColumns,
      rows,
    );
  }

  Expense _expenseFromRow(Map<String, String> row) {
    final hasTitleColumn = row.containsKey('title');
    final migratedRow = hasTitleColumn
        ? row
        : <String, String>{
            ...row,
            'title': row['note'] ?? '',
            'note': '',
          };
    final values = CsvSchema.expenseColumns
        .map((column) => migratedRow[column] ?? '')
        .toList(growable: false);
    return Expense.fromCsvRow(values);
  }

  Map<String, String> _expenseToRow(Expense expense) {
    final values = expense.toCsvRow();
    return {
      for (var i = 0; i < CsvSchema.expenseColumns.length; i++)
        CsvSchema.expenseColumns[i]: values[i],
    };
  }
}
