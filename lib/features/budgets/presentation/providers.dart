import 'package:budgetious/core/domain/category.dart';
import 'package:budgetious/core/storage/storage_providers.dart';
import 'package:budgetious/features/expenses/presentation/providers.dart';
import 'package:budgetious/features/home/presentation/providers.dart';
import 'package:budgetious/features/savings/presentation/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/budget_credit_repository.dart';
import '../data/budget_repository.dart';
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

/// Period-filtered spend per budget, derived in-process from the already loaded
/// budgets and expenses so nothing is re-read from disk.
final spentByBudgetProvider = FutureProvider<Map<String, double>>((ref) async {
  final budgets = await ref.watch(budgetListProvider.future);
  final expenses = await ref.watch(expenseListProvider.future);
  return computeSpentByBudget(budgets, expenses);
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

/// Categories as a plain list for the budget screens.
///
/// Delegates to [expenseCategoriesProvider] so every feature reads categories
/// through `CategoryRepository` instead of hand-parsing `categories.csv`.
final categoryListProvider = FutureProvider<List<Category>>((ref) {
  return ref.watch(expenseCategoriesProvider.future);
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

/// Writes budgets and keeps every budget-dependent provider in sync.
///
/// The mobile and desktop screens share this controller instead of each
/// re-implementing the save/add/delete/invalidate sequence.
class BudgetController {
  const BudgetController({
    required BudgetRepository repository,
    required void Function() onChanged,
  })  : _repository = repository,
        _onChanged = onChanged;

  final BudgetRepository _repository;
  final void Function() _onChanged;

  /// The most recently updated budget, used as the template when adding a new
  /// one so the period and type carry over.
  static Budget? latestBudget(List<Budget> budgets) {
    if (budgets.isEmpty) {
      return null;
    }
    var latest = budgets.first;
    for (final budget in budgets.skip(1)) {
      if (budget.updatedAt.isAfter(latest.updatedAt)) {
        latest = budget;
      }
    }
    return latest;
  }

  /// Creates or updates a budget, taking the id, creation timestamp and
  /// updated timestamp from [existing] when the budget is being edited.
  Future<Budget> saveBudget({
    Budget? existing,
    required String name,
    required String categoryId,
    required double amount,
    required DateTime periodStart,
    required DateTime periodEnd,
    BudgetType type = BudgetType.monthly,
    DateTime? now,
  }) async {
    final timestamp = now ?? DateTime.now();
    final budget = Budget(
      id: existing?.id ?? 'budget-${timestamp.microsecondsSinceEpoch}',
      name: name,
      categoryId: categoryId,
      amount: amount,
      periodStart: periodStart,
      periodEnd: periodEnd,
      createdAt: existing?.createdAt ?? timestamp,
      updatedAt: timestamp,
      type: type,
    );
    await _repository.saveBudget(budget);
    _onChanged();
    return budget;
  }

  /// Tops up [budget]'s amount; a non-positive [amount] is a no-op.
  Future<void> addMoney(Budget budget, double amount) async {
    if (amount <= 0) {
      return;
    }
    await _repository.addMoney(budget.id, amount);
    _onChanged();
  }

  Future<void> deleteBudget(Budget budget) async {
    await _repository.deleteBudget(budget.id);
    _onChanged();
  }

  /// Reloads budget data after a pull-to-refresh.
  void refresh() => _onChanged();
}

final budgetControllerProvider = Provider<BudgetController>((ref) {
  return BudgetController(
    repository: ref.watch(budgetRepositoryProvider),
    onChanged: () {
      ref
        ..invalidate(budgetListProvider)
        ..invalidate(spentByBudgetProvider)
        ..invalidate(budgetSummariesProvider)
        ..invalidate(categoryListProvider)
        ..invalidate(expenseBudgetLabelsProvider)
        ..invalidate(availableLeftoverProvider)
        ..invalidate(homeDashboardProvider)
        ..invalidate(homeMonthBoundsProvider);
    },
  );
});
