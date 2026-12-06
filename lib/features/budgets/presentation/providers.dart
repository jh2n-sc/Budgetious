import 'package:budgetious/core/domain/category.dart';
import 'package:budgetious/core/storage/storage_providers.dart';
import 'package:budgetious/features/expenses/presentation/providers.dart';
import 'package:budgetious/features/settings/presentation/providers.dart';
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
  final startDay =
      ref.watch(settingsControllerProvider.select((s) => s.monthStartDay));
  return ref.watch(budgetRepositoryProvider).loadCurrentBudgets(
        monthStartDay: startDay,
      );
});

/// Period-filtered spend per budget, derived in-process from the already loaded
/// budgets and expenses so nothing is re-read from disk.
final spentByBudgetProvider = FutureProvider<Map<String, double>>((ref) async {
  final (budgets, expenses) = await (
    ref.watch(budgetListProvider.future),
    ref.watch(expenseListProvider.future),
  ).wait;
  return computeSpentByBudget(budgets, expenses);
});

/// Whether [date] falls on one of the days covered by [budget]'s period.
///
/// Budget periods start on the configured day of the month (February 25 to
/// March 24, for example) while `BudgetCredit.month` is the first of a calendar
/// month (also after a CSV round trip), so the credit is matched against the
/// period bounds rather than the period's month key.
bool _fallsInsidePeriod(DateTime date, Budget budget) {
  final day = DateTime(date.year, date.month, date.day);
  final start = DateTime(
    budget.periodStart.year,
    budget.periodStart.month,
    budget.periodStart.day,
  );
  final end = DateTime(
    budget.periodEnd.year,
    budget.periodEnd.month,
    budget.periodEnd.day,
  );
  return !day.isBefore(start) && !day.isAfter(end);
}

final budgetSummariesProvider =
    FutureProvider<List<BudgetSummary>>((ref) async {
  final (budgets, spent, credits) = await (
    ref.watch(budgetListProvider.future),
    ref.watch(spentByBudgetProvider.future),
    ref.watch(budgetCreditsProvider.future),
  ).wait;

  final budgetsById = {for (final budget in budgets) budget.id: budget};
  final creditsByBudget = <String, double>{};
  for (final credit in credits) {
    final budget = budgetsById[credit.budgetId];
    if (budget == null) {
      continue;
    }
    if (!_fallsInsidePeriod(credit.month, budget)) {
      continue;
    }
    creditsByBudget[credit.budgetId] =
        (creditsByBudget[credit.budgetId] ?? 0.0) + credit.amount;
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
    onChanged: () => notifyLocalDataChanged(ref),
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
    onChanged: () => notifyLocalDataChanged(ref),
  );
});
