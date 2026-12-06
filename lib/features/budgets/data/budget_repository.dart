import 'package:budgetious/core/csv/csv_schema.dart';
import 'package:budgetious/core/csv/csv_store.dart';
import 'package:budgetious/core/csv/deletion_tracker.dart';
import 'package:budgetious/core/domain/month_bounds.dart';
import 'package:budgetious/core/storage/storage_paths.dart';

import '../domain/budget.dart';

/// File name used for this table's tombstones in `deleted_records.csv`.
const String _budgetsTable = 'budgets.csv';

class BudgetRepository {
  BudgetRepository({required CsvStore store, required StoragePaths paths})
      : _store = store,
        _paths = paths;

  final CsvStore _store;
  final StoragePaths _paths;

  DeletionTracker get _tracker => DeletionTracker(store: _store, paths: _paths);

  Future<List<Budget>> fetchBudgets() async {
    final file = await _paths.budgetsFile();
    final rows = await _store.readAll(file);
    return rows.map(_budgetFromRow).toList();
  }

  /// Loads the budgets and rolls any that belong to an earlier month forward
  /// into the current month, keeping the last used name, category and amount.
  ///
  /// This is what makes budgets recurring: the user configures a budget once
  /// and it keeps applying until they edit or delete it. Rolling reuses the
  /// row's id so historical expenses stay linked to the budget label.
  ///
  /// The current month is derived from [monthStartDay], so a budget month that
  /// starts on the 25th runs from the 25th to the 24th. [Budget.periodEnd] is
  /// the inclusive last day, one calendar day before the next month start.
  Future<List<Budget>> loadCurrentBudgets({
    DateTime? now,
    int monthStartDay = 1,
  }) async {
    final current = now ?? DateTime.now();
    final budgets = await fetchBudgets();
    if (budgets.isEmpty) {
      return budgets;
    }

    final periodStart = MonthBounds.monthStart(current, monthStartDay);
    final nextStart = MonthBounds.monthEnd(periodStart, monthStartDay);
    final periodEnd = DateTime(
      nextStart.year,
      nextStart.month,
      nextStart.day - 1,
    );
    var changed = false;

    final rolled = <Budget>[];
    for (final budget in budgets) {
      if (budget.periodEnd.isBefore(periodStart)) {
        changed = true;
        rolled.add(
          budget.copyWith(
            periodStart: periodStart,
            periodEnd: periodEnd,
            updatedAt: current,
          ),
        );
      } else {
        rolled.add(budget);
      }
    }

    if (changed) {
      await _writeBudgets(rolled);
    }

    return rolled;
  }

  Future<void> saveBudget(Budget budget) async {
    final file = await _paths.budgetsFile();
    final rows = await _store.readAll(file);
    final byId = <String, Map<String, String>>{
      for (final row in rows) row['id'] ?? '': row,
    };
    byId[budget.id] = _rowFromBudget(budget);
    await _store.writeAll(file, CsvSchema.budgetColumns, byId.values.toList());
    // Saving brings the budget back, so any older tombstone must go.
    await _tracker.clearDeletion(
      tableName: _budgetsTable,
      recordId: budget.id,
    );
  }

  /// Upserts every budget, used by CSV import. Rows sharing an id with an
  /// existing budget overwrite it; new ids are appended.
  Future<List<Budget>> importBudgets(List<Budget> budgets) async {
    final file = await _paths.budgetsFile();
    final rows = await _store.readAll(file);
    final byId = <String, Map<String, String>>{
      for (final row in rows)
        if ((row['id'] ?? '').isNotEmpty) row['id']!: row,
    };
    for (final budget in budgets) {
      byId[budget.id] = _rowFromBudget(budget);
    }
    await _store.writeAll(file, CsvSchema.budgetColumns, byId.values.toList());
    await _tracker.clearDeletions(
      tableName: _budgetsTable,
      recordIds: budgets.map((budget) => budget.id),
    );
    return byId.values.map(_budgetFromRow).toList();
  }

  Future<void> _writeBudgets(List<Budget> budgets) async {
    final file = await _paths.budgetsFile();
    await _store.writeAll(
      file,
      CsvSchema.budgetColumns,
      budgets.map(_rowFromBudget).toList(),
    );
  }

  /// Adds [delta] to an existing budget's amount (a top-up, the inverse of an
  /// expense deducting from it). Ignored when no budget has [id].
  Future<void> addMoney(String id, double delta) async {
    final budgets = await fetchBudgets();
    Budget? target;
    for (final budget in budgets) {
      if (budget.id == id) {
        target = budget;
        break;
      }
    }
    if (target == null) {
      return;
    }
    await saveBudget(
      target.copyWith(amount: target.amount + delta, updatedAt: DateTime.now()),
    );
  }

  Future<void> deleteBudget(String id) async {
    final file = await _paths.budgetsFile();
    final rows = await _store.readAll(file);
    final remaining = rows.where((row) => row['id'] != id).toList();
    await _store.writeAll(file, CsvSchema.budgetColumns, remaining);
    // The row is gone locally, so the sync merge needs a tombstone to stop the
    // remote copy from resurrecting it.
    await _tracker.recordDeletion(
      tableName: _budgetsTable,
      recordId: id,
    );
  }

  Budget _budgetFromRow(Map<String, String> row) {
    final values =
        CsvSchema.budgetColumns.map((column) => row[column] ?? '').toList();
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
