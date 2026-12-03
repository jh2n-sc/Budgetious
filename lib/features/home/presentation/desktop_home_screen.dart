import 'package:budgetious/app/theme.dart';
import 'package:budgetious/core/domain/category.dart';
import 'package:budgetious/core/domain/category_icons.dart';
import 'package:budgetious/core/domain/month_bounds.dart';
import 'package:budgetious/core/widgets/app_loading_indicator.dart';
import 'package:budgetious/core/widgets/app_text_field.dart';
import 'package:budgetious/core/widgets/desktop/adaptive_modal.dart';
import 'package:budgetious/core/widgets/desktop/desktop_empty_state.dart';
import 'package:budgetious/core/widgets/desktop/desktop_page_header.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../budgets/presentation/providers.dart';
import '../../expenses/presentation/providers.dart';
import '../../expenses/presentation/widgets/add_expense_fab.dart';
import '../../goals/presentation/providers.dart';
import '../../goals/presentation/widgets/monthly_goal_card.dart';
import '../../settings/presentation/providers.dart';
import '../domain/home_dashboard.dart';
import 'providers.dart';
import 'widgets/category_pie_chart.dart';
import 'widgets/category_ranking.dart';
import 'widgets/home_progress_chart.dart';
import 'widgets/home_summary_cards.dart';

/// Desktop (Linux / Windows) Home view: the Yubico-style workspace header with
/// an inline month stepper, followed by a bento grid of KPI cards and the
/// progress / category analytics split.
///
/// Every number comes from the same providers the mobile dashboard uses; this
/// screen only re-arranges them for a wide, mouse-driven canvas.
class DesktopHomeScreen extends ConsumerWidget {
  const DesktopHomeScreen({super.key});

  /// Below this workspace width the KPI bento row stacks vertically.
  static const _kpiRowBreakpoint = 780.0;

  /// Below this workspace width the analytics split stacks vertically.
  static const _analyticsSplitBreakpoint = 860.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dashboard = ref.watch(homeDashboardProvider);
    final month = ref.watch(homeSelectedMonthProvider);
    final goalAmount =
        ref.watch(goalForMonthProvider(month)).valueOrNull?.amount ?? 0;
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
      backgroundColor: DesktopSurfaceTokens.of(context).canvasBackground,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DesktopPageHeader(
              title: 'Home',
              center: const _DesktopMonthStepper(),
              onRefresh: () => _refresh(ref),
              onAddExpense: () => showAddExpenseSheet(context, ref),
            ),
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1280),
                  child: dashboard.when(
                    loading: () => const AppLoadingIndicator(fullScreen: true),
                    error: (error, __) => DesktopEmptyState(
                      icon: Icons.error_outline,
                      title: 'Could not load your dashboard',
                      message: error.toString(),
                      action: FilledButton(
                        onPressed: () => _refresh(ref),
                        child: const Text('Retry'),
                      ),
                    ),
                    data: (data) => SingleChildScrollView(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _KpiRow(
                            dashboard: data,
                            goalAmount: goalAmount,
                            onEditGoal: () =>
                                _editGoal(context, ref, month, goalAmount),
                          ),
                          const SizedBox(height: 20),
                          _AnalyticsSplit(
                            dashboard: data,
                            categories: categoryIndex,
                          ),
                        ],
                      ),
                    ),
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

  /// Opens the monthly-goal editor in a centered modal dialog. A non-positive
  /// amount clears the goal for [month].
  Future<void> _editGoal(
    BuildContext context,
    WidgetRef ref,
    DateTime month,
    double currentAmount,
  ) async {
    final amount = await showAdaptiveFormModal<double>(
      context: context,
      builder: (dialogContext) => _GoalAmountDialog(
        initialAmount: currentAmount,
        onCancel: () => Navigator.of(dialogContext).pop(),
        onSubmit: (value) => Navigator.of(dialogContext).pop(value),
      ),
    );
    if (amount == null || !context.mounted) {
      return;
    }
    await ref.read(goalControllerProvider).setGoal(month, amount);
  }
}

