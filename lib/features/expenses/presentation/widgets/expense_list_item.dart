import 'package:budgetious/core/widgets/app_list_tile.dart';
import 'package:budgetious/core/widgets/currency_text.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../domain/expense.dart';

class ExpenseListItem extends StatelessWidget {
  const ExpenseListItem({
    super.key,
    required this.expense,
    required this.categoryLabel,
    this.budgetLabel,
    this.onTap,
    this.onDelete,
  });

  final Expense expense;
  final String categoryLabel;
  final String? budgetLabel;
  final VoidCallback? onTap;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final date = DateFormat.yMMMd().format(expense.spentAt);
    final subtitleParts = <String>[
      date,
      if (budgetLabel != null && budgetLabel!.isNotEmpty) budgetLabel!,
      if (expense.note != null && expense.note!.isNotEmpty) expense.note!,
    ];

    return AppListTile(
      title: categoryLabel,
      subtitle: subtitleParts.join(' • '),
      leading: const Icon(Icons.receipt_long_outlined),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          CurrencyText(amount: expense.amount),
          if (onDelete != null) ...[
            const SizedBox(width: 8),
            IconButton(
              tooltip: 'Delete expense',
              icon: const Icon(Icons.delete_outline),
              onPressed: onDelete,
            ),
          ],
        ],
      ),
      onTap: onTap,
    );
  }
}
