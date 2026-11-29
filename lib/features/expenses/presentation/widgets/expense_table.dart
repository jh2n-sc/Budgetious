import 'package:budgetious/core/widgets/app_empty_state.dart';
import 'package:budgetious/core/widgets/currency_text.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../domain/expense.dart';

class ExpenseTable extends StatelessWidget {
  const ExpenseTable({
    super.key,
    required this.expenses,
    required this.categoryLabels,
    this.budgetLabels = const {},
    this.onRowTap,
    this.onRowDelete,
  });

  final List<Expense> expenses;
  final Map<String, String> categoryLabels;
  final Map<String, String> budgetLabels;
  final ValueChanged<Expense>? onRowTap;
  final ValueChanged<Expense>? onRowDelete;

  static const _dateFormat = 'MMM d, y';

  @override
  Widget build(BuildContext context) {
    if (expenses.isEmpty) {
      return const AppEmptyState(
        title: 'No expenses',
        message: 'Add an expense to see it here.',
        icon: Icons.receipt_long_outlined,
      );
    }

    final dateFormatter = DateFormat(_dateFormat);
    final theme = Theme.of(context);

    return SingleChildScrollView(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          columnSpacing: 24,
          headingTextStyle: theme.textTheme.labelLarge?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
          columns: [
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
                onSelectChanged: onRowTap == null
                    ? null
                    : (_) => onRowTap!(expense),
                cells: [
                  DataCell(Text(categoryLabels[expense.categoryId] ?? '—')),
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
                    ),
                  ),
                  DataCell(CurrencyText(amount: expense.amount)),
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
}
