import 'package:budgetious/core/widgets/app_button.dart';
import 'package:budgetious/core/widgets/app_card.dart';
import 'package:budgetious/features/budgets/presentation/providers.dart';
import 'package:budgetious/features/expenses/presentation/providers.dart';
import 'package:budgetious/features/goals/presentation/providers.dart';
import 'package:budgetious/features/savings/presentation/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../sync/data/csv_archive_service.dart';
import '../../../sync/presentation/providers.dart';

/// Whole-app `.zip` export/import covering every synced table.
///
/// Keeps the historical [BudgetDataCard] name so `SettingsScreen` needs no
/// change; the card is backed by [AppDataArchiveService].
class BudgetDataCard extends ConsumerStatefulWidget {
  const BudgetDataCard({super.key});

  @override
  ConsumerState<BudgetDataCard> createState() => _BudgetDataCardState();
}

class _BudgetDataCardState extends ConsumerState<BudgetDataCard> {
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('App data', style: theme.textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(
            'Export your entire app to a single .zip file, or import one to '
            'restore all your budgets, expenses, categories, savings, goals '
            'and history.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: AppButton(
                  label: 'Import ZIP',
                  icon: Icons.file_download_outlined,
                  expanded: true,
                  onPressed: _busy ? null : _importBundle,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: AppButton(
                  label: 'Export ZIP',
                  icon: Icons.file_upload_outlined,
                  variant: AppButtonVariant.secondary,
                  expanded: true,
                  onPressed: _busy ? null : _exportBundle,
                ),
              ),
            ],
          ),
          if (_busy)
            const Padding(
              padding: EdgeInsets.only(top: 12),
              child: LinearProgressIndicator(),
            ),
        ],
      ),
    );
  }

  Future<void> _exportBundle() async {
    if (_busy) {
      return;
    }
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final path = await ref.read(appDataArchiveServiceProvider).exportBundle();
      if (!mounted) {
        return;
      }
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            path == null ? 'Export cancelled.' : 'Exported app data to $path',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) {
        return;
      }
      messenger.showSnackBar(
        SnackBar(content: Text('Export failed: $error')),
      );
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _importBundle() async {
    if (_busy) {
      return;
    }
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    final service = ref.read(appDataArchiveServiceProvider);

    BundleImportPreview? preview;
    try {
      preview = await service.pickBundleForPreview();
    } catch (error) {
      if (!mounted) {
        return;
      }
      messenger.showSnackBar(
        SnackBar(content: Text('Could not read ZIP: $error')),
      );
      setState(() => _busy = false);
      return;
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }

    if (preview == null || !mounted) {
      return;
    }

    final replaceExisting = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => _ImportPreviewDialog(preview: preview!),
    );
    if (replaceExisting == null || !mounted) {
      return;
    }

    setState(() => _busy = true);
    try {
      final summary = await service.applyImportedBundle(
        preview.bundle,
        replaceExisting: replaceExisting,
      );
      _invalidateDataProviders();
      if (!mounted) {
        return;
      }
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Imported app data (${summary.total} row(s))',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) {
        return;
      }
      messenger.showSnackBar(
        SnackBar(content: Text('Import failed: $error')),
      );
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  void _invalidateDataProviders() {
    ref
      ..invalidate(budgetListProvider)
      ..invalidate(spentByBudgetProvider)
      ..invalidate(budgetSummariesProvider)
      ..invalidate(expenseListProvider)
      ..invalidate(expenseCategoriesProvider)
      ..invalidate(expenseBudgetLabelsProvider)
      ..invalidate(categoryListProvider)
      ..invalidate(savingsPotsProvider)
      ..invalidate(savingsTransactionsProvider)
      ..invalidate(availableLeftoverProvider)
      ..invalidate(goalForMonthProvider)
      ..invalidate(budgetCreditsProvider);
  }
}

/// Human-readable table names shown in the import preview.
const Map<String, String> _tableLabels = {
  'budgets.csv': 'Budgets',
  'expenses.csv': 'Expenses',
  'categories.csv': 'Categories',
  'savings.csv': 'Savings pots',
  'savings_transactions.csv': 'Savings history',
  'goals.csv': 'Goals',
  'leftovers.csv': 'Leftover pool',
  'budget_credits.csv': 'Budget credits',
};

/// Confirmation dialog summarising the ZIP contents with a Merge/Replace mode.
class _ImportPreviewDialog extends StatefulWidget {
  const _ImportPreviewDialog({required this.preview});

  final BundleImportPreview preview;

  @override
  State<_ImportPreviewDialog> createState() => _ImportPreviewDialogState();
}

class _ImportPreviewDialogState extends State<_ImportPreviewDialog> {
  bool _replace = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final counts = widget.preview.rowCounts;

    return AlertDialog(
      title: const Text('Import app data'),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'This .zip contains:',
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 8),
              for (final entry in _tableLabels.entries)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    children: [
                      Expanded(child: Text(entry.value)),
                      Text('${counts[entry.key] ?? 0}'),
                    ],
                  ),
                ),
              const SizedBox(height: 16),
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment<bool>(value: false, label: Text('Merge')),
                  ButtonSegment<bool>(value: true, label: Text('Replace')),
                ],
                selected: {_replace},
                onSelectionChanged: (selection) {
                  setState(() => _replace = selection.first);
                },
              ),
              const SizedBox(height: 8),
              Text(
                _replace
                    ? 'Replace overwrites your current data with the file.'
                    : 'Merge adds new rows and keeps your current data.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: widget.preview.isEmpty
              ? null
              : () => Navigator.of(context).pop(_replace),
          child: const Text('Import'),
        ),
      ],
    );
  }
}
