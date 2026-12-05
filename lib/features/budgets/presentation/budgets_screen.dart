import 'package:budgetious/core/domain/category.dart';
import 'package:budgetious/core/platform/app_layout_mode.dart';
import 'package:budgetious/core/widgets/app_button.dart';
import 'package:budgetious/core/widgets/app_dialog.dart';
import 'package:budgetious/core/widgets/app_empty_state.dart';
import 'package:budgetious/core/widgets/app_loading_indicator.dart';
import 'package:budgetious/core/widgets/amount_prompt_form.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../expenses/presentation/widgets/add_expense_fab.dart';
import '../../goals/presentation/providers.dart';
import '../../goals/presentation/widgets/monthly_goal_card.dart';
import '../domain/budget.dart';
import 'desktop_budgets_screen.dart';
import 'providers.dart';
import 'widgets/budget_form.dart';
import 'widgets/budget_list.dart';

class BudgetsScreen extends ConsumerWidget {
  const BudgetsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Desktop (Linux / Windows) renders the wide card grid; everything below is
    // the untouched mobile presentation.
    if (ref.watch(appLayoutModeProvider).isDesktop) {
      return const DesktopBudgetsScreen();
    }
    final summaries = ref.watch(budgetSummariesProvider);
    final month = ref.watch(currentBudgetMonthProvider);
    final goalAmount =
        ref.watch(goalForMonthProvider(month)).valueOrNull?.amount ?? 0;

    return Scaffold(
      appBar: AppBar(title: const Text('Budgets')),
      floatingActionButton: const AddExpenseFab(),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: MonthlyGoalCard(
                amount: goalAmount,
                highlighted: true,
                onEdit: () => _editGoal(context, ref, month, goalAmount),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: AppButton(
                label: 'Add budget',
                icon: Icons.add,
                expanded: true,
                onPressed: () => _addBudget(context, ref),
              ),
            ),
            Expanded(
              child: summaries.when(
                loading: () => const AppLoadingIndicator(fullScreen: true),
                error: (error, stackTrace) => AppEmptyState(
                  title: 'Could not load budgets',
                  message: '$error',
                  icon: Icons.error_outline,
                  action: AppButton(
                    label: 'Retry',
                    onPressed: () => ref.invalidate(budgetSummariesProvider),
                  ),
                ),
                data: (items) {
                  if (items.isEmpty) {
                    return const AppEmptyState(
                      title: 'No budgets yet',
                      message:
                          'Create a budget to start tracking your spending.',
                      icon: Icons.account_balance_wallet_outlined,
                    );
                  }

                  final categories =
                      ref.watch(categoryListProvider).valueOrNull ??
                          const <Category>[];
                  final categoryNames = {
                    for (final category in categories)
                      category.id: category.name,
                  };

                  return RefreshIndicator(
                    onRefresh: () => _refresh(ref),
                    child: BudgetList(
                      summaries: items,
                      categoryNames: categoryNames,
                      onTap: (budget) =>
                          _showBudgetForm(context, initial: budget),
                      onAddMoney: (budget) => _addMoney(context, ref, budget),
                      onDelete: (budget) => _deleteBudget(context, ref, budget),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _addBudget(BuildContext context, WidgetRef ref) {
    final items = ref.read(budgetSummariesProvider).valueOrNull ?? const [];
    _showBudgetForm(
      context,
      template:
          BudgetController.latestBudget([for (final b in items) b.budget]),
    );
  }

  Future<void> _refresh(WidgetRef ref) async {
    ref.read(budgetControllerProvider).refresh();
  }

  /// Sets (or clears, when the amount is not positive) the goal for [month].
  Future<void> _editGoal(
    BuildContext context,
    WidgetRef ref,
    DateTime month,
    double currentAmount,
  ) async {
    final amount = await showAmountPromptModal(
      context: context,
      title: 'Monthly goal',
      label: 'Goal amount',
      submitLabel: 'Save',
      initialAmount: currentAmount > 0 ? currentAmount : null,
      onClear: currentAmount > 0
          ? () => ref.read(goalControllerProvider).setGoal(month, 0)
          : null,
    );
    if (amount == null) {
      return;
    }
    await ref.read(goalControllerProvider).setGoal(month, amount);
  }

  Future<void> _addMoney(
    BuildContext context,
    WidgetRef ref,
    Budget budget,
  ) async {
    final amount = await showAmountPromptModal(
      context: context,
      title: 'Add money to "${budget.name}"',
      label: 'Amount to add',
      submitLabel: 'Add',
    );
    if (amount == null) {
      return;
    }
    await ref.read(budgetControllerProvider).addMoney(budget, amount);
  }

  Future<void> _showBudgetForm(
    BuildContext context, {
    Budget? initial,
    Budget? template,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheetContext) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
        ),
        child: Consumer(
          builder: (context, ref, child) {
            final categories = ref.watch(categoryListProvider);
            return categories.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(32),
                child: AppLoadingIndicator(),
              ),
              error: (error, stackTrace) => Padding(
                padding: const EdgeInsets.all(24),
                child: Text('Could not load categories: $error'),
              ),
              data: (items) => BudgetForm(
                categories: items,
                initial: initial,
                template: initial == null ? template : null,
                onCancel: () => Navigator.of(sheetContext).pop(),
                onSubmit: (result) => _saveBudget(
                  ref: ref,
                  navigator: Navigator.of(sheetContext),
                  result: result,
                  existing: initial,
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _saveBudget({
    required WidgetRef ref,
    required NavigatorState navigator,
    required BudgetFormResult result,
    Budget? existing,
  }) async {
    await ref.read(budgetControllerProvider).saveBudget(
          existing: existing,
          name: result.name,
          categoryId: result.categoryId,
          amount: result.amount,
          periodStart: result.periodStart,
          periodEnd: result.periodEnd,
          type: result.type,
        );
    navigator.pop();
  }

  Future<void> _deleteBudget(
    BuildContext context,
    WidgetRef ref,
    Budget budget,
  ) async {
    final confirmed = await AppDialog.confirm(
      context: context,
      title: 'Delete budget?',
      message: 'Delete "${budget.name}"? This cannot be undone.',
      confirmLabel: 'Delete',
    );
    if (confirmed != true) {
      return;
    }

    await ref.read(budgetControllerProvider).deleteBudget(budget);
  }
}
