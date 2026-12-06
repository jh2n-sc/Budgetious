import 'package:budgetious/core/platform/app_layout_mode.dart';
import 'package:budgetious/core/widgets/app_button.dart';
import 'package:budgetious/core/widgets/app_card.dart';
import 'package:budgetious/core/widgets/app_dialog.dart';
import 'package:budgetious/core/widgets/app_empty_state.dart';
import 'package:budgetious/core/widgets/app_loading_indicator.dart';
import 'package:budgetious/core/widgets/amount_prompt_form.dart';
import 'package:budgetious/core/widgets/currency_text.dart';
import 'package:budgetious/core/widgets/desktop/adaptive_modal.dart';
import 'package:budgetious/features/budgets/domain/budget.dart';
import 'package:budgetious/features/budgets/presentation/providers.dart';
import 'package:budgetious/features/expenses/presentation/providers.dart';
import 'package:budgetious/features/expenses/presentation/widgets/add_expense_fab.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../domain/savings_pot.dart';
import '../domain/savings_transaction.dart';
import 'desktop_savings_screen.dart';
import 'providers.dart';
import 'widgets/move_from_pot_form.dart';
import 'widgets/move_leftover_sheet.dart';
import 'widgets/savings_pot_card.dart';
import 'widgets/savings_pot_form.dart';

/// Savings pots and the "move leftover" action for last month's unspent money.
class SavingsScreen extends ConsumerWidget {
  const SavingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(appLayoutModeProvider).isDesktop) {
      return const DesktopSavingsScreen();
    }

    final pots = ref.watch(savingsPotsProvider);
    final leftover = ref.watch(availableLeftoverProvider).valueOrNull ?? 0;
    final budgets =
        ref.watch(budgetListProvider).valueOrNull ?? const <Budget>[];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Savings'),
        actions: [
          IconButton(
            tooltip: 'Transaction history',
            icon: const Icon(Icons.history),
            onPressed: () => _showHistory(context, ref),
          ),
        ],
      ),
      floatingActionButton: const AddExpenseFab(),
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
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
              children: [
                AppButton(
                  label: 'Add pot',
                  icon: Icons.add,
                  expanded: true,
                  onPressed: () => _addPot(context, ref),
                ),
                const SizedBox(height: 16),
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
                        onMoveOut: () =>
                            _moveFromPot(context, ref, pot, budgets),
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
    ref.invalidate(savingsTransactionsProvider);
    ref.invalidate(availableLeftoverProvider);
    ref.invalidate(budgetListProvider);
    ref.invalidate(expenseListProvider);
  }

  Future<void> _showHistory(BuildContext context, WidgetRef ref) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheetContext) =>
          const SizedBox(height: 480, child: SavingsHistorySheet()),
    );
  }

  Future<void> _addPot(BuildContext context, WidgetRef ref) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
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
      ),
    );
  }

  Future<void> _addMoney(
    BuildContext context,
    WidgetRef ref,
    SavingsPot pot,
  ) async {
    final amount = await showAmountPromptModal(
      context: context,
      title: 'Add money to "${pot.name}"',
      label: 'Amount',
      submitLabel: 'Add',
    );
    if (amount == null) {
      return;
    }
    await ref.read(savingsControllerProvider).addMoney(pot.id, amount);
  }

  Future<void> _moveFromPot(
    BuildContext context,
    WidgetRef ref,
    SavingsPot pot,
    List<Budget> budgets,
  ) async {
    final monthlyBudgets =
        budgets.where((budget) => budget.type == BudgetType.monthly).toList();
    await showAdaptiveFormModal<void>(
      context: context,
      builder: (modalContext) => MoveFromPotForm(
        pot: pot,
        budgets: monthlyBudgets,
        onCancel: () => Navigator.of(modalContext).pop(),
        onWithdraw: (amount, note) async {
          await ref
              .read(savingsControllerProvider)
              .withdraw(pot.id, amount, note: note);
          if (modalContext.mounted) {
            Navigator.of(modalContext).pop();
          }
        },
        onTransfer: (budget, amount) async {
          await ref.read(savingsControllerProvider).transferToBudget(
                potId: pot.id,
                budgetId: budget.id,
                amount: amount,
                budgetName: budget.name,
              );
          if (modalContext.mounted) {
            Navigator.of(modalContext).pop();
          }
        },
      ),
    );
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
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            0,
            16,
            MediaQuery.viewInsetsOf(sheetContext).bottom + 16,
          ),
          child: MoveLeftoverSheet(
            available: available,
            pots: pots,
            budgets: monthlyBudgets,
          ),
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
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final total = pots.fold<double>(0, (sum, pot) => sum + pot.amount);
    return AppCard(
      accent: scheme.primary,
      child: Row(
        children: [
          _IconBadge(
            icon: Icons.savings_outlined,
            background: scheme.primaryContainer,
            foreground: scheme.onPrimaryContainer,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Total savings',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 4),
                CurrencyText(
                  amount: total,
                  style: theme.textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: scheme.primary,
                  ),
                ),
              ],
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
    final scheme = theme.colorScheme;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _IconBadge(
                icon: Icons.auto_awesome_outlined,
                background: scheme.secondaryContainer,
                foreground: scheme.onSecondaryContainer,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Available leftover',
                  style: theme.textTheme.titleMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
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

class _IconBadge extends StatelessWidget {
  const _IconBadge({
    required this.icon,
    required this.background,
    required this.foreground,
  });

  final IconData icon;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(icon, size: 22, color: foreground),
    );
  }
}

/// Bottom sheet listing timestamped savings transactions, newest first.
class SavingsHistorySheet extends ConsumerWidget {
  const SavingsHistorySheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final transactions = ref.watch(savingsTransactionsProvider);
    final pots =
        ref.watch(savingsPotsProvider).valueOrNull ?? const <SavingsPot>[];
    final potNames = {for (final pot in pots) pot.id: pot.name};

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Savings history', style: theme.textTheme.titleMedium),
            const SizedBox(height: 12),
            Expanded(
              child: transactions.when(
                loading: () => const AppLoadingIndicator(),
                error: (error, __) => AppEmptyState(
                  title: 'Could not load history',
                  message: error.toString(),
                  icon: Icons.error_outline,
                ),
                data: (items) {
                  if (items.isEmpty) {
                    return const AppEmptyState(
                      title: 'No transactions yet',
                      message:
                          'Money you add to pots or move from leftover shows '
                          'up here.',
                      icon: Icons.history,
                    );
                  }
                  return ListView.builder(
                    itemCount: items.length,
                    itemBuilder: (context, index) {
                      final transaction = items[index];
                      return _TransactionTile(
                        transaction: transaction,
                        potName: potNames[transaction.potId] ?? 'Unknown pot',
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TransactionTile extends StatelessWidget {
  const _TransactionTile({required this.transaction, required this.potName});

  final SavingsTransaction transaction;
  final String potName;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final timestamp = DateFormat.yMMMd().add_jm().format(transaction.createdAt);

    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.savings_outlined),
      isThreeLine: true,
      title: Tooltip(
        message: potName,
        child: Text(potName, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (transaction.note.isNotEmpty)
            Tooltip(
              message: transaction.note,
              child: Text(
                transaction.note,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          Text(timestamp, maxLines: 1, overflow: TextOverflow.ellipsis),
        ],
      ),
      trailing: CurrencyText(
        amount: transaction.amount,
        style: theme.textTheme.titleSmall?.copyWith(
          fontWeight: FontWeight.w600,
          color: transaction.amount < 0 ? theme.colorScheme.error : null,
        ),
      ),
    );
  }
}
