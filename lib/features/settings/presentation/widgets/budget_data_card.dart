import 'package:budgetious/core/widgets/app_button.dart';
import 'package:budgetious/core/widgets/app_card.dart';
import '../../../budgets/presentation/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../budgets/domain/budget.dart';

/// Budget CSV import/export, moved here from the Budgets tab.
class BudgetDataCard extends ConsumerWidget {
  const BudgetDataCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Budget data', style: theme.textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(
            'Import or export your budgets as CSV. Imports are previewed '
            'before anything is written.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: AppButton(
                  label: 'Import CSV',
                  icon: Icons.file_download_outlined,
                  onPressed: () => _importCsv(context, ref),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: AppButton(
                  label: 'Export CSV',
                  icon: Icons.file_upload_outlined,
                  variant: AppButtonVariant.secondary,
                  onPressed: () => _exportCsv(context, ref),
                ),
              ),
            ],
          ),
        ],
      ),
    );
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
