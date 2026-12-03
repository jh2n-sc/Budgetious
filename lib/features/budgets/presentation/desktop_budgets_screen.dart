import 'package:budgetious/app/theme.dart';
import 'package:budgetious/core/widgets/app_dialog.dart';
import 'package:budgetious/core/widgets/app_loading_indicator.dart';
import 'package:budgetious/core/widgets/app_text_field.dart';
import 'package:budgetious/core/widgets/currency_text.dart';
import 'package:budgetious/core/widgets/desktop/adaptive_modal.dart';
import 'package:budgetious/core/widgets/desktop/desktop_empty_state.dart';
import 'package:budgetious/core/widgets/desktop/desktop_page_header.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../expenses/presentation/providers.dart';
import '../../expenses/presentation/widgets/add_expense_fab.dart';
import '../../goals/presentation/providers.dart';
import '../../home/presentation/providers.dart';
import '../../savings/presentation/providers.dart';
import '../../settings/presentation/providers.dart';
import '../domain/budget.dart';
import '../domain/budget_math.dart';
import 'providers.dart';
import 'widgets/budget_form.dart';
import 'widgets/budget_summary_card.dart';

/// Desktop (Linux / Windows) Budgets view: a workspace header with the monthly
/// goal pill and the primary `Add budget` action, followed by a responsive card
/// grid of budget summaries whose forms open in centered modal dialogs.
class DesktopBudgetsScreen extends ConsumerWidget {
  const DesktopBudgetsScreen({super.key});

  /// Grid breakpoints: three columns on wide canvases, two on medium ones.
  static const _threeColumnBreakpoint = 1080.0;
  static const _twoColumnBreakpoint = 680.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summaries = ref.watch(budgetSummariesProvider);
    final month = ref.watch(currentBudgetMonthProvider);
    final goalAmount =
        ref.watch(goalForMonthProvider(month)).valueOrNull?.amount ?? 0;
    final goalLabel = goalAmount > 0
        ? 'Goal: ${_formatGoal(ref, goalAmount)}'
        : 'Set monthly goal';

