import 'package:budgetious/core/platform/app_layout_mode.dart';
import 'package:budgetious/core/widgets/app_button.dart';
import 'package:budgetious/core/widgets/app_card.dart';
import 'package:budgetious/core/widgets/app_dialog.dart';
import 'package:budgetious/core/widgets/app_empty_state.dart';
import 'package:budgetious/core/widgets/app_loading_indicator.dart';
import 'package:budgetious/core/widgets/app_text_field.dart';
import 'package:budgetious/core/widgets/currency_text.dart';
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
    final amount = await _showAmountSheet(
      context,
      title: 'Add money to "${pot.name}"',
      label: 'Amount',
      submitLabel: 'Add',
    );
    if (amount == null || amount <= 0) {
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
            child: _MoveFromPotSheet(
              pot: pot,
              budgets: monthlyBudgets,
              onCancel: () => Navigator.of(sheetContext).pop(),
              onWithdraw: (amount, note) async {
                await ref
                    .read(savingsControllerProvider)
                    .withdraw(pot.id, amount, note: note);
                if (sheetContext.mounted) {
                  Navigator.of(sheetContext).pop();
                }
              },
              onTransfer: (budget, amount) async {
                await ref.read(savingsControllerProvider).transferToBudget(
                      potId: pot.id,
                      budgetId: budget.id,
                      amount: amount,
                      budgetName: budget.name,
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

  /// Smooth, borderless bottom-sheet prompt for a single amount.
  Future<double?> _showAmountSheet(
    BuildContext context, {
    required String title,
    required String label,
    required String submitLabel,
  }) {
    return showModalBottomSheet<double>(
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
          child: _AmountSheet(
            title: title,
            label: label,
            submitLabel: submitLabel,
            onCancel: () => Navigator.of(sheetContext).pop(),
            onSubmit: (amount) => Navigator.of(sheetContext).pop(amount),
          ),
        ),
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
      title: Text(potName, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        transaction.note.isEmpty
            ? timestamp
            : '${transaction.note} · $timestamp',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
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

/// Borderless amount prompt used by "add money" on a savings pot.
class _AmountSheet extends StatefulWidget {
  const _AmountSheet({
    required this.title,
    required this.label,
    required this.submitLabel,
    required this.onCancel,
    required this.onSubmit,
  });

  final String title;
  final String label;
  final String submitLabel;
  final VoidCallback? onCancel;
  final ValueChanged<double> onSubmit;

  @override
  State<_AmountSheet> createState() => _AmountSheetState();
}

class _AmountSheetState extends State<_AmountSheet> {
  final _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final parsed = double.tryParse(_controller.text.trim());
    if (parsed == null) {
      setState(() => _error = 'Enter a valid amount.');
      return;
    }
    widget.onSubmit(parsed);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(widget.title, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 16),
        AppTextField(
          label: widget.label,
          controller: _controller,
          hintText: '0.00',
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          errorText: _error,
          onChanged: (_) {
            if (_error != null) {
              setState(() => _error = null);
            }
          },
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(
              child: AppButton(
                label: 'Cancel',
                variant: AppButtonVariant.tertiary,
                expanded: true,
                onPressed: widget.onCancel,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: AppButton(
                label: widget.submitLabel,
                expanded: true,
                onPressed: _submit,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Borderless sheet for deducting from a savings pot or transferring to a budget.
class _MoveFromPotSheet extends StatefulWidget {
  const _MoveFromPotSheet({
    required this.pot,
    required this.budgets,
    required this.onCancel,
    required this.onWithdraw,
    required this.onTransfer,
  });

  final SavingsPot pot;
  final List<Budget> budgets;
  final VoidCallback onCancel;
  final Future<void> Function(double amount, String note) onWithdraw;
  final Future<void> Function(Budget budget, double amount) onTransfer;

  @override
  State<_MoveFromPotSheet> createState() => _MoveFromPotSheetState();
}

class _MoveFromPotSheetState extends State<_MoveFromPotSheet> {
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();
  bool _transferToBudget = false;
  String? _selectedBudgetId;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    if (widget.budgets.isNotEmpty) {
      _selectedBudgetId = widget.budgets.first.id;
    }
  }

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Budget? get _selectedBudget {
    for (final budget in widget.budgets) {
      if (budget.id == _selectedBudgetId) {
        return budget;
      }
    }
    return null;
  }

  Future<void> _submit() async {
    if (_busy) {
      return;
    }
    final amount = double.tryParse(_amountController.text.trim());
    if (amount == null || amount <= 0) {
      setState(() => _error = 'Enter an amount greater than zero.');
      return;
    }
    if (amount > widget.pot.amount) {
      setState(() => _error = 'Amount exceeds pot balance.');
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      if (_transferToBudget) {
        final target = _selectedBudget;
        if (target == null) {
          setState(() => _busy = false);
          return;
        }
        await widget.onTransfer(target, amount);
      } else {
        final note = _noteController.text.trim();
        await widget.onWithdraw(
          amount,
          note.isEmpty ? 'Withdrawal' : note,
        );
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = error.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasBudgets = widget.budgets.isNotEmpty;
    final canSubmit = !_busy && (!_transferToBudget || hasBudgets);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Move money from "${widget.pot.name}"',
          style: theme.textTheme.titleMedium,
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Text('Available: ', style: theme.textTheme.bodyMedium),
            CurrencyText(
              amount: widget.pot.amount,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment<bool>(
              value: false,
              icon: Icon(Icons.remove_circle_outline, size: 18),
              label: Text('Deduct'),
            ),
            ButtonSegment<bool>(
              value: true,
              icon: Icon(Icons.account_balance_wallet_outlined, size: 18),
              label: Text('To budget'),
            ),
          ],
          selected: {_transferToBudget},
          onSelectionChanged: _busy
              ? null
              : (selection) => setState(() {
                    _transferToBudget = selection.first;
                    _error = null;
                  }),
        ),
        const SizedBox(height: 16),
        AppTextField(
          label: 'Amount',
          controller: _amountController,
          hintText: '0.00',
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          errorText: _error,
          onChanged: (_) {
            if (_error != null) {
              setState(() => _error = null);
            }
          },
        ),
        const SizedBox(height: 12),
        if (_transferToBudget)
          hasBudgets
              ? DropdownButtonFormField<String>(
                  value: _selectedBudgetId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Target budget',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.all(Radius.circular(12)),
                    ),
                  ),
                  items: [
                    for (final budget in widget.budgets)
                      DropdownMenuItem<String>(
                        value: budget.id,
                        child: Text(budget.name),
                      ),
                  ],
                  onChanged: _busy
                      ? null
                      : (value) => setState(() => _selectedBudgetId = value),
                )
              : Text(
                  'Create a monthly budget first.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                )
        else
          AppTextField(
            label: 'Note (optional)',
            controller: _noteController,
            hintText: 'Withdrawal',
            textInputAction: TextInputAction.done,
          ),
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(
              child: AppButton(
                label: 'Cancel',
                variant: AppButtonVariant.tertiary,
                expanded: true,
                onPressed: _busy ? null : widget.onCancel,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: AppButton(
                label: _busy
                    ? 'Saving…'
                    : _transferToBudget
                        ? 'Transfer'
                        : 'Deduct',
                expanded: true,
                onPressed: canSubmit ? _submit : null,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
