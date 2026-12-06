import 'dart:async';
import 'dart:math' as math;

import 'package:budgetious/core/domain/category.dart';
import 'package:budgetious/core/domain/category_icons.dart';
import 'package:budgetious/core/widgets/currency_text.dart';
import 'package:budgetious/core/widgets/desktop/desktop_empty_state.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../domain/expense.dart';
import '../desktop_expense_column_widths.dart';
import '../providers.dart';
import 'expense_table.dart' show ExpenseSortColumn;

/// The desktop (Linux / Windows) expenses table: a sticky, sortable header with
/// user-resizable columns above a vertically scrolling row body, plus a pinned
/// actions column that never scrolls out of view.
///
/// Column widths come from [desktopExpenseColumnWidthsProvider] so a resize is
/// remembered across restarts; `Reset columns` in the toolbar restores them.
class DesktopExpenseTable extends ConsumerStatefulWidget {
  const DesktopExpenseTable({
    super.key,
    required this.expenses,
    required this.categoryLabels,
    this.budgetLabels = const {},
    this.hasSearchQuery = false,
    this.onRowTap,
    this.onRowDelete,
    this.onRowEdit,
    this.hasActiveFilters = false,
  });

  final List<Expense> expenses;
  final Map<String, String> categoryLabels;
  final Map<String, String> budgetLabels;
  final bool hasSearchQuery;
  final ValueChanged<Expense>? onRowTap;
  final ValueChanged<Expense>? onRowDelete;
  final ValueChanged<Expense>? onRowEdit;

  /// Whether any non-search filter is active, so the empty state can offer the
  /// matching "no matching expenses" wording.
  final bool hasActiveFilters;

  @override
  ConsumerState<DesktopExpenseTable> createState() =>
      _DesktopExpenseTableState();
}

class _DesktopExpenseTableState extends ConsumerState<DesktopExpenseTable> {
  static const String _dateFormat = 'MMM d, y';

  static const double _cellPadding = 12;
  static const double _headerRowHeight = 48;
  static const double _rowHeight = 52;
  static const double _actionsColumnWidth = 104;
  static const double _resizeHandleWidth = 8;

  /// Fraction of the surplus width handed to Title, and to Note.
  static const double _titleSurplusShare = 0.6;
  static const double _noteSurplusShare = 0.4;

  /// Height used when the table is placed in an unbounded vertical parent.
  static const double _fallbackHeight = 420;

  final ScrollController _verticalController = ScrollController();
  final ScrollController _horizontalController = ScrollController();

  ExpenseSortColumn _sortColumn = ExpenseSortColumn.date;
  bool _sortAscending = false;

  DesktopExpenseColumn? _hoveredResizeColumn;
  DesktopExpenseColumn? _draggingResizeColumn;
  double? _dragWidth;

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

  void _onResizeStart(DesktopExpenseColumn column, double startWidth) {
    setState(() {
      _draggingResizeColumn = column;
      _dragWidth = startWidth;
    });
  }

  void _onResizeUpdate(DesktopExpenseColumn column, double delta) {
    final base = _dragWidth ?? _displayedWidth(column);
    final next = base + delta;
    _dragWidth = next;
    unawaited(
      ref
          .read(desktopExpenseColumnWidthsProvider.notifier)
          .setWidth(column, next),
    );
  }

  void _onResizeEnd() {
    if (_draggingResizeColumn == null && _dragWidth == null) {
      return;
    }
    setState(() {
      _draggingResizeColumn = null;
      _dragWidth = null;
    });
  }

  void _onResizeReset(DesktopExpenseColumn column) {
    unawaited(
      ref.read(desktopExpenseColumnWidthsProvider.notifier).reset(column),
    );
  }

  double _displayedWidth(DesktopExpenseColumn column) {
    return ref.read(desktopExpenseColumnWidthsProvider)[column] ??
        column.defaultWidth;
  }

