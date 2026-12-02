import 'package:budgetious/core/csv/csv_store.dart';
import 'package:budgetious/core/domain/month_bounds.dart';
import 'package:budgetious/core/storage/storage_paths.dart';
import 'package:budgetious/features/home/presentation/providers.dart';
import 'package:budgetious/features/settings/presentation/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/goal_repository.dart';
import '../domain/monthly_goal.dart';

final _csvStoreProvider = Provider<CsvStore>((ref) => CsvStore());
final _storagePathsProvider = Provider<StoragePaths>((ref) => StoragePaths());

final goalRepositoryProvider = Provider<GoalRepository>((ref) {
  return GoalRepository(
    store: ref.watch(_csvStoreProvider),
    paths: ref.watch(_storagePathsProvider),
  );
});

/// The current budget month start (respecting the configured month start day),
/// used by Budgets when displaying and editing the active monthly goal.
final currentBudgetMonthProvider = Provider<DateTime>((ref) {
  final now = ref.watch(homeNowProvider);
  final startDay = ref.watch(
    settingsControllerProvider.select((s) => s.monthStartDay),
  );
  return MonthBounds.monthStart(now, startDay);
});

/// The goal for a given month, or `null` when none is set.
final goalForMonthProvider =
    FutureProvider.family<MonthlyGoal?, DateTime>((ref, month) {
  return ref.watch(goalRepositoryProvider).fetchForMonth(month);
});

class GoalController {
  const GoalController({
    required GoalRepository repository,
    required void Function(DateTime month) onChanged,
  })  : _repository = repository,
        _onChanged = onChanged;

  final GoalRepository _repository;
  final void Function(DateTime month) _onChanged;

  /// Sets (or updates) the goal for [month]. A non-positive [amount] clears it.
  Future<void> setGoal(DateTime month, double amount) async {
    final normalized = MonthlyGoal.normalize(month);
    if (amount <= 0) {
      await _repository.delete(normalized);
      _onChanged(normalized);
      return;
    }

    final now = DateTime.now();
    final existing = await _repository.fetchForMonth(normalized);
    final goal = existing == null
        ? MonthlyGoal(
            id: 'goal-${now.microsecondsSinceEpoch}',
            month: normalized,
            amount: amount,
            createdAt: now,
            updatedAt: now,
          )
        : existing.copyWith(amount: amount, updatedAt: now);
    await _repository.save(goal);
    _onChanged(normalized);
  }

  Future<void> clear(DateTime month) async {
    final normalized = MonthlyGoal.normalize(month);
    await _repository.delete(normalized);
    _onChanged(normalized);
  }
}

final goalControllerProvider = Provider<GoalController>((ref) {
  return GoalController(
    repository: ref.watch(goalRepositoryProvider),
    // Invalidate the whole family: watchers key on the budget month start,
    // whose day equals the configured start day, while stored goals normalize
    // to day 1. Invalidating only the normalized key would leave the widgets
    // showing a stale goal.
    onChanged: (_) => ref.invalidate(goalForMonthProvider),
  );
});
