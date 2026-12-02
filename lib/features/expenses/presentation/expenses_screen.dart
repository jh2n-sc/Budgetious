import 'package:budgetious/core/domain/category.dart';
import 'package:budgetious/core/widgets/app_card.dart';
import 'package:budgetious/core/widgets/app_dialog.dart';
import 'package:budgetious/core/widgets/app_empty_state.dart';
import 'package:budgetious/core/widgets/app_loading_indicator.dart';
import 'package:budgetious/core/widgets/currency_text.dart';
import 'package:budgetious/features/settings/presentation/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/expense.dart';
import 'providers.dart';
import 'widgets/expense_filters.dart';
import 'widgets/expense_form.dart';
import 'widgets/expense_list_item.dart';
import 'widgets/expense_table.dart';

class ExpensesScreen extends ConsumerWidget {
  const ExpensesScreen({super.key});

  static const _desktopBreakpoint = 720.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final expenses = ref.watch(filteredExpensesProvider);
    final total = ref.watch(filteredTotalProvider);
    final categories =
        ref.watch(expenseCategoriesProvider).valueOrNull ?? const <Category>[];
    final budgetLabels = ref.watch(expenseBudgetLabelsProvider).valueOrNull ??
        const <String, String>{};
    final filters = ref.watch(expenseFiltersProvider);
    final categoryLabels = {
      for (final category in categories) category.id: category.name,
    };

    return Scaffold(
      appBar: AppBar(title: const Text('Expenses')),
      floatingActionButton: FloatingActionButton(
        tooltip: 'Add expense',
        shape: const CircleBorder(),
        onPressed: () => _openForm(
          context,
          ref,
          categories: categories,
          budgets: budgetLabels,
        ),
        child: const Icon(Icons.add),
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: ExpenseFiltersBar(
                filters: filters,
                categories: categories,
                budgets: budgetLabels,
                monthStartDay:
                    ref.watch(settingsControllerProvider).monthStartDay,
                onChanged: (next) =>
                    ref.read(expenseFiltersProvider.notifier).state = next,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: AppCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.secondaryContainer,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        Icons.receipt_long_outlined,
                        size: 20,
                        color:
                            Theme.of(context).colorScheme.onSecondaryContainer,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Total',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    total.when(
                      data: (value) => CurrencyText(amount: value),
                      loading: () => const AppLoadingIndicator(size: 16),
                      error: (_, __) => const Text('—'),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: expenses.when(
                data: (items) => RefreshIndicator(
                  onRefresh: () => _refresh(ref),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      if (constraints.maxWidth >= _desktopBreakpoint) {
                        return Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: ExpenseTable(
                            expenses: items,
                            categoryLabels: categoryLabels,
                            budgetLabels: budgetLabels,
                            hasSearchQuery:
                                filters.searchQuery.trim().isNotEmpty,
                            onRowTap: (expense) => _openForm(
                              context,
                              ref,
                              categories: categories,
                              budgets: budgetLabels,
                              initial: expense,
                            ),
                            onRowDelete: (expense) =>
                                _delete(context, ref, expense),
                          ),
                        );
                      }
                      return _ExpenseList(
                        expenses: items,
                        categoryLabels: categoryLabels,
                        budgetLabels: budgetLabels,
                        hasSearchQuery: filters.searchQuery.trim().isNotEmpty,
                        onTap: (expense) => _openForm(
                          context,
                          ref,
                          categories: categories,
                          budgets: budgetLabels,
                          initial: expense,
                        ),
                        onDelete: (expense) => _delete(context, ref, expense),
                      );
                    },
                  ),
                ),
                loading: () => const AppLoadingIndicator(fullScreen: true),
                error: (error, __) => AppEmptyState(
                  title: 'Could not load expenses',
                  message: error.toString(),
                  icon: Icons.error_outline,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _refresh(WidgetRef ref) async {
    ref.invalidate(expenseListProvider);
  }

  Future<void> _openForm(
    BuildContext context,
    WidgetRef ref, {
    required List<Category> categories,
    required Map<String, String> budgets,
    Expense? initial,
  }) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          bottom: MediaQuery.of(context).viewInsets.bottom + 16,
        ),
        child: SingleChildScrollView(
          child: ExpenseForm(
            initial: initial,
            categories: categories,
            budgets: budgets,
            onCancel: () => Navigator.of(context).pop(),
            onSubmit: (expense) async {
              await ref.read(expenseControllerProvider).save(expense);
              if (context.mounted) {
                Navigator.of(context).pop();
              }
            },
          ),
        ),
      ),
    );
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    Expense expense,
  ) async {
    final confirmed = await AppDialog.confirm(
      context: context,
      title: 'Delete expense?',
      message: 'This expense will be removed from your local data.',
      confirmLabel: 'Delete',
    );
    if (confirmed ?? false) {
      await ref.read(expenseControllerProvider).delete(expense.id);
    }
  }
}

class _ExpenseList extends StatelessWidget {
  const _ExpenseList({
    required this.expenses,
    required this.categoryLabels,
    required this.budgetLabels,
    required this.hasSearchQuery,
    required this.onTap,
    required this.onDelete,
  });

  final List<Expense> expenses;
  final Map<String, String> categoryLabels;
  final Map<String, String> budgetLabels;
  final bool hasSearchQuery;
  final ValueChanged<Expense> onTap;
  final ValueChanged<Expense> onDelete;

  Future<bool> _confirmDelete(BuildContext context) async {
    final confirmed = await AppDialog.confirm(
      context: context,
      title: 'Delete expense?',
      message: 'This expense will be removed from your local data.',
      confirmLabel: 'Delete',
    );
    return confirmed ?? false;
  }

  @override
  Widget build(BuildContext context) {
    if (expenses.isEmpty) {
      if (hasSearchQuery) {
        return const AppEmptyState(
          title: 'No matching expenses',
          message: 'Try a different search or clear your filters.',
          icon: Icons.search_off_outlined,
        );
      }
      return const AppEmptyState(
        title: 'No expenses yet',
        message: 'Tap + to record your first expense.',
        icon: Icons.receipt_long_outlined,
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
      itemCount: expenses.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final expense = expenses[index];
        return Dismissible(
          key: ValueKey('expense-${expense.id}'),
          direction: DismissDirection.endToStart,
          background: Container(
            alignment: Alignment.centerRight,
            padding: const EdgeInsets.only(right: 24),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.errorContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              Icons.delete_outline,
              color: Theme.of(context).colorScheme.onErrorContainer,
            ),
          ),
          confirmDismiss: (_) => _confirmDelete(context),
          onDismissed: (_) => onDelete(expense),
          child: AppCard(
            padding: EdgeInsets.zero,
            child: ExpenseListItem(
              expense: expense,
              categoryLabel:
                  categoryLabels[expense.categoryId] ?? 'Uncategorized',
              budgetLabel: expense.budgetId == null
                  ? null
                  : budgetLabels[expense.budgetId],
              onTap: () => onTap(expense),
              onDelete: () => onDelete(expense),
            ),
          ),
        );
      },
    );
  }
}
