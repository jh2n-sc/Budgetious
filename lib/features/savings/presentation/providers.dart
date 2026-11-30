import 'package:budgetious/core/csv/csv_store.dart';
import 'package:budgetious/core/storage/storage_paths.dart';
import 'package:budgetious/features/budgets/domain/budget.dart';
import 'package:budgetious/features/budgets/presentation/providers.dart';
import 'package:budgetious/features/expenses/presentation/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/leftover_repository.dart';
import '../data/savings_repository.dart';
import '../domain/leftover_pool.dart';
import '../domain/savings_pot.dart';

final _csvStoreProvider = Provider<CsvStore>((ref) => CsvStore());
final _storagePathsProvider = Provider<StoragePaths>((ref) => StoragePaths());

final savingsRepositoryProvider = Provider<SavingsRepository>((ref) {
  return SavingsRepository(
    store: ref.watch(_csvStoreProvider),
    paths: ref.watch(_storagePathsProvider),
  );
});

final savingsPotsProvider = FutureProvider<List<SavingsPot>>((ref) {
  return ref.watch(savingsRepositoryProvider).fetchPots();
});

final leftoverRepositoryProvider = Provider<LeftoverRepository>((ref) {
  return LeftoverRepository(
    store: ref.watch(_csvStoreProvider),
    paths: ref.watch(_storagePathsProvider),
  );
});

/// Accumulated unspent budget across completed months, minus anything already
/// moved out. Completed months are closed into a persistent pool so leftover
/// never doubles and unsaved amounts carry forward.
final availableLeftoverProvider = FutureProvider<double>((ref) async {
  final budgets = await ref.watch(budgetListProvider.future);
  final expenses = await ref.watch(expenseListProvider.future);
  final repository = ref.watch(leftoverRepositoryProvider);

  final monthlyBudgets = budgets
      .where((budget) => budget.type == BudgetType.monthly)
      .toList(growable: false);
  if (monthlyBudgets.isEmpty) {
    return 0;
  }

  final ceiling = monthlyBudgets.fold<double>(
    0,
    (total, budget) => total + budget.amount,
  );

  var startMonth = DateTime(
    monthlyBudgets.first.createdAt.year,
    monthlyBudgets.first.createdAt.month,
  );
  for (final budget in monthlyBudgets.skip(1)) {
    final month = DateTime(budget.createdAt.year, budget.createdAt.month);
    if (month.isBefore(startMonth)) {
      startMonth = month;
    }
  }

  final now = DateTime.now();
  final currentMonth = DateTime(now.year, now.month);
  final previousMonth = DateTime(currentMonth.year, currentMonth.month - 1);

  var pool = await repository.fetch();
  final seedMonth = DateTime(startMonth.year, startMonth.month - 1);
  var month = pool?.lastClosedMonth ?? seedMonth;
  var available = pool?.available ?? 0.0;

  while (month.isBefore(previousMonth)) {
    month = DateTime(month.year, month.month + 1);
    var spent = 0.0;
    for (final expense in expenses) {
      if (expense.spentAt.year == month.year &&
          expense.spentAt.month == month.month) {
        spent += expense.amount;
      }
    }
    final raw = ceiling - spent;
    available += raw < 0 ? 0 : raw;
  }

  if (pool == null ||
      pool.available != available ||
      pool.lastClosedMonth != previousMonth) {
    pool = LeftoverPool(
      id: pool?.id ?? 'leftover-${now.microsecondsSinceEpoch}',
      lastClosedMonth: previousMonth,
      available: available,
      createdAt: pool?.createdAt ?? now,
      updatedAt: now,
    );
    await repository.save(pool);
  }

  return available;
});

class SavingsController {
  const SavingsController({
    required SavingsRepository repository,
    required void Function() onChanged,
  })  : _repository = repository,
        _onChanged = onChanged;

  final SavingsRepository _repository;
  final void Function() _onChanged;

  Future<SavingsPot> create({
    required String name,
    double amount = 0,
    String icon = SavingsPot.defaultIcon,
    int colorValue = SavingsPot.defaultColorValue,
    DateTime? now,
  }) async {
    final timestamp = now ?? DateTime.now();
    final pot = SavingsPot(
      id: 'savings-${timestamp.microsecondsSinceEpoch}',
      name: name,
      amount: amount,
      createdAt: timestamp,
      updatedAt: timestamp,
      icon: icon,
      colorValue: colorValue,
    );
    await _repository.savePot(pot);
    _onChanged();
    return pot;
  }

  Future<void> rename(SavingsPot pot, String name) async {
    await _repository.savePot(
      pot.copyWith(name: name, updatedAt: DateTime.now()),
    );
    _onChanged();
  }

  Future<void> addMoney(String id, double delta) async {
    await _repository.addAmount(id, delta);
    _onChanged();
  }

  Future<void> delete(String id) async {
    await _repository.deletePot(id);
    _onChanged();
  }
}

final savingsControllerProvider = Provider<SavingsController>((ref) {
  return SavingsController(
    repository: ref.watch(savingsRepositoryProvider),
    onChanged: () => ref.invalidate(savingsPotsProvider),
  );
});

class LeftoverController {
  const LeftoverController({
    required LeftoverRepository repository,
    required SavingsController savings,
    required BudgetCreditController budgetCredits,
    required void Function() onChanged,
  })  : _repository = repository,
        _savings = savings,
        _budgetCredits = budgetCredits,
        _onChanged = onChanged;

  final LeftoverRepository _repository;
  final SavingsController _savings;
  final BudgetCreditController _budgetCredits;
  final void Function() _onChanged;

  Future<void> moveLeftover(List<LeftoverAllocation> allocations) async {
    if (allocations.isEmpty) {
      return;
    }

    final pool = await _repository.fetch();
    if (pool == null) {
      return;
    }

    final total = allocations.fold<double>(
      0,
      (sum, allocation) => sum + allocation.amount,
    );
    if (total > pool.available) {
      throw StateError('Not enough leftover available.');
    }

    final now = DateTime.now();
    for (final allocation in allocations) {
      if (allocation.amount <= 0) {
        continue;
      }
      switch (allocation.targetType) {
        case LeftoverTargetType.pot:
          await _savings.addMoney(allocation.targetId, allocation.amount);
        case LeftoverTargetType.budget:
          await _budgetCredits.addCredit(
            budgetId: allocation.targetId,
            month: now,
            amount: allocation.amount,
          );
      }
    }

    await _repository.save(
      pool.copyWith(available: pool.available - total, updatedAt: now),
    );
    _onChanged();
  }
}

final leftoverControllerProvider = Provider<LeftoverController>((ref) {
  return LeftoverController(
    repository: ref.watch(leftoverRepositoryProvider),
    savings: ref.watch(savingsControllerProvider),
    budgetCredits: ref.watch(budgetCreditControllerProvider),
    onChanged: () => ref.invalidate(availableLeftoverProvider),
  );
});
