import 'package:budgetious/features/savings/domain/savings_pot.dart';
import 'package:budgetious/features/savings/presentation/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/expense.dart';
import '../providers.dart';
import 'expense_form.dart';

/// Opens the add/edit expense sheet with the categories, budget labels, and
/// savings pots the form needs. Returns once the sheet is closed.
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

  var savingsPots = const <SavingsPot>[];
  if (initial == null) {
    try {
      savingsPots = await ref.read(savingsPotsProvider.future);
    } catch (_) {
      savingsPots = const <SavingsPot>[];
    }
    if (!context.mounted) {
      return;
    }
  }

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    // Inset the whole sheet (surface + drag handle) below the phone's status
    // bar / notch. Wrapping only the builder content in a SafeArea is not
    // enough: the BottomSheet surface and its drag handle are painted above it.
    useSafeArea: true,
    showDragHandle: true,
    builder: (sheetContext) => SafeArea(
      // The top inset is already applied by `useSafeArea: true`.
      top: false,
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
            savingsPots: savingsPots,
            onCancel: () => Navigator.of(sheetContext).pop(),
            onSubmit: (_) {},
            onSubmitWithSavings: (expense, savingsPotId) async {
              await ref.read(expenseControllerProvider).save(expense);
              if (savingsPotId != null) {
                await ref.read(savingsControllerProvider).withdraw(
                      savingsPotId,
                      expense.amount,
                      note: expense.title ?? expense.note ?? 'Expense',
                    );
              }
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
