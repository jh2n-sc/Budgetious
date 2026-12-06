import 'package:budgetious/core/widgets/desktop/adaptive_modal.dart';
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
  final (categories, budgets, savingsPots) = await (
    ref.read(expenseCategoriesProvider.future),
    ref.read(expenseBudgetLabelsProvider.future),
    initial == null
        ? _readSavingsPots(ref)
        : Future.value(const <SavingsPot>[]),
  ).wait;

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

  // Mobile keeps the scroll-controlled bottom sheet; desktop opens a centered
  // dialog (`Esc` dismisses it) so the form reads like a web-app modal.
  await showAdaptiveFormModal<void>(
    context: context,
    builder: (sheetContext) => ExpenseForm(
      initial: initial,
      categories: categories,
      budgets: budgets,
      savingsPots: savingsPots,
      onCancel: () => Navigator.of(sheetContext).pop(),
      onSubmit: (expense, savingsPotId) async {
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
  );
}

/// Savings are optional on the expense form, so a failed read must not block it.
Future<List<SavingsPot>> _readSavingsPots(WidgetRef ref) async {
  try {
    return await ref.read(savingsPotsProvider.future);
  } catch (_) {
    return const <SavingsPot>[];
  }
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
