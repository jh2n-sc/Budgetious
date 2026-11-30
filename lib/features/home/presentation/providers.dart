import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../budgets/presentation/providers.dart';
import '../../expenses/presentation/providers.dart';
import '../domain/home_dashboard.dart';

/// Overridable "now" so the dashboard can be tested deterministically.
final homeNowProvider = Provider<DateTime>((ref) => DateTime.now());

/// `null` means "all categories"; otherwise a category id.
final homeCategoryFilterProvider = StateProvider<String?>((ref) => null);

final homeDashboardProvider = FutureProvider<HomeDashboard>((ref) async {
  final budgets = await ref.watch(budgetListProvider.future);
  final expenses = await ref.watch(expenseListProvider.future);
  final now = ref.watch(homeNowProvider);

  return HomeDashboard.from(now: now, budgets: budgets, expenses: expenses);
});

final homeProgressProvider = Provider<AsyncValue<HomeProgressSeries>>((ref) {
  final filter = ref.watch(homeCategoryFilterProvider);
  return ref
      .watch(homeDashboardProvider)
      .whenData((dashboard) => dashboard.progressFor(filter));
});
