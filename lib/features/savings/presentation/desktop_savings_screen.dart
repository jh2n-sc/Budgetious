import 'package:budgetious/app/theme.dart';
import 'package:budgetious/core/widgets/app_button.dart';
import 'package:budgetious/core/widgets/app_card.dart';
import 'package:budgetious/core/widgets/app_dialog.dart';
import 'package:budgetious/core/widgets/app_loading_indicator.dart';
import 'package:budgetious/core/widgets/amount_prompt_form.dart';
import 'package:budgetious/core/widgets/currency_text.dart';
import 'package:budgetious/core/widgets/desktop/adaptive_modal.dart';
import 'package:budgetious/core/widgets/desktop/desktop_empty_state.dart';
import 'package:budgetious/core/widgets/desktop/desktop_page_header.dart';
import 'package:budgetious/core/widgets/desktop/desktop_side_drawer.dart';
import 'package:budgetious/features/budgets/domain/budget.dart';
import 'package:budgetious/features/budgets/presentation/providers.dart';
import 'package:budgetious/features/expenses/presentation/providers.dart';
import 'package:budgetious/features/expenses/presentation/widgets/add_expense_fab.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../domain/savings_pot.dart';
import '../domain/savings_transaction.dart';
import 'providers.dart';
import 'widgets/move_from_pot_form.dart';
import 'widgets/move_leftover_sheet.dart';
import 'widgets/savings_pot_card.dart';
import 'widgets/savings_pot_form.dart';

/// Desktop savings workspace: a page header with `History` / `+ Add pot`
/// actions, a split workspace with a two-column hero row above a responsive
/// pot grid, and — when the workspace is wide enough — a persistent right-side
/// savings history panel. Narrower workspaces open the same history in a
/// centered dialog instead of squeezing the pot workspace.
class DesktopSavingsScreen extends ConsumerWidget {
  const DesktopSavingsScreen({super.key});

  /// Workspace width (the body's `LayoutBuilder` constraints) at and above
  /// which the history panel is docked beside the pot workspace.
  static const double dockWidth = 1100;

  /// Docked history panel width.
  static const double historyPanelWidth = 360;

