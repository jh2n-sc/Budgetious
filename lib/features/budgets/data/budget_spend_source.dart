import 'package:budgetious/core/csv/csv_store.dart';
import 'package:budgetious/core/storage/storage_paths.dart';

class BudgetSpendSource {
  BudgetSpendSource({required CsvStore store, required StoragePaths paths})
    : _store = store,
      _paths = paths;

  final CsvStore _store;
  final StoragePaths _paths;

  Future<Map<String, double>> fetchSpentByBudget() async {
    final file = await _paths.expensesFile();
    final rows = await _store.readAll(file);
    final totals = <String, double>{};

    for (final row in rows) {
      final budgetId = row['budgetId'] ?? '';
      if (budgetId.isEmpty) {
        continue;
      }
      final amount = double.tryParse(row['amount'] ?? '') ?? 0.0;
      totals[budgetId] = (totals[budgetId] ?? 0.0) + amount;
    }

    return totals;
  }
}
