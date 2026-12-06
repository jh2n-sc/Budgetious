import 'package:budgetious/core/domain/category.dart';
import 'package:budgetious/core/platform/app_layout_mode.dart';
import 'package:budgetious/core/widgets/app_card.dart';
import 'package:budgetious/core/widgets/app_dialog.dart';
import 'package:budgetious/core/widgets/app_empty_state.dart';
import 'package:budgetious/core/widgets/app_loading_indicator.dart';
import 'package:budgetious/core/widgets/currency_text.dart';
import 'package:budgetious/features/settings/presentation/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/expense.dart';
import 'desktop_expenses_screen.dart';
import 'providers.dart';
import 'widgets/add_expense_fab.dart';
import 'widgets/expense_filters.dart';
import 'widgets/expense_list_item.dart';
import 'widgets/expense_table.dart';

Future<bool> _confirmDeleteExpense(BuildContext context) async {
  final confirmed = await AppDialog.confirm(
    context: context,
    title: 'Delete expense?',
    message: 'This expense will be removed from your local data.',
    confirmLabel: 'Delete',
  );
  return confirmed ?? false;
}

class ExpensesScreen extends ConsumerWidget {
  const ExpensesScreen({super.key});

  static const _desktopBreakpoint = 720.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Desktop (Linux / Windows) renders the web-app workspace instead of the
    // mobile AppBar + FAB + swipe-to-dismiss list.
    if (ref.watch(appLayoutModeProvider).isDesktop) {
      return const DesktopExpensesScreen();
    }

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
      floatingActionButton: const AddExpenseFab(),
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
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: AppCard(
                // Trailing space comes from the amount column below, so the
                // total amount lines up with the amounts in the rows.
                accent: Theme.of(context).colorScheme.primary,
                padding: const EdgeInsets.fromLTRB(16, 12, 0, 12),
                child: Row(
                  children: [
                    _TotalBadge(
                      background:
                          Theme.of(context).colorScheme.primaryContainer,
                      foreground:
                          Theme.of(context).colorScheme.onPrimaryContainer,
                    ),
                    // Matches the title gap of the rows below.
                    const SizedBox(width: 16),
                    Expanded(
                      child: Text(
                        'Total',
                        style:
                            Theme.of(context).textTheme.titleMedium?.copyWith(
                                  color: Theme.of(context).colorScheme.primary,
                                  fontWeight: FontWeight.w600,
                                ),
                      ),
                    ),
                    total.when(
                      data: (value) => CurrencyText(
                        amount: value,
                        style:
                            Theme.of(context).textTheme.titleMedium?.copyWith(
                                  color: Theme.of(context).colorScheme.primary,
                                  fontWeight: FontWeight.w600,
                                ),
                      ),
                      loading: () => const AppLoadingIndicator(size: 16),
                      error: (_, __) => const Text('—'),
                    ),
                    const SizedBox(width: expenseAmountColumnInset),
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
                            onRowTap: (expense) => showAddExpenseSheet(
                              context,
                              ref,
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
                        onTap: (expense) =>
                            showAddExpenseSheet(context, ref, initial: expense),
                        onDelete: (expense) => _delete(context, ref, expense),
                        onConfirmedDelete: (expense) =>
                            _deleteExpense(ref, expense),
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

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    Expense expense,
  ) async {
    if (await _confirmDeleteExpense(context)) {
      await _deleteExpense(ref, expense);
    }
  }

  Future<void> _deleteExpense(WidgetRef ref, Expense expense) {
    return ref.read(expenseControllerProvider).delete(expense.id);
  }
}

class _TotalBadge extends StatelessWidget {
  const _TotalBadge({required this.background, required this.foreground});

  final Color background;
  final Color foreground;

  /// Matches the 40pt leading avatar of an expense row so labels align.
  static const double _size = 40;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: _size,
      height: _size,
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(Icons.receipt_long_outlined, size: 20, color: foreground),
    );
  }
}

class _ExpenseList extends StatefulWidget {
  const _ExpenseList({
    required this.expenses,
    required this.categoryLabels,
    required this.budgetLabels,
    required this.hasSearchQuery,
    required this.onTap,
    required this.onDelete,
    required this.onConfirmedDelete,
  });

  final List<Expense> expenses;
  final Map<String, String> categoryLabels;
  final Map<String, String> budgetLabels;
  final bool hasSearchQuery;
  final ValueChanged<Expense> onTap;

  /// Asks for confirmation, then deletes (the row's trash icon).
  final ValueChanged<Expense> onDelete;

  /// Deletes without asking again, for the already confirmed swipe gesture.
  final ValueChanged<Expense> onConfirmedDelete;

  @override
  State<_ExpenseList> createState() => _ExpenseListState();
}

class _ExpenseListState extends State<_ExpenseList> {
  /// Swiped rows whose delete is still being written. [Dismissible] requires
  /// the row to leave the tree on the same frame, but the CSV write is async.
  final Set<String> _pendingDeleteIds = {};

  @override
  void didUpdateWidget(covariant _ExpenseList oldWidget) {
    super.didUpdateWidget(oldWidget);
    _pendingDeleteIds.removeWhere(
      (id) => !widget.expenses.any((expense) => expense.id == id),
    );
  }

  void _dismiss(Expense expense) {
    setState(() => _pendingDeleteIds.add(expense.id));
    widget.onConfirmedDelete(expense);
  }

  @override
  Widget build(BuildContext context) {
    final expenses = widget.expenses
        .where((expense) => !_pendingDeleteIds.contains(expense.id))
        .toList(growable: false);
    if (expenses.isEmpty) {
      if (widget.hasSearchQuery) {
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
            alignment: AlignmentDirectional.centerEnd,
            padding: const EdgeInsetsDirectional.only(end: 24),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.errorContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              Icons.delete_outline,
              color: Theme.of(context).colorScheme.onErrorContainer,
            ),
          ),
          confirmDismiss: (_) => _confirmDeleteExpense(context),
          onDismissed: (_) => _dismiss(expense),
          child: AppCard(
            padding: EdgeInsets.zero,
            child: ExpenseListItem(
              expense: expense,
              categoryLabel:
                  widget.categoryLabels[expense.categoryId] ?? 'Uncategorized',
              budgetLabel: expense.budgetId == null
                  ? null
                  : widget.budgetLabels[expense.budgetId],
              onTap: () => widget.onTap(expense),
              onDelete: () => widget.onDelete(expense),
            ),
          ),
        );
      },
    );
  }
}