  Future<void> _refresh(WidgetRef ref) async {
    ref.invalidate(savingsPotsProvider);
    ref.invalidate(savingsTransactionsProvider);
    ref.invalidate(availableLeftoverProvider);
    ref.invalidate(budgetListProvider);
    ref.invalidate(expenseListProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pots = ref.watch(savingsPotsProvider);
    final leftover = ref.watch(availableLeftoverProvider).valueOrNull ?? 0;
    final budgets =
        ref.watch(budgetListProvider).valueOrNull ?? const <Budget>[];

    return LayoutBuilder(
      builder: (context, constraints) {
        final docked = constraints.maxWidth >= dockWidth;

        return Scaffold(
          backgroundColor: DesktopSurfaceTokens.of(context).canvasBackground,
          body: SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DesktopPageHeader(
                  title: 'Savings',
                  onRefresh: () => _refresh(ref),
                  onAddExpense: () => showAddExpenseSheet(context, ref),
                  actionsBuilder: (context, compact) => [
                    if (!docked)
                      IconButton(
                        key: const ValueKey('desktop-savings-history-toggle'),
                        tooltip: 'History',
                        onPressed: () => _showHistoryDialog(context),
                        icon: const Icon(Icons.history),
                      ),
                    if (compact)
                      IconButton.filledTonal(
                        key: const ValueKey('desktop-add-pot'),
                        tooltip: 'Add pot',
                        onPressed: () => _addPot(context, ref, budgets),
                        icon: const Icon(Icons.add),
                      )
                    else
                      FilledButton.tonalIcon(
                        key: const ValueKey('desktop-add-pot'),
                        onPressed: () => _addPot(context, ref, budgets),
                        icon: const Icon(Icons.add, size: 18),
                        label: const Text(
                          'Add pot',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                ),
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: pots.when(
                          loading: () =>
                              const AppLoadingIndicator(fullScreen: true),
                          error: (error, __) => DesktopEmptyState(
                            icon: Icons.error_outline,
                            title: 'Could not load savings',
                            message: error.toString(),
                          ),
                          data: (items) => Align(
                            alignment: Alignment.topCenter,
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 1040),
                              child: SingleChildScrollView(
                                padding: const EdgeInsets.all(24),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    _HeroRow(
                                      pots: items,
                                      leftover: leftover,
                                      onMove: () => _moveLeftover(
                                        context,
                                        items,
                                        leftover,
                                        budgets,
                                      ),
                                    ),
                                    const SizedBox(height: 24),
                                    _PotsGrid(
                                      pots: items,
                                      onAddMoney: (pot) =>
                                          _addMoney(context, ref, pot),
                                      onMoveOut: (pot) => _moveFromPot(
                                          context, ref, pot, budgets),
                                      onDelete: (pot) =>
                                          _deletePot(context, ref, pot),
                                      onAddPot: () =>
                                          _addPot(context, ref, budgets),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (docked)
                        const DesktopSideDrawer(
                          key: ValueKey('desktop-savings-history-panel'),
                          width: historyPanelWidth,
                          title: 'Savings history',
                          child: _SavingsHistoryPanel(),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// Opens the savings history in a centered dialog on workspaces that are too
  /// narrow to dock the panel.
  Future<void> _showHistoryDialog(BuildContext context) {
    return showAdaptiveFormModal<void>(
      context: context,
      maxWidth: 420,
      builder: (dialogContext) {
        final theme = Theme.of(dialogContext);
        return SizedBox(
          key: const ValueKey('desktop-savings-history-dialog'),
          height: 420,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Savings history',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 12),
              const Expanded(child: _SavingsHistoryPanel()),
            ],
          ),
        );
      },
    );
  }

  Future<void> _addPot(
    BuildContext context,
    WidgetRef ref,
    List<Budget> budgets,
  ) async {
    await showAdaptiveFormModal<void>(
      context: context,
      builder: (dialogContext) => SavingsPotForm(
        onCancel: () => Navigator.of(dialogContext).pop(),
        onSubmit: (name, amount, icon, colorValue) async {
          await ref.read(savingsControllerProvider).create(
                name: name,
                amount: amount,
                icon: icon,
                colorValue: colorValue,
              );
          if (dialogContext.mounted) {
            Navigator.of(dialogContext).pop();
          }
        },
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
      builder: (dialogContext) => MoveFromPotForm(
        pot: pot,
        budgets: monthlyBudgets,
        onCancel: () => Navigator.of(dialogContext).pop(),
        onWithdraw: (amount, note) async {
          await ref
              .read(savingsControllerProvider)
              .withdraw(pot.id, amount, note: note);
          if (dialogContext.mounted) {
            Navigator.of(dialogContext).pop();
          }
        },
        onTransfer: (budget, amount) async {
          await ref.read(savingsControllerProvider).transferToBudget(
                potId: pot.id,
                budgetId: budget.id,
                amount: amount,
                budgetName: budget.name,
              );
          if (dialogContext.mounted) {
            Navigator.of(dialogContext).pop();
          }
        },
      ),
    );
  }

  Future<void> _moveLeftover(
    BuildContext context,
    List<SavingsPot> pots,
    double leftover,
    List<Budget> budgets,
  ) async {
    final monthlyBudgets =
        budgets.where((budget) => budget.type == BudgetType.monthly).toList();
    await showAdaptiveFormModal<void>(
      context: context,
      builder: (dialogContext) => MoveLeftoverSheet(
        available: leftover,
        pots: pots,
        budgets: monthlyBudgets,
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
}

/// Side-by-side `Total savings` and `Available leftover` summary cards, stacked
/// on narrow workspaces.
class _HeroRow extends StatelessWidget {
  const _HeroRow({
    required this.pots,
    required this.leftover,
    required this.onMove,
  });

  final List<SavingsPot> pots;
  final double leftover;
  final VoidCallback onMove;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final twoColumn = constraints.maxWidth >= _twoColumnHeroWidth;
        // Each card's own width, so the leftover card can stack its action
        // under the amount on narrow cards without a nested `LayoutBuilder`
        // (which would break `IntrinsicHeight`).
        final cardWidth = twoColumn
            ? (constraints.maxWidth - _heroGap) / 2
            : constraints.maxWidth;

        final totalCard = _TotalSavingsCard(pots: pots);
        final leftoverCard = _AvailableLeftoverCard(
          leftover: leftover,
          onMove: onMove,
          stackAction: cardWidth < _stackedActionCardWidth,
        );

        if (!twoColumn) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              totalCard,
              const SizedBox(height: _heroGap),
              leftoverCard
            ],
          );
        }

        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: totalCard),
              const SizedBox(width: _heroGap),
              Expanded(child: leftoverCard),
            ],
          ),
        );
      },
    );
  }

  static const double _twoColumnHeroWidth = 560;
  static const double _heroGap = 16;

  /// Card width below which the `Move` action stacks under the amount.
  static const double _stackedActionCardWidth = 320;
}

class _TotalSavingsCard extends StatelessWidget {
  const _TotalSavingsCard({required this.pots});

  final List<SavingsPot> pots;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final total = pots.fold<double>(0, (sum, pot) => sum + pot.amount);

    return AppCard(
      accent: scheme.primary,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              _IconBadge(
                icon: Icons.savings_outlined,
                background: scheme.primaryContainer,
                foreground: scheme.onPrimaryContainer,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Total savings',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: CurrencyText(
              amount: total,
              style: theme.textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.w600,
                color: scheme.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AvailableLeftoverCard extends StatelessWidget {
  const _AvailableLeftoverCard({
    required this.leftover,
    required this.onMove,
    this.stackAction = false,
  });

  final double leftover;
  final VoidCallback onMove;

  /// Puts the `Move` action under the amount instead of beside it.
  final bool stackAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final amount = CurrencyText(
      amount: leftover,
      style: theme.textTheme.titleMedium?.copyWith(
        fontWeight: FontWeight.w600,
      ),
    );
    final moveButton = AppButton(
      key: const ValueKey('desktop-move-leftover'),
      label: 'Move',
      icon: Icons.savings_outlined,
      variant: AppButtonVariant.secondary,
      onPressed: onMove,
    );

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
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
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Move accumulated unspent budget into pots or budgets.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          if (stackAction) ...[
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: amount,
            ),
            const SizedBox(height: 8),
            moveButton,
          ] else
            Row(
              children: [
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: amount,
                  ),
                ),
                moveButton,
              ],
            ),
        ],
      ),
    );
  }
}

