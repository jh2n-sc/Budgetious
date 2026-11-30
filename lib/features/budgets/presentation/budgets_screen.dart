import 'dart:io';

import 'package:budgetious/core/domain/category.dart';
import 'package:budgetious/core/widgets/app_button.dart';
import 'package:budgetious/core/widgets/app_dialog.dart';
import 'package:budgetious/core/widgets/app_empty_state.dart';
import 'package:budgetious/core/widgets/app_loading_indicator.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          final items =
              ref.read(budgetSummariesProvider).valueOrNull ?? const [];
          _showBudgetForm(
            context,
            template: _latestBudget([for (final item in items) item.budget]),
          );
        },
        child: const Icon(Icons.add),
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

          return BudgetList(
            summaries: items,
            categoryNames: categoryNames,
            onTap: (budget) => _showBudgetForm(context, initial: budget),
            onDelete: (budget) => _deleteBudget(context, ref, budget),
          );
        },
      ),
    );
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
    );

    await ref.read(budgetRepositoryProvider).saveBudget(budget);
    ref.invalidate(budgetListProvider);
    ref.invalidate(spentByBudgetProvider);
    ref.invalidate(budgetSummariesProvider);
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
    ref.invalidate(budgetListProvider);
    ref.invalidate(spentByBudgetProvider);
    ref.invalidate(budgetSummariesProvider);
  }

  Future<void> _exportCsv(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final budgets = await ref.read(budgetListProvider.future);
      final service = ref.read(budgetCsvServiceProvider);
      final file = await service.exportToFile(budgets);
      final content = service.encode(budgets);
      if (!context.mounted) {
        return;
      }

      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Budgets exported'),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Saved ${budgets.length} budget(s) to:\n${file.path}',
                  ),
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(8),
                    color: Theme.of(dialogContext)
                        .colorScheme
                        .surfaceContainerHighest,
                    child: SelectableText(
                      content,
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: content));
                messenger.showSnackBar(
                  const SnackBar(content: Text('Budget CSV copied')),
                );
              },
              child: const Text('Copy CSV'),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Close'),
            ),
          ],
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
    final importsDir = await ref.read(storagePathsProvider).importsDir();
    final files = await service.importFiles();
    final controller = TextEditingController(
      text: files.isEmpty ? '' : await files.first.readAsString(),
    );
    if (!context.mounted) {
      controller.dispose();
      return;
    }

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        String? error;
        return StatefulBuilder(
          builder: (dialogContext, setState) => AlertDialog(
            title: const Text('Import budgets'),
            content: SizedBox(
              width: double.maxFinite,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Paste budget CSV below, or drop a .csv file in:\n'
                      '${importsDir.path}',
                    ),
                    if (files.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          onPressed: () async {
                            final selected = await _pickImportFile(
                              dialogContext,
                              files,
                            );
                            if (selected == null) {
                              return;
                            }
                            controller.text = await selected.readAsString();
                            setState(() => error = null);
                          },
                          icon:
                              const Icon(Icons.folder_open_outlined, size: 18),
                          label: Text(
                            files.length == 1
                                ? 'Load ${files.first.uri.pathSegments.last}'
                                : 'Choose file (${files.length})',
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    TextField(
                      controller: controller,
                      minLines: 5,
                      maxLines: 10,
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 12,
                      ),
                      decoration: InputDecoration(
                        hintText: 'id,name,categoryId,amount,periodStart,...',
                        errorText: error,
                        border: const OutlineInputBorder(),
                      ),
                    ),
                  ],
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
                  try {
                    final budgets = service.decode(controller.text);
                    if (budgets.isEmpty) {
                      setState(() => error = 'No budget rows found.');
                      return;
                    }
                    await ref
                        .read(budgetRepositoryProvider)
                        .importBudgets(budgets);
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
                  } on FormatException catch (exception) {
                    setState(() => error = exception.message);
                  } catch (exception) {
                    setState(() => error = 'Import failed: $exception');
                  }
                },
                child: const Text('Import'),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<File?> _pickImportFile(BuildContext context, List<File> files) {
    return showDialog<File>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Choose a CSV file'),
        children: [
          for (final file in files)
            SimpleDialogOption(
              onPressed: () => Navigator.of(context).pop(file),
              child: Text(file.uri.pathSegments.last),
            ),
        ],
      ),
    );
  }
}