  @override
  Widget build(BuildContext context) {
    if (widget.expenses.isEmpty) {
      return _buildEmptyState();
    }

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dateFormatter = DateFormat(_dateFormat);
    final categories = _categoryIndex(ref);
    final hasActions = widget.onRowEdit != null || widget.onRowDelete != null;
    final expenses = _sortedExpenses();
    final storedWidths = ref.watch(desktopExpenseColumnWidthsProvider);

    return LayoutBuilder(
      builder: (context, constraints) {
        final actionsWidth = hasActions ? _actionsColumnWidth : 0.0;
        final available = constraints.hasBoundedWidth
            ? constraints.maxWidth
            : _defaultTableWidth;
        final availableForColumns = math.max(available - actionsWidth, 0.0);
        final widths = _resolveWidths(storedWidths, availableForColumns);
        final contentWidth = widths.values.fold<double>(
          0,
          (sum, width) => sum + width,
        );
        final hasHorizontalOverflow = contentWidth - availableForColumns > 0.5;

        final body = Scrollbar(
          controller: _verticalController,
          thumbVisibility: true,
          child: ListView.builder(
            controller: _verticalController,
            padding: EdgeInsets.zero,
            itemExtent: _rowHeight,
            itemCount: expenses.length,
            itemBuilder: (context, index) => _buildRow(
              theme: theme,
              widths: widths,
              expense: expenses[index],
              categories: categories,
              dateFormatter: dateFormatter,
            ),
          ),
        );

        final table = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildHeader(theme: theme, widths: widths),
            Divider(
              height: 1,
              thickness: 1,
              color: scheme.outlineVariant.withValues(alpha: 0.45),
            ),
            Expanded(child: body),
          ],
        );

        final scrolledTable = Scrollbar(
          controller: _horizontalController,
          thumbVisibility: hasHorizontalOverflow,
          scrollbarOrientation: ScrollbarOrientation.bottom,
          child: SingleChildScrollView(
            controller: _horizontalController,
            scrollDirection: Axis.horizontal,
            child: SizedBox(width: contentWidth, child: table),
          ),
        );

        final height = constraints.hasBoundedHeight
            ? constraints.maxHeight
            : _fallbackHeight;

        return SizedBox(
          height: height,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: scrolledTable),
              if (hasActions)
                SizedBox(
                  width: _actionsColumnWidth,
                  child: _buildActionsColumn(theme: theme, expenses: expenses),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildEmptyState() {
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

  /// Column widths for [availableForColumns]: the stored widths, plus the
  /// surplus split between Title (60%) and Note (40%) so the table fills its
  /// card on wide windows.
  Map<DesktopExpenseColumn, double> _resolveWidths(
    Map<DesktopExpenseColumn, double> stored,
    double availableForColumns,
  ) {
    final widths = <DesktopExpenseColumn, double>{
      for (final column in DesktopExpenseColumn.values)
        column: stored[column] ?? column.defaultWidth,
    };
    if (!availableForColumns.isFinite) {
      return widths;
    }
    final total = widths.values.fold<double>(0, (sum, width) => sum + width);
    final surplus = availableForColumns - total;
    if (surplus <= 0) {
      return widths;
    }
    widths[DesktopExpenseColumn.title] =
        widths[DesktopExpenseColumn.title]! + surplus * _titleSurplusShare;
    widths[DesktopExpenseColumn.note] =
        widths[DesktopExpenseColumn.note]! + surplus * _noteSurplusShare;
    return widths;
  }

  Widget _buildHeader({
    required ThemeData theme,
    required Map<DesktopExpenseColumn, double> widths,
  }) {
    final scheme = theme.colorScheme;
    final labelStyle = theme.textTheme.labelLarge?.copyWith(
      color: scheme.onSurfaceVariant,
      fontWeight: FontWeight.w600,
    );

    Widget cell({
      required String label,
      required DesktopExpenseColumn column,
      ExpenseSortColumn? sortColumn,
      bool alignEnd = false,
    }) {
      final active = sortColumn != null && _sortColumn == sortColumn;
      final content = Padding(
        padding: const EdgeInsets.symmetric(horizontal: _cellPadding),
        child: Row(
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
                padding: const EdgeInsetsDirectional.only(start: 4),
                child: Icon(
                  _sortAscending ? Icons.arrow_upward : Icons.arrow_downward,
                  size: 14,
                  color: scheme.primary,
                ),
              ),
          ],
        ),
      );

      return SizedBox(
        width: widths[column],
        child: Row(
          children: [
            Expanded(
              child: sortColumn == null
                  ? content
                  : InkWell(
                      key: ValueKey('expense-column-${sortColumn.name}'),
                      onTap: () => _onSort(sortColumn),
                      borderRadius: BorderRadius.circular(12),
                      child: content,
                    ),
            ),
            _buildResizeHandle(theme: theme, column: column),
          ],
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
            column: DesktopExpenseColumn.title,
            sortColumn: ExpenseSortColumn.title,
          ),
          cell(
            label: 'Category',
            column: DesktopExpenseColumn.category,
            sortColumn: ExpenseSortColumn.category,
          ),
          cell(
            label: 'Budget',
            column: DesktopExpenseColumn.budget,
            sortColumn: ExpenseSortColumn.budget,
          ),
          cell(
            label: 'Date',
            column: DesktopExpenseColumn.date,
            sortColumn: ExpenseSortColumn.date,
          ),
          cell(label: 'Note', column: DesktopExpenseColumn.note),
          cell(
            label: 'Amount',
            column: DesktopExpenseColumn.amount,
            sortColumn: ExpenseSortColumn.amount,
            alignEnd: true,
          ),
        ],
      ),
    );
  }

