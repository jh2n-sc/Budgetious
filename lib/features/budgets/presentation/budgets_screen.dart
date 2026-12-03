import 'package:budgetious/core/domain/category.dart';
import 'package:budgetious/core/platform/app_layout_mode.dart';
import 'package:budgetious/core/widgets/app_button.dart';
import 'package:budgetious/core/widgets/app_dialog.dart';
import 'package:budgetious/core/widgets/app_empty_state.dart';
import 'package:budgetious/core/widgets/app_loading_indicator.dart';
import 'package:budgetious/core/widgets/app_text_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../expenses/presentation/providers.dart';
import '../../expenses/presentation/widgets/add_expense_fab.dart';
import '../../goals/presentation/providers.dart';
import '../../goals/presentation/widgets/monthly_goal_card.dart';
import '../../home/presentation/providers.dart';
import '../../savings/presentation/providers.dart';
import '../domain/budget.dart';
import 'desktop_budgets_screen.dart';
import 'providers.dart';
import 'widgets/budget_form.dart';
import 'widgets/budget_list.dart';

class BudgetsScreen extends ConsumerWidget {
  const BudgetsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Desktop (Linux / Windows) renders the wide card grid; everything below is
    // the untouched mobile presentation.
    if (ref.watch(appLayoutModeProvider).isDesktop) {
      return const DesktopBudgetsScreen();
    }
    final summaries = ref.watch(budgetSummariesProvider);
    final month = ref.watch(currentBudgetMonthProvider);
    final goalAmount =
        ref.watch(goalForMonthProvider(month)).valueOrNull?.amount ?? 0;

    return Scaffold(
      appBar: AppBar(title: const Text('Budgets')),
      floatingActionButton: const AddExpenseFab(),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: MonthlyGoalCard(
                amount: goalAmount,
                highlighted: true,
                onEdit: () => _editGoal(context, ref, month, goalAmount),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: AppButton(
                label: 'Add budget',
                icon: Icons.add,
                expanded: true,
                onPressed: () => _addBudget(context, ref),
              ),
            ),
            Expanded(
              child: summaries.when(
                loading: () => const AppLoadingIndicator(fullScreen: true),
                error: (error, stackTrace) => AppEmptyState(
                  title: 'Could not load budgets',
                  message: '$error',
                  icon: Icons.error_outline,
                  action: AppButton(
                    label: 'Retry',
                    onPressed: () => ref.invalidate(budgetSummariesProvider),
                  ),
                ),
                data: (items) {
                  if (items.isEmpty) {
                    return const AppEmptyState(
                      title: 'No budgets yet',
                      message:
                          'Create a budget to start tracking your spending.',
                      icon: Icons.account_balance_wallet_outlined,
                    );
                  }

                  final categories =
                      ref.watch(categoryListProvider).valueOrNull ??
                          const <Category>[];
                  final categoryNames = {
                    for (final category in categories)
                      category.id: category.name,
                  };

                  return RefreshIndicator(
                    onRefresh: () => _refresh(ref),
                    child: BudgetList(
                      summaries: items,
                      categoryNames: categoryNames,
                      onTap: (budget) =>
                          _showBudgetForm(context, initial: budget),
                      onAddMoney: (budget) => _addMoney(context, ref, budget),
                      onDelete: (budget) => _deleteBudget(context, ref, budget),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _addBudget(BuildContext context, WidgetRef ref) {
    final items = ref.read(budgetSummariesProvider).valueOrNull ?? const [];
    _showBudgetForm(
      context,
      template: _latestBudget([for (final item in items) item.budget]),
    );
  }

  Future<void> _refresh(WidgetRef ref) async {
    ref.invalidate(budgetListProvider);
    ref.invalidate(spentByBudgetProvider);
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
    final amount = await _showAmountSheet(
      context,
      title: 'Monthly goal',
      label: 'Goal amount',
      submitLabel: 'Save',
      initialAmount: currentAmount > 0 ? currentAmount : null,
      onClear: currentAmount > 0
          ? () => ref.read(goalControllerProvider).setGoal(month, 0)
          : null,
    );
    if (amount == null) {
      return;
    }
    await ref.read(goalControllerProvider).setGoal(month, amount);
  }

  Future<void> _addMoney(
    BuildContext context,
    WidgetRef ref,
    Budget budget,
  ) async {
    final amount = await _showAmountSheet(
      context,
      title: 'Add money to "${budget.name}"',
      label: 'Amount to add',
      submitLabel: 'Add',
    );
    if (amount == null || amount <= 0) {
      return;
    }
    await ref.read(budgetRepositoryProvider).addMoney(budget.id, amount);
    _invalidateBudgetDependents(ref);
  }

  /// Smooth, borderless bottom-sheet prompt for a single amount. Returns the
  /// entered amount, or `null` when the sheet was dismissed.
  Future<double?> _showAmountSheet(
    BuildContext context, {
    required String title,
    required String label,
    required String submitLabel,
    double? initialAmount,
    VoidCallback? onClear,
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
            initialAmount: initialAmount,
            onClear: onClear == null
                ? null
                : () {
                    onClear();
                    Navigator.of(sheetContext).pop();
                  },
            onCancel: () => Navigator.of(sheetContext).pop(),
            onSubmit: (amount) => Navigator.of(sheetContext).pop(amount),
          ),
        ),
      ),
    );
  }

  Future<void> _showBudgetForm(
    BuildContext context, {
    Budget? initial,
    Budget? template,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheetContext) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
        ),
        child: Consumer(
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
                onCancel: () => Navigator.of(sheetContext).pop(),
                onSubmit: (result) => _saveBudget(
                  ref: ref,
                  navigator: Navigator.of(sheetContext),
                  result: result,
                  existing: initial,
                ),
              ),
            );
          },
        ),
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

/// Borderless amount prompt used by "add money" and the monthly goal editor.
class _AmountSheet extends StatefulWidget {
  const _AmountSheet({
    required this.title,
    required this.label,
    required this.submitLabel,
    required this.onCancel,
    required this.onSubmit,
    this.initialAmount,
    this.onClear,
  });

  final String title;
  final String label;
  final String submitLabel;
  final double? initialAmount;
  final VoidCallback? onCancel;
  final VoidCallback? onClear;
  final ValueChanged<double> onSubmit;

  @override
  State<_AmountSheet> createState() => _AmountSheetState();
}

class _AmountSheetState extends State<_AmountSheet> {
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
    final onClear = widget.onClear;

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
            if (onClear != null) ...[
              Expanded(
                child: AppButton(
                  label: 'Clear',
                  variant: AppButtonVariant.tertiary,
                  expanded: true,
                  onPressed: onClear,
                ),
              ),
              const SizedBox(width: 12),
            ],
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
