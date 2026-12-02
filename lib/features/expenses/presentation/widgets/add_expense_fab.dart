import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/expense.dart';
import '../providers.dart';
import 'expense_form.dart';

/// Opens the add/edit expense sheet with the categories and budget labels the
/// form needs. Returns once the sheet is closed.
Future<void> showAddExpenseSheet(
  BuildContext context,
  WidgetRef ref, {
  Expense? initial,
}) async {
  final categories = await ref.read(expenseCategoriesProvider.future);
  if (!context.mounted) {
    return;
  }
  if (initial == null && categories.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Create a category before adding an expense.'),
      ),
    );
    return;
  }

  final budgets = await ref.read(expenseBudgetLabelsProvider.future);
  if (!context.mounted) {
    return;
  }

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheetContext) => SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          0,
          16,
          MediaQuery.viewInsetsOf(sheetContext).bottom + 16,
        ),
        child: SingleChildScrollView(
          child: ExpenseForm(
            initial: initial,
            categories: categories,
            budgets: budgets,
            onCancel: () => Navigator.of(sheetContext).pop(),
            onSubmit: (expense) async {
              await ref.read(expenseControllerProvider).save(expense);
              if (sheetContext.mounted) {
                Navigator.of(sheetContext).pop();
              }
            },
          ),
        ),
      ),
    ),
  );
}

/// The global add-expense button, mounted on every screen but Settings.
class AddExpenseFab extends ConsumerWidget {
  const AddExpenseFab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return FloatingActionButton(
      tooltip: 'Add expense',
      shape: const CircleBorder(),
      onPressed: () => showAddExpenseSheet(context, ref),
      child: const Icon(Icons.add),
    );
  }
}