/// Responsive 1–3 column grid of pot cards built from chunked rows so cards
/// size themselves instead of being forced into a fixed aspect ratio.
class _PotsGrid extends StatelessWidget {
  const _PotsGrid({
    required this.pots,
    required this.onAddMoney,
    required this.onMoveOut,
    required this.onDelete,
    required this.onAddPot,
  });

  final List<SavingsPot> pots;
  final ValueChanged<SavingsPot> onAddMoney;
  final ValueChanged<SavingsPot> onMoveOut;
  final ValueChanged<SavingsPot> onDelete;
  final VoidCallback onAddPot;

  static const double _twoColumnWidth = 560;
  static const double _threeColumnWidth = 920;

  int _columnsFor(double width) {
    if (width >= _threeColumnWidth) {
      return 3;
    }
    if (width >= _twoColumnWidth) {
      return 2;
    }
    return 1;
  }

  @override
  Widget build(BuildContext context) {
    if (pots.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 48),
        child: DesktopEmptyState(
          icon: Icons.savings_outlined,
          title: 'No savings pots yet',
          message: 'Add a pot to start setting money aside.',
          action: FilledButton.icon(
            onPressed: onAddPot,
            icon: const Icon(Icons.add),
            label: const Text('Add pot'),
          ),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = _columnsFor(constraints.maxWidth);
        final rows = <Widget>[];
        for (var start = 0; start < pots.length; start += columns) {
          final end =
              start + columns < pots.length ? start + columns : pots.length;
          rows.add(
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var index = start; index < end; index++) ...[
                    if (index > start) const SizedBox(width: 12),
                    Expanded(
                      child: SavingsPotCard(
                        pot: pots[index],
                        onAddMoney: () => onAddMoney(pots[index]),
                        onMoveOut: () => onMoveOut(pots[index]),
                        onDelete: () => onDelete(pots[index]),
                      ),
                    ),
                  ],
                  for (var filler = end;
                      filler < start + columns;
                      filler++) ...[
                    const SizedBox(width: 12),
                    const Expanded(child: SizedBox.shrink()),
                  ],
                ],
              ),
            ),
          );
        }
        return Column(children: rows);
      },
    );
  }
}

/// Right-side savings history feed (loading / error / empty / list states).
class _SavingsHistoryPanel extends ConsumerWidget {
  const _SavingsHistoryPanel();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final transactions = ref.watch(savingsTransactionsProvider);
    final pots =
        ref.watch(savingsPotsProvider).valueOrNull ?? const <SavingsPot>[];
    final potNames = {for (final pot in pots) pot.id: pot.name};

    return transactions.when(
      loading: () => const AppLoadingIndicator(),
      error: (error, __) => DesktopEmptyState(
        icon: Icons.error_outline,
        title: 'Could not load history',
        message: error.toString(),
      ),
      data: (items) {
        if (items.isEmpty) {
          return const DesktopEmptyState(
            icon: Icons.history,
            title: 'No transactions yet',
            message: 'Money you add to pots or move from leftover shows up '
                'here.',
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.symmetric(vertical: 8),
          itemCount: items.length,
          separatorBuilder: (context, index) => const Divider(height: 1),
          itemBuilder: (context, index) {
            final transaction = items[index];
            return _HistoryTile(
              transaction: transaction,
              potName: potNames[transaction.potId] ?? 'Unknown pot',
            );
          },
        );
      },
    );
  }
}

class _HistoryTile extends StatelessWidget {
  const _HistoryTile({required this.transaction, required this.potName});

  final SavingsTransaction transaction;
  final String potName;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final timestamp = DateFormat.yMMMd().add_jm().format(transaction.createdAt);

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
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
