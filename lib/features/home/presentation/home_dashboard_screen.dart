import 'package:budgetious/core/domain/category.dart';
import 'package:budgetious/core/domain/month_bounds.dart';
import 'package:budgetious/core/domain/category_icons.dart';
import 'package:budgetious/core/platform/app_layout_mode.dart';
import 'package:budgetious/core/widgets/app_empty_state.dart';
import 'package:budgetious/core/widgets/app_loading_indicator.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../budgets/presentation/providers.dart';
import '../../expenses/presentation/providers.dart';
import '../../expenses/presentation/widgets/add_expense_fab.dart';
import '../../goals/presentation/providers.dart';
import '../../goals/presentation/widgets/monthly_goal_card.dart';
import '../../settings/presentation/providers.dart';
import '../../sync/presentation/providers.dart';
import '../domain/home_dashboard.dart';
import 'desktop_home_screen.dart';
import 'providers.dart';
import 'widgets/category_pie_chart.dart';
import 'widgets/category_ranking.dart';
import 'widgets/home_progress_chart.dart';
import 'widgets/home_summary_cards.dart';

class HomeDashboardScreen extends ConsumerStatefulWidget {
  const HomeDashboardScreen({super.key});

  static const _wideBreakpoint = 600.0;

  @override
  ConsumerState<HomeDashboardScreen> createState() =>
      _HomeDashboardScreenState();
}

class _HomeDashboardScreenState extends ConsumerState<HomeDashboardScreen> {
  @override
  void initState() {
    super.initState();
    // Best-effort cloud check on app open; silent when offline or when no
    // cloud provider is connected.
    Future.microtask(
      () => ref.read(syncControllerProvider.notifier).syncOnStartup(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ref = this.ref;
    // Desktop (Linux / Windows) renders the wide bento workspace; everything
    // below is the untouched mobile presentation.
    if (ref.watch(appLayoutModeProvider).isDesktop) {
      return const DesktopHomeScreen();
    }
    final dashboard = ref.watch(homeDashboardProvider);
    final categories =
        ref.watch(categoryListProvider).valueOrNull ?? const <Category>[];
    // The dashboard buckets off-budget spend under a synthetic category id, so
    // the pie chart and the ranking need a matching entry. The progress chart
    // reads `categoryListProvider` directly, so this entry never leaks into its
    // category dropdown.
    final categoryIndex = <String, Category>{
      for (final category in categories) category.id: category,
      HomeDashboard.offBudgetCategoryId: Category(
        id: HomeDashboard.offBudgetCategoryId,
        name: 'Off-budget',
        colorValue: 0xFF8A5A44,
        createdAt: DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
        updatedAt: DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
        icon: 'savings',
      ),
    };

    return Scaffold(
      appBar: AppBar(title: const Text('Home')),
      floatingActionButton: const AddExpenseFab(),
      body: SafeArea(
        child: Column(
          children: [
            const _MonthNavigator(),
            Expanded(
              child: dashboard.when(
                loading: () => const AppLoadingIndicator(fullScreen: true),
                error: (error, __) => AppEmptyState(
                  title: 'Could not load your dashboard',
                  message: error.toString(),
                  icon: Icons.error_outline,
                  action: TextButton(
                    onPressed: () => _refresh(ref),
                    child: const Text('Retry'),
                  ),
                ),
                data: (data) => RefreshIndicator(
                  onRefresh: () async => _refresh(ref),
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 88),
                    children: [
                      _SummaryCards(dashboard: data),
                      const SizedBox(height: 24),
                      const _GoalCard(),
                      const SizedBox(height: 24),
                      const HomeProgressChart(),
                      const SizedBox(height: 24),
                      CategoryPieChart(
                        slices: _buildSlices(
                          data,
                          categoryIndex,
                          Theme.of(context).colorScheme,
                        ),
                      ),
                      const SizedBox(height: 24),
                      CategoryRanking(
                        spending: data.categorySpending,
                        categories: categoryIndex,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _refresh(WidgetRef ref) {
    ref.invalidate(budgetListProvider);
    ref.invalidate(expenseListProvider);
    ref.invalidate(categoryListProvider);
    ref.invalidate(homeDashboardProvider);
    ref.invalidate(goalForMonthProvider);
  }

  List<PieSlice> _buildSlices(
    HomeDashboard dashboard,
    Map<String, Category> categories,
    ColorScheme scheme,
  ) {
    // A spending row whose category no longer exists still needs a slice
    // colour that adapts to the brightness.
    final uncategorizedColor = scheme.onSurfaceVariant.withValues(alpha: 0.55);
    return [
      for (final item in dashboard.categorySpending)
        PieSlice(
          label: categories[item.categoryId]?.name ?? 'Uncategorized',
          value: item.amount,
          color: categories[item.categoryId] == null
              ? uncategorizedColor
              : CategoryIcons.colorFor(categories[item.categoryId]!.colorValue),
        ),
    ];
  }
}

/// Month-stepping header: previous arrow, month label, next arrow.
class _MonthNavigator extends ConsumerWidget {
  const _MonthNavigator();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final month = ref.watch(homeSelectedMonthProvider);
    final controller = ref.read(homeSelectedMonthProvider.notifier);
    final bounds = ref.watch(homeMonthBoundsProvider).valueOrNull;
    final canGoPrevious = bounds?.canGoPrevious(month) ?? false;
    final canGoNext = bounds?.canGoNext(month) ?? false;
    final startDay = ref.watch(
      settingsControllerProvider.select((s) => s.monthStartDay),
    );
    final theme = Theme.of(context);
    // A budget month starting after day 1 spans two calendar months; show
    // the covered range instead of a single month name.
    final label = startDay > 1
        ? '${DateFormat.MMMd().format(month)}'
            ' - ${DateFormat.MMMd().format(MonthBounds.nextMonthStart(month, startDay).subtract(const Duration(days: 1)))}'
        : DateFormat.yMMMM().format(month);

    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 2),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Previous month',
            icon: const Icon(Icons.chevron_left),
            onPressed: canGoPrevious ? controller.previous : null,
          ),
          Expanded(
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Next month',
            icon: const Icon(Icons.chevron_right),
            onPressed: canGoNext ? controller.next : null,
          ),
        ],
      ),
    );
  }
}

/// Read-only goal for the viewed month, shown beneath the budget ceiling.
/// The goal is edited on the Budgets screen.
class _GoalCard extends ConsumerWidget {
  const _GoalCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final month = ref.watch(homeSelectedMonthProvider);
    final amount =
        ref.watch(goalForMonthProvider(month)).valueOrNull?.amount ?? 0;
    return MonthlyGoalCard(amount: amount);
  }
}

class _SummaryCards extends StatelessWidget {
  const _SummaryCards({required this.dashboard});

  final HomeDashboard dashboard;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= HomeDashboardScreen._wideBreakpoint) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: BudgetLimitCard(amount: dashboard.budgetLimit)),
              const SizedBox(width: 12),
              Expanded(child: SpendTrendCard(dashboard: dashboard)),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            BudgetLimitCard(amount: dashboard.budgetLimit),
            const SizedBox(height: 12),
            SpendTrendCard(dashboard: dashboard),
          ],
        );
      },
    );
  }
}
