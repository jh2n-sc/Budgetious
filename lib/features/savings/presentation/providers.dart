import 'package:budgetious/core/storage/storage_providers.dart';
import 'package:budgetious/features/budgets/presentation/providers.dart';
import 'package:budgetious/features/expenses/presentation/providers.dart';
import 'package:budgetious/features/settings/presentation/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/leftover_repository.dart';
import '../data/savings_repository.dart';
import '../data/savings_transaction_repository.dart';
import '../domain/leftover_calculator.dart';
import '../domain/leftover_pool.dart';
import '../domain/savings_pot.dart';
import '../domain/savings_transaction.dart';

final savingsRepositoryProvider = Provider<SavingsRepository>((ref) {
  return SavingsRepository(
    store: ref.watch(csvStoreProvider),
    paths: ref.watch(storagePathsProvider),
  );
});

final savingsPotsProvider = FutureProvider<List<SavingsPot>>((ref) {
  ref.watch(dataRevisionProvider);
  return ref.watch(savingsRepositoryProvider).fetchPots();
});

final savingsTransactionRepositoryProvider =
    Provider<SavingsTransactionRepository>((ref) {
  return SavingsTransactionRepository(
    store: ref.watch(csvStoreProvider),
    paths: ref.watch(storagePathsProvider),
  );
});

/// Timestamped savings transactions, newest first.
final savingsTransactionsProvider =
    FutureProvider<List<SavingsTransaction>>((ref) {
  ref.watch(dataRevisionProvider);
  return ref.watch(savingsTransactionRepositoryProvider).fetchTransactions();
});

final leftoverRepositoryProvider = Provider<LeftoverRepository>((ref) {
  return LeftoverRepository(
    store: ref.watch(csvStoreProvider),
    paths: ref.watch(storagePathsProvider),
  );
});

/// Accumulated unspent budget across completed months, minus anything already
/// moved out. Completed months are closed into a persistent pool so leftover
/// never doubles and unsaved amounts carry forward.
///
/// The rollover math lives in [LeftoverCalculator]; this provider only loads the
/// inputs and persists a pool the calculator reports as changed.
final availableLeftoverProvider = FutureProvider<double>((ref) async {
  ref.watch(dataRevisionProvider);
  final budgets = await ref.watch(budgetListProvider.future);
  final expenses = await ref.watch(expenseListProvider.future);
  final credits = await ref.watch(budgetCreditsProvider.future);
  final repository = ref.watch(leftoverRepositoryProvider);
  // Budget months follow the configured starting day of the month, so leftover
  // must be closed over calendar months only when that day is 1.
  final startDay =
      ref.watch(settingsControllerProvider.select((s) => s.monthStartDay));
  final pool = await repository.fetch();

  final rollover = LeftoverCalculator.closeCompletedMonths(
    budgets: budgets,
    expenses: expenses,
    credits: credits,
    pool: pool,
    monthStartDay: startDay,
    now: DateTime.now(),
  );

  final closedPool = rollover.pool;
  if (closedPool != null) {
    await repository.save(closedPool);
  }

  return rollover.available;
});

class SavingsController {
  const SavingsController({
    required SavingsRepository repository,
    required SavingsTransactionRepository transactions,
    BudgetCreditController? budgetCredits,
    required void Function() onChanged,
  })  : _repository = repository,
        _transactions = transactions,
        _budgetCredits = budgetCredits,
        _onChanged = onChanged;

  final SavingsRepository _repository;
  final SavingsTransactionRepository _transactions;
  final BudgetCreditController? _budgetCredits;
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

  /// Adds [delta] to the pot and records a timestamped transaction.
  Future<void> addMoney(
    String id,
    double delta, {
    String note = 'Manual add',
  }) async {
    await _repository.addAmount(id, delta);
    final now = DateTime.now();
    await _transactions.append(
      SavingsTransaction(
        id: 'strx-${now.microsecondsSinceEpoch}',
        potId: id,
        amount: delta,
        note: note,
        createdAt: now,
      ),
    );
    _onChanged();
  }

  /// Deducts [amount] from the pot and records a negative transaction.
  Future<void> withdraw(
    String id,
    double amount, {
    String note = 'Withdrawal',
    DateTime? now,
  }) async {
    if (amount <= 0) {
      throw ArgumentError.value(amount, 'amount', 'Must be greater than zero');
    }
    await _deductFromPot(id, amount);
    final timestamp = now ?? DateTime.now();
    await _transactions.append(
      SavingsTransaction(
        id: 'strx-${timestamp.microsecondsSinceEpoch}',
        potId: id,
        amount: -amount,
        note: note,
        createdAt: timestamp,
      ),
    );
    _onChanged();
  }

  /// Transfers [amount] from a savings pot into a budget as a credit.
  Future<void> transferToBudget({
    required String potId,
    required String budgetId,
    required double amount,
    String? budgetName,
    DateTime? now,
  }) async {
    if (amount <= 0) {
      throw ArgumentError.value(amount, 'amount', 'Must be greater than zero');
    }
    final budgetCredits = _budgetCredits;
    if (budgetCredits == null) {
      throw StateError('Budget credit controller is not configured.');
    }

    await _deductFromPot(potId, amount);
    final timestamp = now ?? DateTime.now();
    final note = (budgetName == null || budgetName.isEmpty)
        ? 'Transferred to budget'
        : 'Transferred to $budgetName';
    await _transactions.append(
      SavingsTransaction(
        id: 'strx-${timestamp.microsecondsSinceEpoch}',
        potId: potId,
        amount: -amount,
        note: note,
        createdAt: timestamp,
      ),
    );
    await budgetCredits.addCredit(
      budgetId: budgetId,
      month: timestamp,
      amount: amount,
      now: timestamp,
    );
    _onChanged();
  }

  Future<void> _deductFromPot(String id, double amount) async {
    final pots = await _repository.fetchPots();
    SavingsPot? target;
    for (final pot in pots) {
      if (pot.id == id) {
        target = pot;
        break;
      }
    }
    if (target == null) {
      throw StateError('Savings pot not found.');
    }
    if (amount > target.amount) {
      throw StateError('Not enough money in "${target.name}".');
    }
    await _repository.addAmount(id, -amount);
  }

  Future<void> delete(String id) async {
    await _repository.deletePot(id);
    _onChanged();
  }
}

final savingsControllerProvider = Provider<SavingsController>((ref) {
  return SavingsController(
    repository: ref.watch(savingsRepositoryProvider),
    transactions: ref.watch(savingsTransactionRepositoryProvider),
    budgetCredits: ref.watch(budgetCreditControllerProvider),
    onChanged: () {
      ref.invalidate(savingsPotsProvider);
      ref.invalidate(savingsTransactionsProvider);
      ref.invalidate(availableLeftoverProvider);
    },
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
          await _savings.addMoney(
            allocation.targetId,
            allocation.amount,
            note: 'Moved from leftover',
          );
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
    onChanged: () {
      ref.invalidate(availableLeftoverProvider);
      ref.invalidate(savingsPotsProvider);
      ref.invalidate(savingsTransactionsProvider);
      ref.invalidate(budgetCreditsProvider);
      ref.invalidate(budgetSummariesProvider);
    },
  );
});
