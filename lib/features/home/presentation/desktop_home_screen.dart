import 'package:budgetious/app/theme.dart';
import 'package:budgetious/core/domain/category.dart';
import 'package:budgetious/core/domain/category_icons.dart';
import 'package:budgetious/core/domain/month_bounds.dart';
import 'package:budgetious/core/widgets/app_loading_indicator.dart';
import 'package:budgetious/core/widgets/app_text_field.dart';
import 'package:budgetious/core/widgets/currency_text.dart';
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
import '../../settings/presentation/providers.dart';
import '../domain/home_dashboard.dart';
import 'providers.dart';
import 'widgets/category_pie_chart.dart';
import 'widgets/category_ranking.dart';
import 'widgets/desktop_kpi_card.dart';
import 'widgets/home_progress_chart.dart';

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

  /// Horizontal padding `DesktopPageHeader` applies around its content, which
  /// the compact-stepper decision has to account for.
  static const _headerHorizontalPadding = 24.0;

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
        child: LayoutBuilder(
          builder: (context, constraints) {
            // `DesktopPageHeader` drops its `center` widget once its inner
            // width falls under its compact breakpoint, which would otherwise
            // hide the month stepper entirely. Reserve a compact sub-header bar
            // for it so the stepper stays reachable at every desktop width.
            final headerInnerWidth =
                constraints.maxWidth - _headerHorizontalPadding * 2;
            final useCompactStepper =
                headerInnerWidth < DesktopPageHeader.compactBreakpoint;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DesktopPageHeader(
                  title: 'Home',
                  center:
                      useCompactStepper ? null : const _DesktopMonthStepper(),
                  onRefresh: () => _refresh(ref),
                  onAddExpense: () => showAddExpenseSheet(context, ref),
                ),
                if (useCompactStepper) const _CompactMonthStepperBar(),
                Expanded(
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1280),
                      child: dashboard.when(
                        loading: () =>
                            const AppLoadingIndicator(fullScreen: true),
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
                                onEditGoal: () => _editGoal(
                                  context,
                                  ref,
                                  month,
                                  goalAmount,
                                ),
                              ),
                              const SizedBox(height: 24),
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
            );
          },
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
          child: Tooltip(
            message: label,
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
        ),
        IconButton(
          tooltip: 'Next month',
          icon: const Icon(Icons.chevron_right),
          onPressed: canGoNext ? controller.next : null,
        ),
        if (!isCurrentMonth)
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 4),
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

/// Compact-width home of the month stepper.
///
/// [DesktopPageHeader] hides its `center` widget below its compact breakpoint,
/// so narrow workspaces render the stepper here instead: a slim strip directly
/// under the header, closed off by the same hairline the header uses.
class _CompactMonthStepperBar extends StatelessWidget {
  const _CompactMonthStepperBar();

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('desktop-home-compact-stepper'),
      alignment: AlignmentDirectional.centerStart,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 6),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: Theme.of(context)
                .colorScheme
                .outlineVariant
                .withValues(alpha: 0.35),
          ),
        ),
      ),
      child: const _DesktopMonthStepper(),
    );
  }
}

/// The top bento row: budget ceiling, current spend and the editable goal.
///
/// All three cards share [DesktopKpiCard]; on a wide workspace they sit in one
/// equal-height row so their labels, values and footers line up.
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
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final cards = <Widget>[
      DesktopKpiCard(
        icon: Icons.savings_outlined,
        label: 'Monthly budget',
        value: CurrencyText(
          amount: dashboard.budgetLimit,
          style: theme.textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        iconBackground: scheme.primaryContainer,
        iconForeground: scheme.onPrimaryContainer,
        footer: Text(
          'Fixed ceiling for this month',
          style: theme.textTheme.bodySmall?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
      ),
      DesktopKpiCard(
        icon: Icons.receipt_long_outlined,
        label: 'Spent this month',
        value: CurrencyText(
          amount: dashboard.currentSpend,
          style: theme.textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        iconBackground: scheme.tertiaryContainer,
        iconForeground: scheme.onTertiaryContainer,
        footer: _SpendFooter(dashboard: dashboard),
      ),
      DesktopKpiCard(
        icon: Icons.flag_outlined,
        label: 'Monthly goal',
        value: goalAmount > 0
            ? CurrencyText(
                amount: goalAmount,
                style: theme.textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              )
            : Text(
                'No goal set',
                style: theme.textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: scheme.onSurfaceVariant,
                ),
              ),
        iconBackground: scheme.tertiaryContainer,
        iconForeground: scheme.onTertiaryContainer,
        trailing: IconButton(
          tooltip: goalAmount > 0 ? 'Edit goal' : 'Set goal',
          icon: Icon(
            goalAmount > 0 ? Icons.edit_outlined : Icons.add_circle_outline,
            size: 18,
          ),
          visualDensity: VisualDensity.compact,
          onPressed: onEditGoal,
        ),
        footer: Text(
          'Goal for this month',
          style: theme.textTheme.bodySmall?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= DesktopHomeScreen._kpiRowBreakpoint) {
          return IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: cards[0]),
                const SizedBox(width: 16),
                Expanded(child: cards[1]),
                const SizedBox(width: 16),
                Expanded(child: cards[2]),
              ],
            ),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            cards[0],
            const SizedBox(height: 16),
            cards[1],
            const SizedBox(height: 16),
            cards[2],
          ],
        );
      },
    );
  }
}

/// `left` pill plus the off-budget note, shown under "Spent this month".
class _SpendFooter extends StatelessWidget {
  const _SpendFooter({required this.dashboard});

  final HomeDashboard dashboard;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final overBudget = dashboard.budgetLimit > 0 &&
        dashboard.currentSpend > dashboard.budgetLimit;
    final pillColor = overBudget
        ? scheme.error
        : dashboard.leftover > 0
            ? scheme.primary
            : scheme.onSurfaceVariant;
    final pillIcon = overBudget
        ? Icons.warning_amber_outlined
        : Icons.account_balance_wallet_outlined;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: pillColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(pillIcon, size: 15, color: pillColor),
                const SizedBox(width: 6),
                CurrencyText(
                  amount: dashboard.leftover,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: pillColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 4),
                Text(
                  'left',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: pillColor,
                  ),
                ),
              ],
            ),
          ),
        ),
        // Spending on off-budget budgets sits outside the monthly ceiling, so
        // it is shown here instead of inflating 'Spent this month'.
        if (dashboard.offBudgetSpend > 0) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              Text(
                'Off-budget: ',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              CurrencyText(
                amount: dashboard.offBudgetSpend,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ],
      ],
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
    final theme = Theme.of(context);
    // The desktop canvas has room for a larger legend than the mobile card.
    final labelStyle = theme.textTheme.bodyLarge;
    final emphasisStyle = theme.textTheme.titleSmall?.copyWith(
      fontWeight: FontWeight.w600,
    );
    final breakdown = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CategoryPieChart(
          slices: _buildSlices(dashboard, categories, theme.colorScheme),
          legendLabelStyle: labelStyle,
          legendValueStyle: emphasisStyle,
          chartSize: 180,
          legendRowPadding: 5,
        ),
        const SizedBox(height: 16),
        CategoryRanking(
          spending: dashboard.categorySpending,
          categories: categories,
          labelStyle: labelStyle,
          amountStyle: emphasisStyle,
          shareStyle: theme.textTheme.labelLarge,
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
