import 'package:budgetious/core/domain/category.dart';
import 'package:budgetious/core/domain/month_bounds.dart';
import 'package:budgetious/core/domain/category_icons.dart';
import 'package:budgetious/core/widgets/app_card.dart';
import 'package:budgetious/core/widgets/app_empty_state.dart';
import 'package:budgetious/core/widgets/app_loading_indicator.dart';
import 'package:budgetious/core/widgets/currency_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../budgets/presentation/providers.dart';
import '../../expenses/presentation/providers.dart';
import '../../expenses/presentation/widgets/expense_form.dart';
import '../../goals/presentation/providers.dart';
import '../../settings/presentation/providers.dart';
import '../../sync/presentation/providers.dart';
import '../domain/home_dashboard.dart';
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
    final dashboard = ref.watch(homeDashboardProvider);
    final categories =
        ref.watch(categoryListProvider).valueOrNull ?? const <Category>[];
    final categoryIndex = {
      for (final category in categories) category.id: category,
    };

    return Scaffold(
      appBar: AppBar(
        title: const Text('Home'),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(48),
          child: _MonthNavigator(),
        ),
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: 'Add expense',
        shape: const CircleBorder(),
        onPressed: () => _openQuickAdd(context, ref),
        child: const Icon(Icons.add),
      ),
      body: SafeArea(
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
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
              children: [
                _SummaryCards(dashboard: data),
                const SizedBox(height: 16),
                const _GoalCard(),
                const SizedBox(height: 16),
                const HomeProgressChart(),
                const SizedBox(height: 16),
                CategoryPieChart(slices: _buildSlices(data, categoryIndex)),
                const SizedBox(height: 16),
                CategoryRanking(
                  spending: data.categorySpending,
                  categories: categoryIndex,
                ),
              ],
            ),
          ),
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

  Future<void> _openQuickAdd(BuildContext context, WidgetRef ref) async {
    final categories = await ref.read(expenseCategoriesProvider.future);
    if (!context.mounted) {
      return;
    }
    if (categories.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Create a category before adding an expense.'),
        ),
      );
      return;
    }
    final budgets = await ref.read(expenseBudgetLabelsProvider.future);
    if (!context.mounted) {
      return;
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          bottom: MediaQuery.viewInsetsOf(sheetContext).bottom + 16,
        ),
        child: SingleChildScrollView(
          child: ExpenseForm(
            categories: categories,
            budgets: budgets,
            onCancel: () => Navigator.of(sheetContext).pop(),
            onSubmit: (expense) async {
              await ref.read(expenseControllerProvider).save(expense);
              if (sheetContext.mounted) {
                Navigator.of(sheetContext).pop();
              }
            },
          ),
        ),
      ),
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
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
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

/// Editable goal for the viewed month, shown beneath the budget ceiling.
class _GoalCard extends ConsumerWidget {
  const _GoalCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final month = ref.watch(homeSelectedMonthProvider);
    final goal = ref.watch(goalForMonthProvider(month)).valueOrNull;
    final amount = goal?.amount ?? 0;
    final scheme = Theme.of(context).colorScheme;
    final hasGoal = amount > 0;

    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: scheme.tertiaryContainer,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              Icons.flag_outlined,
              size: 20,
              color: scheme.onTertiaryContainer,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Monthly goal',
                  style: Theme.of(context)
                      .textTheme
                      .labelMedium
                      ?.copyWith(color: scheme.onSurfaceVariant),
                ),
                const SizedBox(height: 2),
                hasGoal
                    ? CurrencyText(
                        amount: amount,
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.w600),
                      )
                    : Text(
                        'No goal set',
                        style: Theme.of(context)
                            .textTheme
                            .bodyMedium
                            ?.copyWith(color: scheme.onSurfaceVariant),
                      ),
              ],
            ),
          ),
          IconButton(
            tooltip: hasGoal ? 'Edit goal' : 'Set goal',
            icon: Icon(hasGoal ? Icons.edit_outlined : Icons.add),
            onPressed: () => _editGoal(context, ref, month, amount),
          ),
        ],
      ),
    );
  }

  Future<void> _editGoal(
    BuildContext context,
    WidgetRef ref,
    DateTime month,
    double currentAmount,
  ) async {
    final controller = TextEditingController(
      text: currentAmount > 0 ? currentAmount.toStringAsFixed(2) : '',
    );
    final result = await showDialog<double>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Monthly goal'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            labelText: 'Goal amount',
            hintText: '0.00',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(-1),
            child: const Text('Clear'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final parsed = double.tryParse(controller.text.trim());
              Navigator.of(dialogContext).pop(parsed ?? -1);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();

    if (result == null) {
      return;
    }
    await ref.read(goalControllerProvider).setGoal(month, result);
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
