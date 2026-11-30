import 'package:budgetious/core/domain/category.dart';
import 'package:budgetious/core/widgets/app_button.dart';
import 'package:budgetious/core/widgets/app_dialog.dart';
import 'package:budgetious/core/widgets/app_empty_state.dart';
import 'package:budgetious/core/widgets/app_loading_indicator.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/budget.dart';
import 'providers.dart';
import 'widgets/budget_form.dart';
import 'widgets/budget_list.dart';

class BudgetsScreen extends ConsumerWidget {
  const BudgetsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summaries = ref.watch(budgetSummariesProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Budgets'),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Budget CSV',
            onSelected: (value) {
              if (value == 'import') {
                _importCsv(context, ref);
              } else if (value == 'export') {
                _exportCsv(context, ref);
              }
            },
            itemBuilder: (context) => const [
              PopupMenuItem(
                value: 'import',
                child: Row(
                  children: [
                    Icon(Icons.file_download_outlined, size: 20),
                    SizedBox(width: 12),
                    Text('Import CSV'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'export',
                child: Row(
                  children: [
                    Icon(Icons.file_upload_outlined, size: 20),
                    SizedBox(width: 12),
                    Text('Export CSV'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        tooltip: 'Add budget',
        onPressed: () {
          final items =
              ref.read(budgetSummariesProvider).valueOrNull ?? const [];
          _showBudgetForm(
            context,
            template: _latestBudget([for (final item in items) item.budget]),
          );
        },
        icon: const Icon(Icons.add),
        label: const Text('Add budget'),
      ),
      body: summaries.when(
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
            return AppEmptyState(
              title: 'No budgets yet',
              message: 'Create a budget to start tracking your spending.',
              icon: Icons.account_balance_wallet_outlined,
              action: AppButton(
                label: 'Add budget',
                icon: Icons.add,
                onPressed: () => _showBudgetForm(context),
              ),
            );
          }

          final categories =
              ref.watch(categoryListProvider).valueOrNull ?? const <Category>[];
          final categoryNames = {
            for (final category in categories) category.id: category.name,
          };

          return RefreshIndicator(
            onRefresh: () => _refresh(ref),
            child: BudgetList(
              summaries: items,
              categoryNames: categoryNames,
              onTap: (budget) => _showBudgetForm(context, initial: budget),
              onAddMoney: (budget) => _addMoney(context, ref, budget),
              onDelete: (budget) => _deleteBudget(context, ref, budget),
            ),
          );
        },
      ),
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

  Future<void> _showBudgetForm(
    BuildContext context, {
    Budget? initial,
    Budget? template,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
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
    ref.invalidate(budgetListProvider);
    ref.invalidate(spentByBudgetProvider);
    ref.invalidate(budgetSummariesProvider);
    navigator.pop();
  }

  Future<void> _addMoney(
    BuildContext context,
    WidgetRef ref,
    Budget budget,
  ) async {
    final controller = TextEditingController();
    final result = await showDialog<double>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Add money to "${budget.name}"'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            labelText: 'Amount to add',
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
    await ref.read(budgetRepositoryProvider).addMoney(budget.id, result);
    ref.invalidate(budgetListProvider);
    ref.invalidate(spentByBudgetProvider);
    ref.invalidate(budgetSummariesProvider);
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
    ref.invalidate(budgetListProvider);
    ref.invalidate(spentByBudgetProvider);
    ref.invalidate(budgetSummariesProvider);
  }

  Future<void> _exportCsv(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final budgets = await ref.read(budgetListProvider.future);
      final service = ref.read(budgetCsvServiceProvider);
      final path = await service.exportWithPicker(budgets);
      if (path == null) {
        return;
      }

      messenger.showSnackBar(
        SnackBar(
          content: Text('Exported ${budgets.length} budget(s) to $path'),
        ),
      );
    } catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text('Export failed: $error')),
      );
    }
  }

  Future<void> _importCsv(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final service = ref.read(budgetCsvServiceProvider);

    String? content;
    try {
      content = await service.pickImportContent();
    } catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text('Could not open file: $error')),
      );
      return;
    }
    if (content == null) {
      return;
    }

    final pending = content;
    if (!context.mounted) {
      return;
    }

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Import budgets'),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: Text(
              pending,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              final List<Budget> budgets;
              try {
                budgets = service.decode(pending);
              } on FormatException catch (exception) {
                messenger.showSnackBar(
                  SnackBar(content: Text(exception.message)),
                );
                return;
              }

              if (budgets.isEmpty) {
                messenger.showSnackBar(
                  const SnackBar(content: Text('No budget rows found.')),
                );
                return;
              }

              await ref.read(budgetRepositoryProvider).importBudgets(budgets);
              ref.invalidate(budgetListProvider);
              ref.invalidate(spentByBudgetProvider);
              ref.invalidate(budgetSummariesProvider);
              if (!dialogContext.mounted) {
                return;
              }
              Navigator.of(dialogContext).pop();
              messenger.showSnackBar(
                SnackBar(
                  content: Text('Imported ${budgets.length} budget(s)'),
                ),
              );
            },
            child: const Text('Import'),
          ),
        ],
      ),
    );
  }
}
