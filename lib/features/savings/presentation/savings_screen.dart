import 'package:budgetious/core/widgets/app_button.dart';
import 'package:budgetious/core/widgets/app_card.dart';
import 'package:budgetious/core/widgets/app_dialog.dart';
import 'package:budgetious/core/widgets/app_empty_state.dart';
import 'package:budgetious/core/widgets/app_loading_indicator.dart';
import 'package:budgetious/core/widgets/currency_text.dart';
import 'package:budgetious/features/budgets/domain/budget.dart';
import 'package:budgetious/features/budgets/presentation/providers.dart';
import 'package:budgetious/features/expenses/presentation/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/savings_pot.dart';
import 'providers.dart';
import 'widgets/move_leftover_sheet.dart';
import 'widgets/savings_pot_card.dart';
import 'widgets/savings_pot_form.dart';

/// Savings pots and the "move leftover" action for last month's unspent money.
class SavingsScreen extends ConsumerWidget {
  const SavingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pots = ref.watch(savingsPotsProvider);
    final leftover = ref.watch(availableLeftoverProvider).valueOrNull ?? 0;
    final budgets =
        ref.watch(budgetListProvider).valueOrNull ?? const <Budget>[];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Savings'),
      ),
      floatingActionButton: FloatingActionButton.extended(
        tooltip: 'Add pot',
        onPressed: () => _addPot(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Add pot'),
      ),
      body: SafeArea(
        child: pots.when(
          loading: () => const AppLoadingIndicator(fullScreen: true),
          error: (error, __) => AppEmptyState(
            title: 'Could not load savings',
            message: error.toString(),
            icon: Icons.error_outline,
          ),
          data: (items) => RefreshIndicator(
            onRefresh: () => _refresh(ref),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
              children: [
                _TotalCard(pots: items),
                const SizedBox(height: 16),
                _MoveLeftoverCard(
                  leftover: leftover,
                  onMove: () =>
                      _moveLeftover(context, ref, leftover, items, budgets),
                ),
                const SizedBox(height: 16),
                if (items.isEmpty)
                  const AppEmptyState(
                    title: 'No savings pots yet',
                    message: 'Add a pot to start setting money aside.',
                    icon: Icons.savings_outlined,
                  )
                else
                  for (final pot in items)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: SavingsPotCard(
                        pot: pot,
                        onAddMoney: () => _addMoney(context, ref, pot),
                        onDelete: () => _deletePot(context, ref, pot),
                      ),
                    ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _refresh(WidgetRef ref) async {
    ref.invalidate(savingsPotsProvider);
    ref.invalidate(availableLeftoverProvider);
    ref.invalidate(budgetListProvider);
    ref.invalidate(expenseListProvider);
  }

  Future<void> _addPot(BuildContext context, WidgetRef ref) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          bottom: MediaQuery.viewInsetsOf(sheetContext).bottom + 16,
        ),
        child: SingleChildScrollView(
          child: SavingsPotForm(
            onCancel: () => Navigator.of(sheetContext).pop(),
            onSubmit: (name, amount, icon, colorValue) async {
              await ref.read(savingsControllerProvider).create(
                    name: name,
                    amount: amount,
                    icon: icon,
                    colorValue: colorValue,
                  );
              if (sheetContext.mounted) {
                Navigator.of(sheetContext).pop();
              }
            },
          ),
        ),
      ),
    );
  }

  Future<void> _addMoney(
    BuildContext context,
    WidgetRef ref,
    SavingsPot pot,
  ) async {
    final controller = TextEditingController();
    final result = await showDialog<double>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Add money to "${pot.name}"'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            labelText: 'Amount',
            hintText: '0.00',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final parsed = double.tryParse(controller.text.trim());
              Navigator.of(dialogContext).pop(parsed);
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
    controller.dispose();

    if (result == null || result <= 0) {
      return;
    }
    await ref.read(savingsControllerProvider).addMoney(pot.id, result);
  }

  Future<void> _deletePot(
    BuildContext context,
    WidgetRef ref,
    SavingsPot pot,
  ) async {
    final confirmed = await AppDialog.confirm(
      context: context,
      title: 'Delete pot?',
      message: 'Delete "${pot.name}"? Its balance is removed from savings.',
      confirmLabel: 'Delete',
    );
    if (confirmed ?? false) {
      await ref.read(savingsControllerProvider).delete(pot.id);
    }
  }

  Future<void> _moveLeftover(
    BuildContext context,
    WidgetRef ref,
    double available,
    List<SavingsPot> pots,
    List<Budget> budgets,
  ) async {
    final monthlyBudgets =
        budgets.where((budget) => budget.type == BudgetType.monthly).toList();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          bottom: MediaQuery.viewInsetsOf(sheetContext).bottom + 16,
        ),
        child: MoveLeftoverSheet(
          available: available,
          pots: pots,
          budgets: monthlyBudgets,
        ),
      ),
    );
  }
}

class _TotalCard extends StatelessWidget {
  const _TotalCard({required this.pots});

  final List<SavingsPot> pots;

  @override
  Widget build(BuildContext context) {
    final total = pots.fold<double>(0, (sum, pot) => sum + pot.amount);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Total savings',
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
          ),
          const SizedBox(height: 4),
          CurrencyText(
            amount: total,
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
          ),
        ],
      ),
    );
  }
}

class _MoveLeftoverCard extends StatelessWidget {
  const _MoveLeftoverCard({required this.leftover, required this.onMove});

  final double leftover;
  final VoidCallback onMove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Available leftover', style: theme.textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(
            'Move accumulated unspent budget into pots or budgets.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: CurrencyText(
                  amount: leftover,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              AppButton(
                label: 'Move',
                icon: Icons.savings_outlined,
                variant: AppButtonVariant.secondary,
                onPressed: onMove,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
