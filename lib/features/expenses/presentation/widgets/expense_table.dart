import 'dart:math' as math;

import 'package:budgetious/core/domain/category.dart';
import 'package:budgetious/core/domain/category_icons.dart';
import 'package:budgetious/core/widgets/app_empty_state.dart';
import 'package:budgetious/core/widgets/currency_text.dart';
import 'package:budgetious/core/widgets/desktop/desktop_empty_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../domain/expense.dart';
import '../providers.dart';

/// The columns of [ExpenseTable] the user can sort by.
enum ExpenseSortColumn { title, category, budget, date, amount }

/// A web-app style expenses table with a sticky, sortable header bar and a
/// scrollable row body.
///
/// Mobile keeps the plain table order it always had (no sorting until the user
/// taps a column header); the desktop workspace starts on the newest-first
/// date order the providers already produce, matching `DESKTOP.md` section 4.
class ExpenseTable extends ConsumerStatefulWidget {
  const ExpenseTable({
    super.key,
    required this.expenses,
    required this.categoryLabels,
    this.budgetLabels = const {},
    this.hasSearchQuery = false,
    this.onRowTap,
    this.onRowDelete,
    this.onRowEdit,
    this.useDesktopEmptyState = false,
    this.hasActiveFilters = false,
  });

  final List<Expense> expenses;
  final Map<String, String> categoryLabels;
  final Map<String, String> budgetLabels;
  final bool hasSearchQuery;
  final ValueChanged<Expense>? onRowTap;
  final ValueChanged<Expense>? onRowDelete;
  final ValueChanged<Expense>? onRowEdit;

  /// Renders [DesktopEmptyState] instead of [AppEmptyState] when empty.
  final bool useDesktopEmptyState;

  /// Whether any non-search filter is active, so the desktop empty state can
  /// offer the matching "no matching expenses" wording.
  final bool hasActiveFilters;

  @override
  ConsumerState<ExpenseTable> createState() => _ExpenseTableState();
}

class _ExpenseTableState extends ConsumerState<ExpenseTable> {
  static const _dateFormat = 'MMM d, y';

  static const double _columnSpacing = 20;
  static const double _cellPadding = 8;
  static const double _headerRowHeight = 48;
  static const double _actionsColumnWidth = 104;

  /// Keeps the seven desktop columns legible at the 840px minimum window width
  /// by scrolling horizontally instead of squeezing the cells.
  static const double _minTableWidth = 840;

  /// Flex weights of Title, Category, Budget, Date, Note and Amount.
  static const List<double> _flexWeights = <double>[24, 17, 14, 15, 19, 13];

  static const Map<ExpenseSortColumn, int> _sortIndexes =
      <ExpenseSortColumn, int>{
    ExpenseSortColumn.title: 0,
    ExpenseSortColumn.category: 1,
    ExpenseSortColumn.budget: 2,
    ExpenseSortColumn.date: 3,
    ExpenseSortColumn.amount: 5,
  };

  final ScrollController _verticalController = ScrollController();
  final ScrollController _horizontalController = ScrollController();

  ExpenseSortColumn? _sortColumn;
  bool _sortAscending = false;

  @override
  void initState() {
    super.initState();
    if (widget.useDesktopEmptyState) {
      // The providers already deliver newest-first rows, so the desktop table
      // opens on the same Date-descending order with the header arrow shown.
      _sortColumn = ExpenseSortColumn.date;
    }
  }

  @override
  void dispose() {
    _verticalController.dispose();
    _horizontalController.dispose();
    super.dispose();
  }