  /// The drag handle on a header cell's right border: drag to resize,
  /// double-click to restore the column's default width.
  Widget _buildResizeHandle({
    required ThemeData theme,
    required DesktopExpenseColumn column,
  }) {
    final scheme = theme.colorScheme;
    final active =
        _draggingResizeColumn == column || _hoveredResizeColumn == column;

    return MouseRegion(
      cursor: SystemMouseCursors.resizeColumn,
      onEnter: (_) => setState(() => _hoveredResizeColumn = column),
      onExit: (_) => setState(() {
        if (_hoveredResizeColumn == column) {
          _hoveredResizeColumn = null;
        }
      }),
      child: GestureDetector(
        key: ValueKey('expense-column-resize-${column.name}'),
        behavior: HitTestBehavior.opaque,
        // Track the pointer from the first pixel so the column follows it 1:1.
        dragStartBehavior: DragStartBehavior.down,
        onHorizontalDragStart: (_) =>
            _onResizeStart(column, _displayedWidth(column)),
        onHorizontalDragUpdate: (details) =>
            _onResizeUpdate(column, details.delta.dx),
        onHorizontalDragEnd: (_) => _onResizeEnd(),
        onHorizontalDragCancel: _onResizeEnd,
        onDoubleTap: () => _onResizeReset(column),
        child: SizedBox(
          width: _resizeHandleWidth,
          child: Center(
            child: Container(
              width: 1,
              height: double.infinity,
              margin: const EdgeInsets.symmetric(vertical: 8),
              color: active
                  ? scheme.primary
                  : scheme.outlineVariant.withValues(alpha: 0.45),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRow({
    required ThemeData theme,
    required Map<DesktopExpenseColumn, double> widths,
    required Expense expense,
    required Map<String, Category> categories,
    required DateFormat dateFormatter,
  }) {
    final scheme = theme.colorScheme;

    Widget cell(
      DesktopExpenseColumn column,
      Widget child, {
      bool alignEnd = false,
    }) {
      return SizedBox(
        width: widths[column],
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: _cellPadding),
          child: Align(
            alignment: alignEnd
                ? AlignmentDirectional.centerEnd
                : AlignmentDirectional.centerStart,
            child: child,
          ),
        ),
      );
    }

    return InkWell(
      key: ValueKey('expense-row-${expense.id}'),
      onTap: widget.onRowTap == null ? null : () => widget.onRowTap!(expense),
      hoverColor: scheme.primary.withValues(alpha: 0.06),
      child: Container(
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: scheme.outlineVariant.withValues(alpha: 0.25),
            ),
          ),
        ),
        child: Row(
          children: [
            cell(
              DesktopExpenseColumn.title,
              Text(
                expense.title?.isNotEmpty ?? false ? expense.title! : '—',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            cell(
              DesktopExpenseColumn.category,
              _DesktopCategoryCell(
                label: widget.categoryLabels[expense.categoryId] ?? '—',
                category: categories[expense.categoryId],
              ),
            ),
            cell(
              DesktopExpenseColumn.budget,
              Text(
                expense.budgetId == null
                    ? '—'
                    : widget.budgetLabels[expense.budgetId!] ?? '—',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            cell(
              DesktopExpenseColumn.date,
              Text(
                dateFormatter.format(expense.spentAt),
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            cell(
              DesktopExpenseColumn.note,
              Text(
                _singleLineNotePreview(expense.note),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            cell(
              DesktopExpenseColumn.amount,
              FittedBox(
                fit: BoxFit.scaleDown,
                child: CurrencyText(amount: expense.amount),
              ),
              alignEnd: true,
            ),
          ],
        ),
      ),
    );
  }

  /// The pinned actions column: a blank header cell above the Edit / Delete
  /// buttons, vertically synced with the row body so it never scrolls away.
  Widget _buildActionsColumn({
    required ThemeData theme,
    required List<Expense> expenses,
  }) {
    final scheme = theme.colorScheme;

    final actionRows = <Widget>[
      for (final expense in expenses)
        SizedBox(
          height: _rowHeight,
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
              const SizedBox(width: 4),
            ],
          ),
        ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          height: _headerRowHeight,
          color: scheme.surfaceContainerHighest.withValues(alpha: 0.45),
        ),
        Divider(
          height: 1,
          thickness: 1,
          color: scheme.outlineVariant.withValues(alpha: 0.45),
        ),
        Expanded(
          child: ClipRect(
            child: AnimatedBuilder(
              animation: _verticalController,
              builder: (context, child) {
                final offset = _verticalController.hasClients
                    ? _verticalController.offset
                    : 0.0;
                return Transform.translate(
                  offset: Offset(0, -offset),
                  child: child,
                );
              },
              child: OverflowBox(
                alignment: Alignment.topCenter,
                minHeight: 0,
                maxHeight: double.infinity,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: actionRows,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  List<Expense> _sortedExpenses() {
    final column = _sortColumn;
    final sorted = [...widget.expenses]..sort((a, b) {
        final result = _compare(a, b, column);
        return _sortAscending ? result : -result;
      });
    return sorted;
  }

  int _compare(Expense a, Expense b, ExpenseSortColumn column) {
    switch (column) {
      case ExpenseSortColumn.title:
        return _titleLabel(a)
            .toLowerCase()
            .compareTo(_titleLabel(b).toLowerCase());
      case ExpenseSortColumn.category:
        return _categoryLabel(a)
            .toLowerCase()
            .compareTo(_categoryLabel(b).toLowerCase());
      case ExpenseSortColumn.budget:
        return _budgetLabel(a)
            .toLowerCase()
            .compareTo(_budgetLabel(b).toLowerCase());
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

  static double get _defaultTableWidth => DesktopExpenseColumn.values
      .fold<double>(0, (sum, column) => sum + column.defaultWidth);

  static Map<String, Category> _categoryIndex(WidgetRef ref) {
    final categories = ref.watch(expenseCategoriesProvider).valueOrNull;
    if (categories == null) {
      return const {};
    }
    return {for (final category in categories) category.id: category};
  }
}

/// The colored category emblem plus its label, ellipsized to the column width.
class _DesktopCategoryCell extends StatelessWidget {
  const _DesktopCategoryCell({required this.label, this.category});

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

String _singleLineNotePreview(String? note) {
  final trimmed = note?.trim();
  if (trimmed == null || trimmed.isEmpty) {
    return '—';
  }
  final normalized = trimmed.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
  if (!normalized.contains('\n')) {
    return normalized;
  }
  final lines = normalized
      .split('\n')
      .map((line) => line.trimRight())
      .where((line) => line.trim().isNotEmpty)
      .toList();
  if (lines.isEmpty) {
    return '—';
  }
  if (lines.length == 1) {
    return lines.first;
  }
  return lines.first.endsWith('…') ? lines.first : '${lines.first}…';
}
