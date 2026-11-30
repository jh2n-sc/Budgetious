import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../budgets/presentation/providers.dart';
import '../../expenses/presentation/providers.dart';
import '../domain/home_dashboard.dart';

/// Overridable "now" so the dashboard can be tested deterministically.
final homeNowProvider = Provider<DateTime>((ref) => DateTime.now());

/// The month currently shown on the dashboard, normalized to its first day.
///
/// Starts at the month of [homeNowProvider] and moves one month at a time via
/// [previous] and [next], so the whole dashboard can be browsed by month.
class HomeMonthController extends Notifier<DateTime> {
  @override
  DateTime build() {
    final now = ref.watch(homeNowProvider);
    return DateTime(now.year, now.month);
  }

  void previous() => state = DateTime(state.year, state.month - 1);

  void next() => state = DateTime(state.year, state.month + 1);
}

final homeSelectedMonthProvider =
    NotifierProvider<HomeMonthController, DateTime>(HomeMonthController.new);

/// The range of months that hold data in the CSV files.
class HomeMonthBounds {
  const HomeMonthBounds({required this.earliest, required this.latest});

  final DateTime earliest;
  final DateTime latest;

  bool canGoPrevious(DateTime month) => month.isAfter(earliest);

  bool canGoNext(DateTime month) => month.isBefore(latest);
}

/// Earliest/latest month that has a budget or expense record.
final homeMonthBoundsProvider = FutureProvider<HomeMonthBounds>((ref) async {
  final budgets = await ref.watch(budgetListProvider.future);
  final expenses = await ref.watch(expenseListProvider.future);

  final months = <DateTime>{};
  for (final budget in budgets) {
    months.add(DateTime(budget.periodStart.year, budget.periodStart.month));
  }
  for (final expense in expenses) {
    months.add(DateTime(expense.spentAt.year, expense.spentAt.month));
  }

  if (months.isEmpty) {
    final now = ref.watch(homeNowProvider);
    final month = DateTime(now.year, now.month);
    return HomeMonthBounds(earliest: month, latest: month);
  }

  final sorted = months.toList()..sort();
  return HomeMonthBounds(earliest: sorted.first, latest: sorted.last);
});

/// `null` means "all categories"; otherwise a category id.
final homeCategoryFilterProvider = StateProvider<String?>((ref) => null);

final homeDashboardProvider = FutureProvider<HomeDashboard>((ref) async {
  final budgets = await ref.watch(budgetListProvider.future);
  final expenses = await ref.watch(expenseListProvider.future);
  final month = ref.watch(homeSelectedMonthProvider);

  return HomeDashboard.from(now: month, budgets: budgets, expenses: expenses);
});

final homeProgressProvider = Provider<AsyncValue<HomeProgressSeries>>((ref) {
  final filter = ref.watch(homeCategoryFilterProvider);
  return ref
      .watch(homeDashboardProvider)
      .whenData((dashboard) => dashboard.progressFor(filter));
});