  void _onSort(ExpenseSortColumn column) {
    setState(() {
      if (_sortColumn == column) {
        _sortAscending = !_sortAscending;
      } else {
        _sortColumn = column;
        _sortAscending = true;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (widget.expenses.isEmpty) {
      return _buildEmptyState();
    }

    final theme = Theme.of(context);
    final dateFormatter = DateFormat(_dateFormat);
    final categories = _categoryIndex(ref);
    final hasActions = widget.onRowEdit != null || widget.onRowDelete != null;
    final expenses = _sortedExpenses();

    return LayoutBuilder(
      builder: (context, constraints) {
        final availableWidth =
            constraints.hasBoundedWidth ? constraints.maxWidth : _minTableWidth;
        final tableWidth = math.max(availableWidth, _minTableWidth);
        final widths = _columnWidths(tableWidth, hasActions: hasActions);
        final hasBoundedHeight = constraints.hasBoundedHeight;

        final body = Scrollbar(
          controller: _verticalController,
          thumbVisibility: true,
          child: SingleChildScrollView(
            controller: _verticalController,
            child: _buildRows(
              theme: theme,
              widths: widths,
              expenses: expenses,
              categories: categories,
              dateFormatter: dateFormatter,
              hasActions: hasActions,
            ),
          ),
        );

        final column = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: hasBoundedHeight ? MainAxisSize.max : MainAxisSize.min,
          children: [
            _buildHeader(theme: theme, widths: widths, hasActions: hasActions),
            Divider(
              height: 1,
              thickness: 1,
              color: theme.colorScheme.outlineVariant.withValues(alpha: 0.4),
            ),
            if (hasBoundedHeight) Expanded(child: body) else body,
          ],
        );

        return Scrollbar(
          controller: _horizontalController,
          notificationPredicate: (notification) => notification.depth == 0,
          child: SingleChildScrollView(
            controller: _horizontalController,
            scrollDirection: Axis.horizontal,
            child: SizedBox(width: tableWidth, child: column),
          ),
        );
      },
    );
  }

  Widget _buildEmptyState() {
    if (!widget.useDesktopEmptyState) {
      if (widget.hasSearchQuery) {
        return const AppEmptyState(
          title: 'No matching expenses',
          message: 'Try a different search or clear your filters.',
          icon: Icons.search_off_outlined,
        );
      }
      return const AppEmptyState(
        title: 'No expenses',
        message: 'Add an expense to see it here.',
        icon: Icons.receipt_long_outlined,
      );
    }

    if (widget.hasSearchQuery || widget.hasActiveFilters) {
      return const DesktopEmptyState(
        icon: Icons.search_off_outlined,
        title: 'No matching expenses',
        message: 'Try a different search or clear your filters.',
      );
    }
    return const DesktopEmptyState(
      icon: Icons.receipt_long_outlined,
      title: 'No expenses yet',
      message: 'Click Add expense or press Ctrl+N to record your first '
          'expense.',
    );
  }

  List<Expense> _sortedExpenses() {
    final column = _sortColumn;
    if (column == null) {
      return widget.expenses;
    }
    final sorted = [...widget.expenses]..sort((a, b) {
        final result = _compare(a, b, column);
        return _sortAscending ? result : -result;
      });
    return sorted;
  }

  int _compare(Expense a, Expense b, ExpenseSortColumn column) {
    switch (column) {
      case ExpenseSortColumn.title:
        return _titleLabel(a).toLowerCase().compareTo(
              _titleLabel(b).toLowerCase(),
            );
      case ExpenseSortColumn.category:
        return _categoryLabel(a).toLowerCase().compareTo(
              _categoryLabel(b).toLowerCase(),
            );
      case ExpenseSortColumn.budget:
        return _budgetLabel(a).toLowerCase().compareTo(
              _budgetLabel(b).toLowerCase(),
            );
      case ExpenseSortColumn.date:
        final byDate = a.spentAt.compareTo(b.spentAt);
        if (byDate != 0) {
          return byDate;
        }
        return a.createdAt.compareTo(b.createdAt);
      case ExpenseSortColumn.amount:
        return a.amount.compareTo(b.amount);
    }
  }

  String _titleLabel(Expense expense) => expense.title ?? '';

  String _categoryLabel(Expense expense) =>
      widget.categoryLabels[expense.categoryId] ?? '';

  String _budgetLabel(Expense expense) {
    final budgetId = expense.budgetId;
    return budgetId == null ? '' : widget.budgetLabels[budgetId] ?? '';
  }

  /// Column widths for the given table width: six weighted columns, plus a
  /// fixed-width trailing actions column when row actions are available.
  List<double> _columnWidths(double tableWidth, {required bool hasActions}) {
    final columnCount = _flexWeights.length + (hasActions ? 1 : 0);
    final reserved = _columnSpacing * (columnCount - 1) +
        (hasActions ? _actionsColumnWidth : 0);
    final flexibleWidth = math.max(tableWidth - reserved, 0.0);
    final totalFlex =
        _flexWeights.fold<double>(0, (sum, weight) => sum + weight);

    return [
      for (final weight in _flexWeights) flexibleWidth * weight / totalFlex,
      if (hasActions) _actionsColumnWidth,
    ];
  }

  Widget _buildHeader({
    required ThemeData theme,
    required List<double> widths,
    required bool hasActions,
  }) {
    final scheme = theme.colorScheme;
    final labelStyle = theme.textTheme.labelLarge?.copyWith(
      color: scheme.onSurfaceVariant,
      fontWeight: FontWeight.w600,
    );

    Widget cell({
      required String label,
      required double width,
      ExpenseSortColumn? column,
      bool alignEnd = false,
    }) {
      final active = column != null && _sortColumn == column;
      final content = Row(
        mainAxisAlignment:
            alignEnd ? MainAxisAlignment.end : MainAxisAlignment.start,
        children: [
          Flexible(
            child: Text(
              label,
              style: labelStyle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (active)
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: Icon(
                _sortAscending ? Icons.arrow_upward : Icons.arrow_downward,
                size: 14,
                color: scheme.primary,
              ),
            ),
        ],
      );

      final padded = Padding(
        padding: const EdgeInsets.symmetric(horizontal: _cellPadding),
        child: content,
      );

      return SizedBox(
        width: width,
        child: column == null
            ? padded
            : InkWell(
                key: ValueKey('expense-column-${column.name}'),
                onTap: () => _onSort(column),
                borderRadius: BorderRadius.circular(8),
                child: padded,
              ),
      );
    }

    return Container(
      height: _headerRowHeight,
      color: scheme.surfaceContainerHighest.withValues(alpha: 0.45),
      child: Row(
        children: [
          cell(
            label: 'Title',
            width: widths[0],
            column: ExpenseSortColumn.title,
          ),
          const SizedBox(width: _columnSpacing),
          cell(
            label: 'Category',
            width: widths[1],
            column: ExpenseSortColumn.category,
          ),
          const SizedBox(width: _columnSpacing),
          cell(
            label: 'Budget',
            width: widths[2],
            column: ExpenseSortColumn.budget,
          ),
          const SizedBox(width: _columnSpacing),
          cell(
            label: 'Date',
            width: widths[3],
            column: ExpenseSortColumn.date,
          ),
          const SizedBox(width: _columnSpacing),
          cell(label: 'Note', width: widths[4]),
          const SizedBox(width: _columnSpacing),
          cell(
            label: 'Amount',
            width: widths[5],
            column: ExpenseSortColumn.amount,
            alignEnd: true,
          ),
          if (hasActions) ...const [
            SizedBox(width: _columnSpacing),
            SizedBox(width: _actionsColumnWidth),
          ],
        ],
      ),
    );
  }

  Widget _buildRows({
    required ThemeData theme,
    required List<double> widths,
    required List<Expense> expenses,
    required Map<String, Category> categories,
    required DateFormat dateFormatter,
    required bool hasActions,
  }) {
    final scheme = theme.colorScheme;
    final sortIndex = _sortColumn == null ? null : _sortIndexes[_sortColumn];

    Widget cellContent(int index, Widget child, {bool alignEnd = false}) {
      return SizedBox(
        width: widths[index],
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: _cellPadding),
          child: alignEnd
              ? Align(alignment: Alignment.centerRight, child: child)
              : Align(alignment: Alignment.centerLeft, child: child),
        ),
      );
    }

    return DataTable(
      columnSpacing: _columnSpacing,
      horizontalMargin: 0,
      headingRowHeight: 0,
      showCheckboxColumn: false,
      sortColumnIndex: sortIndex,
      sortAscending: _sortAscending,
      columns: [
        for (var index = 0; index < widths.length; index++)
          DataColumn(
            label: SizedBox(width: widths[index], child: const SizedBox()),
          ),
      ],
      rows: [
        for (final expense in expenses)
          DataRow(
            key: ValueKey('expense-row-${expense.id}'),
            color: WidgetStateProperty.resolveWith<Color?>((states) {
              if (states.contains(WidgetState.hovered) ||
                  states.contains(WidgetState.focused)) {
                return scheme.primary.withValues(alpha: 0.06);
              }
              return null;
            }),
            onSelectChanged: widget.onRowTap == null
                ? null
                : (_) => widget.onRowTap!(expense),
            cells: [
              DataCell(
                KeyedSubtree(
                  key: ValueKey('expense-row-${expense.id}'),
                  child: cellContent(
                    0,
                    Text(
                      expense.title?.isNotEmpty ?? false ? expense.title! : '—',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ),
              DataCell(
                cellContent(
                  1,
                  _CategoryCell(
                    label: widget.categoryLabels[expense.categoryId] ?? '—',
                    category: categories[expense.categoryId],
                  ),
                ),
              ),
              DataCell(
                cellContent(
                  2,
                  Text(
                    expense.budgetId == null
                        ? '—'
                        : widget.budgetLabels[expense.budgetId!] ?? '—',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              DataCell(
                cellContent(3, Text(dateFormatter.format(expense.spentAt))),
              ),
              DataCell(
                cellContent(
                  4,
                  Text(
                    expense.note?.isNotEmpty ?? false ? expense.note! : '—',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              DataCell(
                cellContent(
                  5,
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: CurrencyText(amount: expense.amount),
                  ),
                  alignEnd: true,
                ),
              ),
              if (hasActions)
                DataCell(
                  SizedBox(
                    width: _actionsColumnWidth,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        if (widget.onRowEdit != null)
                          IconButton(
                            tooltip: 'Edit expense',
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(Icons.edit_outlined, size: 20),
                            onPressed: () => widget.onRowEdit!(expense),
                          ),
                        if (widget.onRowDelete != null)
                          IconButton(
                            tooltip: 'Delete expense',
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(Icons.delete_outline, size: 20),
                            onPressed: () => widget.onRowDelete!(expense),
                          ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
      ],
    );
  }

  static Map<String, Category> _categoryIndex(WidgetRef ref) {
    final categories = ref.watch(expenseCategoriesProvider).valueOrNull;
    if (categories == null) {
      return const {};
    }
    return {for (final category in categories) category.id: category};
  }
}

class _CategoryCell extends StatelessWidget {
  const _CategoryCell({required this.label, this.category});

  final String label;
  final Category? category;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = category == null
        ? theme.colorScheme.onSurfaceVariant
        : CategoryIcons.colorFor(category!.colorValue);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          category == null
              ? Icons.category_outlined
              : CategoryIcons.iconFor(category!.icon),
          size: 18,
          color: color,
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
      ],
    );
  }
}