    return Scaffold(
      backgroundColor: DesktopSurfaceTokens.of(context).canvasBackground,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DesktopPageHeader(
              title: 'Budgets',
              actionsBuilder: (context, compact) => [
                _GoalPillButton(
                  goalAmount: goalAmount,
                  compact: compact,
                  tooltip: goalLabel,
                  onPressed: () => _editGoal(context, ref, month, goalAmount),
                ),
                if (compact)
                  IconButton.filledTonal(
                    key: const ValueKey('desktop-add-budget'),
                    tooltip: 'Add budget',
                    onPressed: () => _addBudget(context, ref),
                    icon: const Icon(Icons.account_balance_wallet_outlined),
                  )
                else
                  FilledButton.tonalIcon(
                    key: const ValueKey('desktop-add-budget'),
                    onPressed: () => _addBudget(context, ref),
                    icon: const Icon(
                      Icons.account_balance_wallet_outlined,
                      size: 18,
                    ),
                    label: const Text(
                      'Add budget',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onRefresh: () => _refresh(ref),
              onAddExpense: () => showAddExpenseSheet(context, ref),
            ),
            Expanded(
              // Top-aligned so the card grid starts directly under the header
              // on tall windows instead of being vertically centred.
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1280),
                  child: summaries.when(
                    loading: () => const AppLoadingIndicator(fullScreen: true),
                    error: (error, stackTrace) => DesktopEmptyState(
                      icon: Icons.error_outline,
                      title: 'Could not load budgets',
                      message: '$error',
                      action: FilledButton(
                        onPressed: () =>
                            ref.invalidate(budgetSummariesProvider),
                        child: const Text('Retry'),
                      ),
                    ),
                    data: (items) {
                      if (items.isEmpty) {
                        return DesktopEmptyState(
                          icon: Icons.account_balance_wallet_outlined,
                          title: 'No budgets yet',
                          message:
                              'Create a budget to start tracking your spending.',
                          action: FilledButton.icon(
                            onPressed: () => _addBudget(context, ref),
                            icon: const Icon(Icons.add),
                            label: const Text('Add budget'),
                          ),
                        );
                      }
                      return _BudgetCardGrid(
                        summaries: items,
                        onTap: (budget) =>
                            _showBudgetForm(context, initial: budget),
                        onAddMoney: (budget) => _addMoney(context, ref, budget),
                        onDelete: (budget) =>
                            _deleteBudget(context, ref, budget),
                      );
                    },
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Currency-formatted goal amount used in the compact pill's tooltip.
  String _formatGoal(WidgetRef ref, double amount) {
    final code = ref.watch(
      settingsControllerProvider.select((settings) => settings.currencyCode),
    );
    return NumberFormat.currency(
      locale: 'en_US',
      symbol: currencySymbol(code),
      decimalDigits: 2,
    ).format(amount);
  }

  void _addBudget(BuildContext context, WidgetRef ref) {
    final items = ref.read(budgetSummariesProvider).valueOrNull ?? const [];
    _showBudgetForm(
      context,
      template: _latestBudget([for (final item in items) item.budget]),
    );
  }

  void _refresh(WidgetRef ref) {
    ref.invalidate(budgetListProvider);
    ref.invalidate(spentByBudgetProvider);
    ref.invalidate(budgetSummariesProvider);
    ref.invalidate(categoryListProvider);
  }

  Budget? _latestBudget(List<Budget> budgets) {
    if (budgets.isEmpty) {
      return null;
    }
    var latest = budgets.first;
    for (final budget in budgets.skip(1)) {
      if (budget.updatedAt.isAfter(latest.updatedAt)) {
        latest = budget;
      }
    }
    return latest;
  }

  /// Sets (or clears, when the amount is not positive) the goal for [month].
  Future<void> _editGoal(
    BuildContext context,
    WidgetRef ref,
    DateTime month,
    double currentAmount,
  ) async {
    final amount = await showAdaptiveFormModal<double>(
      context: context,
      builder: (dialogContext) => _AmountDialog(
        title: 'Monthly goal',
        label: 'Goal amount',
        submitLabel: 'Save',
        initialAmount: currentAmount > 0 ? currentAmount : null,
        onCancel: () => Navigator.of(dialogContext).pop(),
        onSubmit: (value) => Navigator.of(dialogContext).pop(value),
      ),
    );
    if (amount == null || !context.mounted) {
      return;
    }
    await ref.read(goalControllerProvider).setGoal(month, amount);
  }

  Future<void> _addMoney(
    BuildContext context,
    WidgetRef ref,
    Budget budget,
  ) async {
    final amount = await showAdaptiveFormModal<double>(
      context: context,
      builder: (dialogContext) => _AmountDialog(
        title: 'Add money to "${budget.name}"',
        label: 'Amount to add',
        submitLabel: 'Add',
        onCancel: () => Navigator.of(dialogContext).pop(),
        onSubmit: (value) => Navigator.of(dialogContext).pop(value),
      ),
    );
    if (amount == null || amount <= 0) {
      return;
    }
    await ref.read(budgetRepositoryProvider).addMoney(budget.id, amount);
    _invalidateBudgetDependents(ref);
  }

  Future<void> _showBudgetForm(
    BuildContext context, {
    Budget? initial,
    Budget? template,
  }) {
    return showAdaptiveFormModal<void>(
      context: context,
      builder: (dialogContext) => Consumer(
        builder: (context, ref, child) {
          final categories = ref.watch(categoryListProvider);
          return categories.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(32),
              child: AppLoadingIndicator(),
            ),
            error: (error, stackTrace) => Padding(
              padding: const EdgeInsets.all(24),
              child: Text('Could not load categories: $error'),
            ),
            data: (items) => BudgetForm(
              categories: items,
              initial: initial,
              template: initial == null ? template : null,
              onCancel: () => Navigator.of(dialogContext).pop(),
              onSubmit: (result) => _saveBudget(
                ref: ref,
                navigator: Navigator.of(dialogContext),
                result: result,
                existing: initial,
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _saveBudget({
    required WidgetRef ref,
    required NavigatorState navigator,
    required BudgetFormResult result,
    Budget? existing,
  }) async {
    final now = DateTime.now();
    final budget = Budget(
      id: existing?.id ?? 'budget-${now.microsecondsSinceEpoch}',
      name: result.name,
      categoryId: result.categoryId,
      amount: result.amount,
      periodStart: result.periodStart,
      periodEnd: result.periodEnd,
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
      type: result.type,
    );

    await ref.read(budgetRepositoryProvider).saveBudget(budget);
    _invalidateBudgetDependents(ref);
    navigator.pop();
  }

  Future<void> _deleteBudget(
    BuildContext context,
    WidgetRef ref,
    Budget budget,
  ) async {
    final confirmed = await AppDialog.confirm(
      context: context,
      title: 'Delete budget?',
      message: 'Delete "${budget.name}"? This cannot be undone.',
      confirmLabel: 'Delete',
    );
    if (confirmed != true) {
      return;
    }

    await ref.read(budgetRepositoryProvider).deleteBudget(budget.id);
    _invalidateBudgetDependents(ref);
  }

  void _invalidateBudgetDependents(WidgetRef ref) {
    ref
      ..invalidate(budgetListProvider)
      ..invalidate(spentByBudgetProvider)
      ..invalidate(budgetSummariesProvider)
      ..invalidate(expenseBudgetLabelsProvider)
      ..invalidate(availableLeftoverProvider)
      ..invalidate(homeDashboardProvider)
      ..invalidate(homeMonthBoundsProvider);
  }
}

/// The inline monthly-goal pill in the header: shows the current goal amount or
/// invites the user to set one. Collapses to an icon-only button when the
/// header is compact.
class _GoalPillButton extends StatelessWidget {
  const _GoalPillButton({
    required this.goalAmount,
    required this.onPressed,
    required this.tooltip,
    this.compact = false,
  });

  final double goalAmount;
  final VoidCallback onPressed;
  final String tooltip;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasGoal = goalAmount > 0;

    if (compact) {
      return IconButton.outlined(
        key: const ValueKey('desktop-budgets-goal-button'),
        tooltip: tooltip,
        onPressed: onPressed,
        icon: Icon(
          Icons.flag_outlined,
          color: hasGoal ? theme.colorScheme.primary : null,
        ),
      );
    }

    return OutlinedButton(
      key: const ValueKey('desktop-budgets-goal-button'),
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.flag_outlined,
            size: 16,
            color: hasGoal ? theme.colorScheme.primary : null,
          ),
          const SizedBox(width: 8),
          if (hasGoal) ...[
            Text('Goal: ', style: theme.textTheme.labelLarge),
            CurrencyText(
              amount: goalAmount,
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w700,
                color: theme.colorScheme.primary,
              ),
            ),
          ] else
            Text('Set monthly goal', style: theme.textTheme.labelLarge),
        ],
      ),
    );
  }
}

/// Responsive 1–3 column grid of budget summary cards.
///
/// Chunked `Row`s of `Expanded` cards are used instead of a `GridView` because
/// [BudgetSummaryCard] heights vary with the `Off-budget` / `Over budget`
/// badges, which a fixed child aspect ratio would clip.
class _BudgetCardGrid extends StatelessWidget {
  const _BudgetCardGrid({
    required this.summaries,
    required this.onTap,
    required this.onAddMoney,
    required this.onDelete,
  });

  final List<BudgetSummary> summaries;
  final ValueChanged<Budget> onTap;
  final ValueChanged<Budget> onAddMoney;
  final ValueChanged<Budget> onDelete;

  static const _gap = 16.0;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >=
                DesktopBudgetsScreen._threeColumnBreakpoint
            ? 3
            : (constraints.maxWidth >= DesktopBudgetsScreen._twoColumnBreakpoint
                ? 2
                : 1);

        return SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var start = 0; start < summaries.length; start += columns)
                Padding(
                  padding: EdgeInsets.only(top: start == 0 ? 0 : _gap),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (var column = 0; column < columns; column++) ...[
                        if (column > 0) const SizedBox(width: _gap),
                        Expanded(
                          child: start + column < summaries.length
                              ? _buildCard(summaries[start + column])
                              : const SizedBox.shrink(),
                        ),
                      ],
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildCard(BudgetSummary summary) {
    final budget = summary.budget;

    return BudgetSummaryCard(
      summary: summary,
      onTap: () => onTap(budget),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: 'Add money',
            iconSize: 20,
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.add_circle_outline),
            onPressed: () => onAddMoney(budget),
          ),
          IconButton(
            tooltip: 'Edit budget',
            iconSize: 20,
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => onTap(budget),
          ),
          IconButton(
            tooltip: 'Delete budget',
            iconSize: 20,
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.delete_outline),
            onPressed: () => onDelete(budget),
          ),
        ],
      ),
    );
  }
}

/// Centered modal prompt for a single amount ("add money" and the goal editor).
class _AmountDialog extends StatefulWidget {
  const _AmountDialog({
    required this.title,
    required this.label,
    required this.submitLabel,
    required this.onCancel,
    required this.onSubmit,
    this.initialAmount,
  });

  final String title;
  final String label;
  final String submitLabel;
  final double? initialAmount;
  final VoidCallback onCancel;
  final ValueChanged<double> onSubmit;

  @override
  State<_AmountDialog> createState() => _AmountDialogState();
}

class _AmountDialogState extends State<_AmountDialog> {
  late final TextEditingController _controller;
  String? _error;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialAmount;
    _controller = TextEditingController(
      text: initial == null ? '' : initial.toStringAsFixed(2),
    );
  }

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
              child: TextButton(
                onPressed: widget.onCancel,
                child: const Text('Cancel'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton(
                onPressed: _submit,
                child: Text(widget.submitLabel),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
