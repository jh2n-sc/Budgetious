import 'package:budgetious/core/domain/category.dart';
import 'package:budgetious/core/widgets/app_button.dart';
import 'package:budgetious/core/widgets/app_dialog.dart';
import 'package:budgetious/core/widgets/app_empty_state.dart';
import 'package:budgetious/core/widgets/app_loading_indicator.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/budget.dart';
import 'providers.dart';
import 'widgets/budget_form.dart';
import 'widgets/budget_list.dart';

class BudgetsScreen extends ConsumerWidget {
  const BudgetsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summaries = ref.watch(budgetSummariesProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Budgets')),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showBudgetForm(context),
        child: const Icon(Icons.add),
      ),
      body: summaries.when(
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
            return AppEmptyState(
              title: 'No budgets yet',
              message: 'Create a budget to start tracking your spending.',
              icon: Icons.account_balance_wallet_outlined,
              action: AppButton(
                label: 'Add budget',
                icon: Icons.add,
                onPressed: () => _showBudgetForm(context),
              ),
            );
          }

          final categories =
              ref.watch(categoryListProvider).valueOrNull ??
              const <Category>[];
          final categoryNames = {
            for (final category in categories) category.id: category.name,
          };

          return BudgetList(
            summaries: items,
            categoryNames: categoryNames,
            onTap: (budget) => _showBudgetForm(context, initial: budget),
            onDelete: (budget) => _deleteBudget(context, ref, budget),
          );
        },
      ),
    );
  }

  Future<void> _showBudgetForm(BuildContext context, {Budget? initial}) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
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
    final now = DateTime.now();
    final budget = Budget(
      id: existing?.id ?? 'budget-${now.microsecondsSinceEpoch}',
      name: result.name,
      categoryId: result.categoryId,
      amount: result.amount,
      periodStart: result.periodStart,
      periodEnd: result.periodEnd,
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
    );

    await ref.read(budgetRepositoryProvider).saveBudget(budget);
    ref.invalidate(budgetListProvider);
    ref.invalidate(spentByBudgetProvider);
    ref.invalidate(budgetSummariesProvider);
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

    await ref.read(budgetRepositoryProvider).deleteBudget(budget.id);
    ref.invalidate(budgetListProvider);
    ref.invalidate(spentByBudgetProvider);
    ref.invalidate(budgetSummariesProvider);
  }
}
