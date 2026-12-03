import 'package:budgetious/app/theme.dart';
import 'package:budgetious/core/domain/category.dart';
import 'package:budgetious/core/widgets/app_dialog.dart';
import 'package:budgetious/core/widgets/app_loading_indicator.dart';
import 'package:budgetious/core/widgets/currency_text.dart';
import 'package:budgetious/core/widgets/desktop/desktop_empty_state.dart';
import 'package:budgetious/core/widgets/desktop/desktop_page_header.dart';
import 'package:budgetious/features/settings/presentation/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../domain/expense.dart';
import '../domain/expense_filters.dart';
import 'desktop_expense_column_widths.dart';
import 'providers.dart';
import 'widgets/add_expense_fab.dart';
import 'widgets/desktop_expense_table.dart';
import 'widgets/expense_filters.dart' show activeFilterCount;

const String _dateFormat = 'MMM d, y';

/// The desktop (Linux / Windows) Expenses workspace: a web-app style header, an
/// inline filter toolbar with a filtered total & count pill, and a sortable
/// data table. Mobile keeps the existing [ExpensesScreen] layout untouched.
class DesktopExpensesScreen extends ConsumerStatefulWidget {
  const DesktopExpensesScreen({super.key});

  @override
  ConsumerState<DesktopExpensesScreen> createState() =>
      _DesktopExpensesScreenState();
}

class _DesktopExpensesScreenState extends ConsumerState<DesktopExpensesScreen> {
  late final TextEditingController _searchController;
  final FocusNode _searchFocusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(
      text: ref.read(expenseFiltersProvider).searchQuery,
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  void _applyFilters(ExpenseFilters filters) {
    ref.read(expenseFiltersProvider.notifier).state = filters;
  }

  void _resetFilters(int monthStartDay) {
    _searchController.clear();
    _applyFilters(defaultExpenseFilters(monthStartDay));
  }

  void _setSearchQuery(ExpenseFilters filters, String query) {
    _applyFilters(
      ExpenseFilters(
        categoryId: filters.categoryId,
        budgetId: filters.budgetId,
        fromDate: filters.fromDate,
        toDate: filters.toDate,
        searchQuery: query,
      ),
    );
  }

  Future<void> _pickDate({
    required ExpenseFilters filters,
    required bool isFrom,
  }) async {
    final now = DateTime.now();
    final initial = (isFrom ? filters.fromDate : filters.toDate) ?? now;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(now.year - 5),
      lastDate: DateTime(now.year + 5),
    );
    if (picked == null || !mounted) {
      return;
    }
    _applyFilters(
      ExpenseFilters(
        categoryId: filters.categoryId,
        budgetId: filters.budgetId,
        fromDate: isFrom ? picked : filters.fromDate,
        toDate: isFrom ? filters.toDate : picked,
        searchQuery: filters.searchQuery,
      ),
    );
  }

