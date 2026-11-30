import 'package:budgetious/core/widgets/app_button.dart';
import 'package:budgetious/core/widgets/app_card.dart';
import 'package:budgetious/features/budgets/presentation/providers.dart';
import 'package:budgetious/features/expenses/presentation/providers.dart';
import 'package:budgetious/features/goals/presentation/providers.dart';
import 'package:budgetious/features/savings/presentation/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/csv_archive_service.dart';
import '../providers.dart';

/// Import/export the local CSV files through native file dialogs.
///
/// Works entirely offline; the service holds the logic and this card only
/// triggers it and surfaces the result.
class SyncCsvArchiveCard extends ConsumerStatefulWidget {
  const SyncCsvArchiveCard({super.key});

  @override
  ConsumerState<SyncCsvArchiveCard> createState() => _SyncCsvArchiveCardState();
}

class _SyncCsvArchiveCardState extends ConsumerState<SyncCsvArchiveCard> {
  bool _busy = false;

  Future<void> _run(
      Future<String> Function(SyncCsvArchiveService) action) async {
    if (_busy) {
      return;
    }
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final service = ref.read(syncCsvArchiveServiceProvider);
      final message = await action(service);
      if (!mounted) {
        return;
      }
      messenger.showSnackBar(SnackBar(content: Text(message)));
    } catch (error) {
      if (!mounted) {
        return;
      }
      messenger.showSnackBar(
        SnackBar(content: Text('CSV action failed: $error')),
      );
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<String> _export(SyncCsvArchiveService service) async {
    final saved = await service.exportAll();
    if (saved.isEmpty) {
      return 'Nothing exported.';
    }
    return 'Exported ${saved.join(', ')}';
  }

  Future<String> _import(SyncCsvArchiveService service) async {
    final summary = await service.importAll();
    if (summary.total == 0) {
      return summary.skipped == 0
          ? 'No CSV files selected.'
          : 'Skipped ${summary.skipped} unrecognized CSV file(s).';
    }

    ref.invalidate(budgetListProvider);
    ref.invalidate(spentByBudgetProvider);
    ref.invalidate(budgetSummariesProvider);
    ref.invalidate(expenseListProvider);
    ref.invalidate(expenseCategoriesProvider);
    ref.invalidate(categoryListProvider);
    ref.invalidate(savingsPotsProvider);
    ref.invalidate(goalForMonthProvider);

    final parts = [
      if (summary.budgets > 0) '${summary.budgets} budget(s)',
      if (summary.expenses > 0) '${summary.expenses} expense(s)',
      if (summary.categories > 0) '${summary.categories} category(ies)',
      if (summary.savings > 0) '${summary.savings} savings pot(s)',
      if (summary.goals > 0) '${summary.goals} goal(s)',
    ];
    final skipped = summary.skipped > 0
        ? ' (skipped ${summary.skipped} unrecognized file(s))'
        : '';
    return 'Imported ${parts.join(', ')}$skipped';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('CSV files', style: theme.textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(
            'Import or export your budgets, expenses and categories as CSV. '
            'Works offline and never contacts your cloud account.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: AppButton(
                  label: 'Import',
                  icon: Icons.file_download_outlined,
                  variant: AppButtonVariant.secondary,
                  expanded: true,
                  onPressed: _busy ? null : () => _run(_import),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: AppButton(
                  label: 'Export',
                  icon: Icons.file_upload_outlined,
                  variant: AppButtonVariant.secondary,
                  expanded: true,
                  onPressed: _busy ? null : () => _run(_export),
                ),
              ),
            ],
          ),
          if (_busy)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: LinearProgressIndicator(
                borderRadius: BorderRadius.circular(4),
              ),
            ),
        ],
      ),
    );
  }
}
