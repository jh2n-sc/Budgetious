import 'package:budgetious/core/csv/csv_schema.dart';
import 'package:budgetious/core/csv/csv_store.dart';
import 'package:budgetious/core/domain/category.dart';
import 'package:budgetious/core/storage/storage_paths.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/budget_csv_service.dart';
import '../data/budget_repository.dart';
import '../data/budget_spend_source.dart';
import '../domain/budget.dart';
import '../domain/budget_math.dart';

final csvStoreProvider = Provider<CsvStore>((ref) => CsvStore());

final storagePathsProvider = Provider<StoragePaths>((ref) => StoragePaths());

final budgetRepositoryProvider = Provider<BudgetRepository>(
  (ref) => BudgetRepository(
    store: ref.watch(csvStoreProvider),
    paths: ref.watch(storagePathsProvider),
  ),
);

final budgetSpendSourceProvider = Provider<BudgetSpendSource>(
  (ref) => BudgetSpendSource(
    store: ref.watch(csvStoreProvider),
    paths: ref.watch(storagePathsProvider),
  ),
);

final budgetCsvServiceProvider = Provider<BudgetCsvService>(
  (ref) => BudgetCsvService(paths: ref.watch(storagePathsProvider)),
);

final budgetListProvider = FutureProvider<List<Budget>>(
  (ref) => ref.watch(budgetRepositoryProvider).loadCurrentBudgets(),
);

final spentByBudgetProvider = FutureProvider<Map<String, double>>((ref) async {
  final budgets = await ref.watch(budgetListProvider.future);
  return ref.watch(budgetSpendSourceProvider).fetchSpentByBudget(budgets);
});

final totalSpentProvider = FutureProvider.family<double, String>(
  (ref, budgetId) async {
    final spent = await ref.watch(spentByBudgetProvider.future);
    return spent[budgetId] ?? 0.0;
  },
);

final budgetSummariesProvider =
    FutureProvider<List<BudgetSummary>>((ref) async {
  final budgets = await ref.watch(budgetListProvider.future);
  final spent = await ref.watch(spentByBudgetProvider.future);
  return [
    for (final budget in budgets)
      BudgetSummary(budget: budget, totalSpent: spent[budget.id] ?? 0.0),
  ];
});

final categoryListProvider = FutureProvider<List<Category>>((ref) async {
  final store = ref.watch(csvStoreProvider);
  final paths = ref.watch(storagePathsProvider);
  final file = await paths.categoriesFile();
  final rows = await store.readAll(file);
  return [
    for (final row in rows)
      Category.fromCsvRow(
        CsvSchema.categoryColumns.map((column) => row[column] ?? '').toList(),
      ),
  ];
});
