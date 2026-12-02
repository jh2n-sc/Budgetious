import 'package:budgetious/core/domain/category.dart';
import 'package:budgetious/core/domain/category_icons.dart';
import 'package:budgetious/core/widgets/app_list_tile.dart';
import 'package:budgetious/core/widgets/currency_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../domain/expense.dart';
import '../providers.dart';

/// Distance from a row card's trailing edge to the right edge of its amount:
/// the tile's content padding plus the delete action and the gap before it.
///
/// Summary cards above the list reserve the same width so every amount lines
/// up in one column.
const double expenseAmountColumnInset = 80;

class ExpenseListItem extends ConsumerWidget {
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
  Widget build(BuildContext context, WidgetRef ref) {
    final date = DateFormat.yMMMd().format(expense.spentAt);
    final subtitleParts = <String>[
      date,
      if (budgetLabel != null && budgetLabel!.isNotEmpty) budgetLabel!,
      if (expense.note != null && expense.note!.isNotEmpty) expense.note!,
    ];

    final category = _findCategory(ref, expense.categoryId);
    final scheme = Theme.of(context).colorScheme;
    final background = category == null
        ? scheme.primaryContainer
        : CategoryIcons.colorFor(category.colorValue);
    final foreground = category == null
        ? scheme.onPrimaryContainer
        : CategoryIcons.onColor(background);

    return AppListTile(
      title: categoryLabel,
      subtitle: subtitleParts.join(' • '),
      leading: CircleAvatar(
        radius: 20,
        backgroundColor: background,
        child: Icon(
          category == null
              ? Icons.receipt_long_outlined
              : CategoryIcons.iconFor(category.icon),
          size: 20,
          color: foreground,
        ),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: CurrencyText(amount: expense.amount),
            ),
          ),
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

  static Category? _findCategory(WidgetRef ref, String categoryId) {
    final categories = ref.watch(expenseCategoriesProvider).valueOrNull;
    if (categories == null) {
      return null;
    }
    for (final category in categories) {
      if (category.id == categoryId) {
        return category;
      }
    }
    return null;
  }
}