  Future<void> _deleteExpense(Expense expense) async {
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final expenses = ref.watch(filteredExpensesProvider);
    final total = ref.watch(filteredTotalProvider);
    final filters = ref.watch(expenseFiltersProvider);
    final categories =
        ref.watch(expenseCategoriesProvider).valueOrNull ?? const <Category>[];
    final budgetLabels = ref.watch(expenseBudgetLabelsProvider).valueOrNull ??
        const <String, String>{};
    final monthStartDay = ref.watch(settingsControllerProvider).monthStartDay;

    final categoryLabels = {
      for (final category in categories) category.id: category.name,
    };
    final effectiveCategoryId = categoryLabels.containsKey(filters.categoryId)
        ? filters.categoryId
        : null;
    final effectiveBudgetId =
        budgetLabels.containsKey(filters.budgetId) ? filters.budgetId : null;
    final filterCount = activeFilterCount(filters, monthStartDay);
    final showReset = filterCount > 0 || filters.searchQuery.isNotEmpty;
    final tokens = DesktopSurfaceTokens.of(context);

    // Keep the text field in sync when filters are reset from elsewhere.
    ref.listen<ExpenseFilters>(expenseFiltersProvider, (previous, next) {
      if (next.searchQuery != _searchController.text) {
        _searchController.value = TextEditingValue(
          text: next.searchQuery,
          selection: TextSelection.collapsed(offset: next.searchQuery.length),
        );
      }
    });

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.keyF, control: true): () =>
            _searchFocusNode.requestFocus(),
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          backgroundColor: tokens.canvasBackground,
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DesktopPageHeader(
                title: 'Expenses',
                onRefresh: () => ref.invalidate(expenseListProvider),
                onAddExpense: () => showAddExpenseSheet(context, ref),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 12),
                child: Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SizedBox(
                      width: 320,
                      child: TextField(
                        key: const ValueKey('desktop-expenses-search'),
                        focusNode: _searchFocusNode,
                        controller: _searchController,
                        textInputAction: TextInputAction.search,
                        onChanged: (value) => _setSearchQuery(filters, value),
                        decoration: InputDecoration(
                          hintText: 'Search expenses… (Ctrl+F)',
                          isDense: true,
                          prefixIcon: const Icon(Icons.search),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          suffixIcon: filters.searchQuery.isEmpty
                              ? null
                              : IconButton(
                                  tooltip: 'Clear search',
                                  icon: const Icon(Icons.clear),
                                  onPressed: () {
                                    _searchController.clear();
                                    _setSearchQuery(filters, '');
                                  },
                                ),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 190,
                      child: InputDecorator(
                        decoration: InputDecoration(
                          labelText: 'Category',
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String?>(
                            key: const ValueKey(
                              'desktop-expenses-category-filter',
                            ),
                            value: effectiveCategoryId,
                            isExpanded: true,
                            isDense: true,
                            items: [
                              const DropdownMenuItem<String?>(
                                value: null,
                                child: Text('All categories'),
                              ),
                              for (final category in categories)
                                DropdownMenuItem<String?>(
                                  value: category.id,
                                  child: Text(category.name),
                                ),
                            ],
                            onChanged: (value) => _applyFilters(
                              ExpenseFilters(
                                categoryId: value,
                                budgetId: filters.budgetId,
                                fromDate: filters.fromDate,
                                toDate: filters.toDate,
                                searchQuery: filters.searchQuery,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 180,
                      child: InputDecorator(
                        decoration: InputDecoration(
                          labelText: 'Budget',
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String?>(
                            key: const ValueKey(
                              'desktop-expenses-budget-filter',
                            ),
                            value: effectiveBudgetId,
                            isExpanded: true,
                            isDense: true,
                            items: [
                              const DropdownMenuItem<String?>(
                                value: null,
                                child: Text('All budgets'),
                              ),
                              for (final entry in budgetLabels.entries)
                                DropdownMenuItem<String?>(
                                  value: entry.key,
                                  child: Text(entry.value),
                                ),
                            ],
                            onChanged: (value) => _applyFilters(
                              ExpenseFilters(
                                categoryId: filters.categoryId,
                                budgetId: value,
                                fromDate: filters.fromDate,
                                toDate: filters.toDate,
                                searchQuery: filters.searchQuery,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    _DateFilterButton(
                      key: const ValueKey('desktop-expenses-from-date'),
                      label: 'From',
                      value: filters.fromDate,
                      onPressed: () =>
                          _pickDate(filters: filters, isFrom: true),
                      onCleared: () => _applyFilters(
                        ExpenseFilters(
                          categoryId: filters.categoryId,
                          budgetId: filters.budgetId,
                          toDate: filters.toDate,
                          searchQuery: filters.searchQuery,
                        ),
                      ),
                    ),
                    _DateFilterButton(
                      key: const ValueKey('desktop-expenses-to-date'),
                      label: 'To',
                      value: filters.toDate,
                      onPressed: () =>
                          _pickDate(filters: filters, isFrom: false),
                      onCleared: () => _applyFilters(
                        ExpenseFilters(
                          categoryId: filters.categoryId,
                          budgetId: filters.budgetId,
                          fromDate: filters.fromDate,
                          searchQuery: filters.searchQuery,
                        ),
                      ),
                    ),
                    if (showReset)
                      TextButton.icon(
                        key: const ValueKey('desktop-expenses-reset-filters'),
                        onPressed: () => _resetFilters(monthStartDay),
                        icon: const Icon(
                          Icons.filter_alt_off_outlined,
                          size: 18,
                        ),
                        label: const Text('Reset'),
                      ),
                    TextButton.icon(
                      key: const ValueKey('desktop-expenses-reset-columns'),
                      onPressed: () => ref
                          .read(desktopExpenseColumnWidthsProvider.notifier)
                          .resetAll(),
                      icon: const Icon(Icons.view_column_outlined, size: 18),
                      label: const Text('Reset columns'),
                    ),
                    _SummaryPill(
                      key: const ValueKey('desktop-expenses-summary-pill'),
                      count: expenses.valueOrNull?.length ?? 0,
                      total: total.valueOrNull ?? 0,
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                  child: Container(
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      color: scheme.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: scheme.outlineVariant.withValues(alpha: 0.5),
                      ),
                    ),
                    child: expenses.when(
                      data: (items) => DesktopExpenseTable(
                        expenses: items,
                        categoryLabels: categoryLabels,
                        budgetLabels: budgetLabels,
                        hasSearchQuery: filters.searchQuery.trim().isNotEmpty,
                        hasActiveFilters: filterCount > 0,
                        onRowTap: (expense) =>
                            showAddExpenseSheet(context, ref, initial: expense),
                        onRowEdit: (expense) =>
                            showAddExpenseSheet(context, ref, initial: expense),
                        onRowDelete: _deleteExpense,
                      ),
                      loading: () =>
                          const Center(child: AppLoadingIndicator(size: 24)),
                      error: (error, __) => DesktopEmptyState(
                        icon: Icons.error_outline,
                        title: 'Could not load expenses',
                        message: error.toString(),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A compact "N expenses … total" pill in `primaryContainer` styling.
class _SummaryPill extends StatelessWidget {
  const _SummaryPill({super.key, required this.count, required this.total});

  final int count;
  final double total;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final style = theme.textTheme.labelLarge?.copyWith(
      color: scheme.primary,
      fontWeight: FontWeight.w600,
    );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: scheme.primaryContainer,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.summarize_outlined, size: 16, color: scheme.primary),
          const SizedBox(width: 8),
          Text('$count expenses', style: style),
          const SizedBox(width: 12),
          CurrencyText(amount: total, style: style),
        ],
      ),
    );
  }
}

/// An outlined from/to date chip that opens a [showDatePicker] dialog.
class _DateFilterButton extends StatelessWidget {
  const _DateFilterButton({
    super.key,
    required this.label,
    required this.value,
    required this.onPressed,
    required this.onCleared,
  });

  final String label;
  final DateTime? value;
  final VoidCallback onPressed;
  final VoidCallback onCleared;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final date = value;
    final text = date == null ? label : DateFormat(_dateFormat).format(date);

    return InputChip(
      avatar: const Icon(Icons.event_outlined, size: 18),
      label: Text(text),
      onPressed: onPressed,
      onDeleted: date == null ? null : onCleared,
      deleteIcon: const Icon(Icons.close, size: 16),
      backgroundColor: date == null
          ? null
          : theme.colorScheme.primaryContainer.withValues(alpha: 0.5),
      side: BorderSide(
        color: theme.colorScheme.outlineVariant.withValues(alpha: 0.6),
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    );
  }
}
