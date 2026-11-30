import 'package:budgetious/core/domain/category.dart';
import 'package:budgetious/core/domain/category_icons.dart';
import 'package:budgetious/core/widgets/app_empty_state.dart';
import 'package:budgetious/core/widgets/app_loading_indicator.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../budgets/presentation/providers.dart';
import '../../expenses/presentation/providers.dart';
import '../../expenses/presentation/widgets/expense_form.dart';
import '../domain/home_dashboard.dart';
import 'providers.dart';
import 'widgets/category_pie_chart.dart';
import 'widgets/category_ranking.dart';
import 'widgets/home_progress_chart.dart';
import 'widgets/home_summary_cards.dart';

class HomeDashboardScreen extends ConsumerWidget {
  const HomeDashboardScreen({super.key});

  static const _wideBreakpoint = 600.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dashboard = ref.watch(homeDashboardProvider);
    final categories =
        ref.watch(categoryListProvider).valueOrNull ?? const <Category>[];
    final categoryIndex = {
      for (final category in categories) category.id: category,
    };

    return Scaffold(
      appBar: AppBar(
        title: const Text('Home'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh),
            onPressed: () => _refresh(ref),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        tooltip: 'Add expense',
        onPressed: () => _openQuickAdd(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Add expense'),
      ),
      body: dashboard.when(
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
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                DateFormat.yMMMM().format(data.now),
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
              ),
              const SizedBox(height: 12),
              _SummaryCards(dashboard: data),
              const SizedBox(height: 16),
              const HomeProgressChart(),
              const SizedBox(height: 16),
              CategoryPieChart(
                slices: _buildSlices(data, categoryIndex),
              ),
              const SizedBox(height: 16),
              CategoryRanking(
                spending: data.categorySpending,
                categories: categoryIndex,
              ),
            ],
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
              : CategoryIcons.colorFor(
                  categories[item.categoryId]!.colorValue,
                ),
        ),
    ];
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
