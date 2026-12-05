import 'package:budgetious/core/csv/csv_schema.dart';
import 'package:budgetious/core/domain/category.dart';
import 'package:budgetious/core/storage/storage_providers.dart';
import 'package:budgetious/features/expenses/presentation/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/budget_credit_repository.dart';
import '../data/budget_csv_service.dart';
import '../data/budget_repository.dart';
import '../data/budget_spend_source.dart';
import '../domain/budget.dart';
import '../domain/budget_credit.dart';
import '../domain/budget_math.dart';

export 'package:budgetious/core/storage/storage_providers.dart'
    show csvStoreProvider, storagePathsProvider;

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

final budgetCreditRepositoryProvider = Provider<BudgetCreditRepository>((ref) {
  return BudgetCreditRepository(
    store: ref.watch(csvStoreProvider),
    paths: ref.watch(storagePathsProvider),
  );
});

final budgetCreditsProvider = FutureProvider<List<BudgetCredit>>((ref) {
  ref.watch(dataRevisionProvider);
  return ref.watch(budgetCreditRepositoryProvider).fetchCredits();
});

final budgetListProvider = FutureProvider<List<Budget>>((ref) {
  ref.watch(dataRevisionProvider);
  return ref.watch(budgetRepositoryProvider).loadCurrentBudgets();
});

final spentByBudgetProvider = FutureProvider<Map<String, double>>((ref) async {
  final budgets = await ref.watch(budgetListProvider.future);
  // Recompute whenever expenses change so budget remaining/spent stay live.
  ref.watch(expenseListProvider);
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
  final credits = await ref.watch(budgetCreditsProvider.future);

  final budgetsById = {for (final budget in budgets) budget.id: budget};
  final creditsByBudget = <String, double>{};
  for (final credit in credits) {
    final budget = budgetsById[credit.budgetId];
    if (budget == null) {
      continue;
    }
    final budgetMonth = BudgetCredit.normalizeMonth(budget.periodStart);
    if (credit.month == budgetMonth) {
      creditsByBudget[credit.budgetId] =
          (creditsByBudget[credit.budgetId] ?? 0.0) + credit.amount;
    }
  }

  return [
    for (final budget in budgets)
      BudgetSummary(
        budget: budget,
        totalSpent: spent[budget.id] ?? 0.0,
        credit: creditsByBudget[budget.id] ?? 0.0,
      ),
  ];
});

final categoryListProvider = FutureProvider<List<Category>>((ref) async {
  ref.watch(dataRevisionProvider);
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

class BudgetCreditController {
  const BudgetCreditController({
    required BudgetCreditRepository repository,
    required void Function() onChanged,
  })  : _repository = repository,
        _onChanged = onChanged;

  final BudgetCreditRepository _repository;
  final void Function() _onChanged;

  Future<BudgetCredit> addCredit({
    required String budgetId,
    required DateTime month,
    required double amount,
    DateTime? now,
  }) async {
    final timestamp = now ?? DateTime.now();
    final credit = BudgetCredit(
      id: 'budget-credit-${timestamp.microsecondsSinceEpoch}',
      budgetId: budgetId,
      month: BudgetCredit.normalizeMonth(month),
      amount: amount,
      createdAt: timestamp,
    );
    await _repository.saveCredit(credit);
    _onChanged();
    return credit;
  }
}

final budgetCreditControllerProvider = Provider<BudgetCreditController>((ref) {
  return BudgetCreditController(
    repository: ref.watch(budgetCreditRepositoryProvider),
    onChanged: () {
      ref.invalidate(budgetCreditsProvider);
      ref.invalidate(budgetSummariesProvider);
    },
  );
});
