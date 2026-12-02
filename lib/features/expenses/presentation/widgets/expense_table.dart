import 'package:budgetious/core/domain/category.dart';
import 'package:budgetious/core/domain/category_icons.dart';
import 'package:budgetious/core/widgets/app_empty_state.dart';
import 'package:budgetious/core/widgets/currency_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../domain/expense.dart';
import '../providers.dart';

class ExpenseTable extends ConsumerWidget {
  const ExpenseTable({
    super.key,
    required this.expenses,
    required this.categoryLabels,
    this.budgetLabels = const {},
    this.hasSearchQuery = false,
    this.onRowTap,
    this.onRowDelete,
  });

  final List<Expense> expenses;
  final Map<String, String> categoryLabels;
  final Map<String, String> budgetLabels;
  final bool hasSearchQuery;
  final ValueChanged<Expense>? onRowTap;
  final ValueChanged<Expense>? onRowDelete;

  static const _dateFormat = 'MMM d, y';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (expenses.isEmpty) {
      if (hasSearchQuery) {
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

    final dateFormatter = DateFormat(_dateFormat);
    final theme = Theme.of(context);
    final categories = _categoryIndex(ref);

    return SingleChildScrollView(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          columnSpacing: 24,
          headingTextStyle: theme.textTheme.labelLarge?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
          columns: [
            const DataColumn(label: Text('Title')),
            const DataColumn(label: Text('Category')),
            const DataColumn(label: Text('Budget')),
            const DataColumn(label: Text('Date')),
            const DataColumn(label: Text('Note')),
            const DataColumn(label: Text('Amount'), numeric: true),
            if (onRowDelete != null) const DataColumn(label: Text('')),
          ],
          rows: [
            for (final expense in expenses)
              DataRow(
                onSelectChanged:
                    onRowTap == null ? null : (_) => onRowTap!(expense),
                cells: [
                  DataCell(
                    Text(
                      expense.title?.isNotEmpty ?? false ? expense.title! : '—',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  DataCell(
                    _CategoryCell(
                      label: categoryLabels[expense.categoryId] ?? '—',
                      category: categories[expense.categoryId],
                    ),
                  ),
                  DataCell(
                    Text(
                      expense.budgetId == null
                          ? '—'
                          : budgetLabels[expense.budgetId!] ?? '—',
                    ),
                  ),
                  DataCell(Text(dateFormatter.format(expense.spentAt))),
                  DataCell(
                    Text(
                      expense.note?.isNotEmpty ?? false ? expense.note! : '—',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  DataCell(
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: CurrencyText(amount: expense.amount),
                    ),
                  ),
                  if (onRowDelete != null)
                    DataCell(
                      IconButton(
                        tooltip: 'Delete expense',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => onRowDelete!(expense),
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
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
        Text(label),
      ],
    );
  }
}
