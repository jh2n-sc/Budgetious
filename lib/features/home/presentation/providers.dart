import 'package:budgetious/core/domain/month_bounds.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../budgets/presentation/providers.dart';
import '../../settings/presentation/providers.dart';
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
    // Watch the start day so the dashboard follows the setting, but keep the
    // month the user navigated to.
    final startDay =
        ref.watch(settingsControllerProvider.select((s) => s.monthStartDay));
    return MonthBounds.monthStart(now, startDay);
  }

  /// The current start day, read (not watched) so navigation from a button
  /// callback never registers a new dependency.
  int get _startDay => ref.read(settingsControllerProvider).monthStartDay;

  void previous() => state = MonthBounds.previousMonthStart(state, _startDay);

  void next() => state = MonthBounds.nextMonthStart(state, _startDay);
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
  final startDay =
      ref.watch(settingsControllerProvider.select((s) => s.monthStartDay));

  final months = <DateTime>{};
  for (final budget in budgets) {
    months.add(MonthBounds.monthStart(budget.periodStart, startDay));
  }
  for (final expense in expenses) {
    months.add(MonthBounds.monthStart(expense.spentAt, startDay));
  }

  if (months.isEmpty) {
    final now = ref.watch(homeNowProvider);
    final month = MonthBounds.monthStart(now, startDay);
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
  final startDay =
      ref.watch(settingsControllerProvider.select((s) => s.monthStartDay));
  // Real "today" drives the elapsed-day projection, independently of the month
  // the user navigated to.
  final today = ref.watch(homeNowProvider);

  return HomeDashboard.from(
    now: month,
    today: today,
    budgets: budgets,
    expenses: expenses,
    monthStartDay: startDay,
  );
});

final homeProgressProvider = Provider<AsyncValue<HomeProgressSeries>>((ref) {
  final filter = ref.watch(homeCategoryFilterProvider);
  return ref
      .watch(homeDashboardProvider)
      .whenData((dashboard) => dashboard.progressFor(filter));
});