/// Inline `< Month label >` stepper plus a `Today` jump button, shown inside
/// [DesktopPageHeader] on the dashboard.
class _DesktopMonthStepper extends ConsumerWidget {
  const _DesktopMonthStepper();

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
    final now = ref.watch(homeNowProvider);
    final currentMonth = MonthBounds.monthStart(now, startDay);
    final isCurrentMonth = month.isAtSameMomentAs(currentMonth);
    final theme = Theme.of(context);
    // A budget month starting after day 1 spans two calendar months; show the
    // covered range instead of a single month name.
    final label = startDay > 1
        ? '${DateFormat.MMMd().format(month)}'
            ' - ${DateFormat.MMMd().format(MonthBounds.nextMonthStart(month, startDay).subtract(const Duration(days: 1)))}'
        : DateFormat.yMMMM().format(month);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: 'Previous month',
          icon: const Icon(Icons.chevron_left),
          onPressed: canGoPrevious ? controller.previous : null,
        ),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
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
        if (!isCurrentMonth)
          Padding(
            padding: const EdgeInsets.only(left: 4),
            child: TextButton(
              key: const ValueKey('desktop-home-today-button'),
              onPressed: () => ref.invalidate(homeSelectedMonthProvider),
              child: const Text('Today'),
            ),
          ),
      ],
    );
  }
}

/// The top bento row: budget ceiling, current spend and the editable goal.
class _KpiRow extends StatelessWidget {
  const _KpiRow({
    required this.dashboard,
    required this.goalAmount,
    required this.onEditGoal,
  });

  final HomeDashboard dashboard;
  final double goalAmount;
  final VoidCallback onEditGoal;

  @override
  Widget build(BuildContext context) {
    final budgetLimit = BudgetLimitCard(amount: dashboard.budgetLimit);
    final spendTrend = SpendTrendCard(dashboard: dashboard);
    final goal = MonthlyGoalCard(amount: goalAmount, onEdit: onEditGoal);

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= DesktopHomeScreen._kpiRowBreakpoint) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: budgetLimit),
              const SizedBox(width: 16),
              Expanded(child: spendTrend),
              const SizedBox(width: 16),
              Expanded(child: goal),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            budgetLimit,
            const SizedBox(height: 16),
            spendTrend,
            const SizedBox(height: 16),
            goal,
          ],
        );
      },
    );
  }
}

/// The main analytics split: a wide trend chart beside the category breakdown.
class _AnalyticsSplit extends StatelessWidget {
  const _AnalyticsSplit({required this.dashboard, required this.categories});

  final HomeDashboard dashboard;
  final Map<String, Category> categories;

  @override
  Widget build(BuildContext context) {
    final breakdown = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CategoryPieChart(slices: _buildSlices(dashboard, categories)),
        const SizedBox(height: 16),
        CategoryRanking(
          spending: dashboard.categorySpending,
          categories: categories,
        ),
      ],
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >=
            DesktopHomeScreen._analyticsSplitBreakpoint) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Expanded(flex: 3, child: HomeProgressChart()),
              const SizedBox(width: 16),
              Expanded(flex: 2, child: breakdown),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const HomeProgressChart(),
            const SizedBox(height: 16),
            breakdown,
          ],
        );
      },
    );
  }

  List<PieSlice> _buildSlices(
    HomeDashboard dashboard,
    Map<String, Category> categories,
  ) {
    return [
      for (final item in dashboard.categorySpending)
        PieSlice(
          label: categories[item.categoryId]?.name ?? 'Uncategorized',
          value: item.amount,
          color: categories[item.categoryId] == null
              ? const Color(0xFF8A8F8A)
              : CategoryIcons.colorFor(categories[item.categoryId]!.colorValue),
        ),
    ];
  }
}

/// Centered modal prompt for the monthly goal amount.
class _GoalAmountDialog extends StatefulWidget {
  const _GoalAmountDialog({
    required this.initialAmount,
    required this.onCancel,
    required this.onSubmit,
  });

  final double initialAmount;
  final VoidCallback onCancel;
  final ValueChanged<double> onSubmit;

  @override
  State<_GoalAmountDialog> createState() => _GoalAmountDialogState();
}

class _GoalAmountDialogState extends State<_GoalAmountDialog> {
  late final TextEditingController _controller;
  String? _error;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: widget.initialAmount > 0
          ? widget.initialAmount.toStringAsFixed(2)
          : '',
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final parsed = double.tryParse(_controller.text.trim());
    if (parsed == null) {
      setState(() => _error = 'Enter a valid amount.');
      return;
    }
    widget.onSubmit(parsed);
  }

  @override
  Widget build(BuildContext context) {
    final hasGoal = widget.initialAmount > 0;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Monthly goal', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 16),
        AppTextField(
          label: 'Goal amount',
          controller: _controller,
          hintText: '0.00',
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          errorText: _error,
          onChanged: (_) {
            if (_error != null) {
              setState(() => _error = null);
            }
          },
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            if (hasGoal) ...[
              Expanded(
                child: TextButton(
                  onPressed: () => widget.onSubmit(0),
                  child: const Text('Clear'),
                ),
              ),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: TextButton(
                onPressed: widget.onCancel,
                child: const Text('Cancel'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton(
                onPressed: _submit,
                child: const Text('Save'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
