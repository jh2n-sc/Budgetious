import 'package:budgetious/core/csv/csv_store.dart';
import 'package:budgetious/core/storage/storage_paths.dart';

import '../domain/budget.dart';

class BudgetSpendSource {
  BudgetSpendSource({required CsvStore store, required StoragePaths paths})
      : _store = store,
        _paths = paths;

  final CsvStore _store;
  final StoragePaths _paths;

  /// Totals expenses per budget id, counting only expenses that fall inside
  /// the budget's own period. This lets a recurring budget reset its spending
  /// each month even though the row (and id) is rolled forward in place.
  Future<Map<String, double>> fetchSpentByBudget(List<Budget> budgets) async {
    final file = await _paths.expensesFile();
    final rows = await _store.readAll(file);
    final budgetsById = {for (final budget in budgets) budget.id: budget};
    final totals = <String, double>{};

    for (final row in rows) {
      final budgetId = row['budgetId'] ?? '';
      if (budgetId.isEmpty) {
        continue;
      }
      final budget = budgetsById[budgetId];
      if (budget == null) {
        continue;
      }
      final spentAt = DateTime.tryParse(row['spentAt'] ?? '');
      if (spentAt == null || !_withinPeriod(spentAt, budget)) {
        continue;
      }
      final amount = double.tryParse(row['amount'] ?? '') ?? 0.0;
      totals[budgetId] = (totals[budgetId] ?? 0.0) + amount;
    }

    return totals;
  }

  static bool _withinPeriod(DateTime spentAt, Budget budget) {
    final start = DateTime(
      budget.periodStart.year,
      budget.periodStart.month,
      budget.periodStart.day,
    );
    final endExclusive = DateTime(
      budget.periodEnd.year,
      budget.periodEnd.month,
      budget.periodEnd.day,
    ).add(const Duration(days: 1));
    return !spentAt.isBefore(start) && spentAt.isBefore(endExclusive);
  }
}
