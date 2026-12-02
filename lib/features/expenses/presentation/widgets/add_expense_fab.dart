import 'package:budgetious/features/budgets/presentation/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/expense.dart';
import '../providers.dart';
import 'expense_form.dart';

/// Opens the add/edit expense sheet with the budgets and categories the
/// form needs. Returns once the sheet is closed.
Future<void> showAddExpenseSheet(
  BuildContext context,
  WidgetRef ref, {
  Expense? initial,
}) async {
  final budgetItems = await ref.read(budgetListProvider.future);
  if (!context.mounted) {
    return;
  }
  final categories = await ref.read(expenseCategoriesProvider.future);
  if (!context.mounted) {
    return;
  }
  if (initial == null && budgetItems.isEmpty && categories.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Create a budget or category before adding an expense.'),
      ),
    );
    return;
  }

  final budgets = {for (final b in budgetItems) b.id: b.name};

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
            budgetItems: budgetItems,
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
