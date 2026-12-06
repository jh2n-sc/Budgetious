import 'package:budgetious/core/widgets/app_button.dart';
import 'package:flutter/material.dart';

import '../../domain/sync_engine.dart';

/// Surfaces rows that differed between local and remote during a merge.
///
/// The merge already resolves conflicts by last-write-wins; this dialog lets
/// the user review which side won and acknowledge the result.
class SyncConflictDialog extends StatefulWidget {
  const SyncConflictDialog({
    super.key,
    required this.conflicts,
    this.onAcknowledge,
  });

  final List<SyncConflict> conflicts;
  final VoidCallback? onAcknowledge;

  @override
  State<SyncConflictDialog> createState() => _SyncConflictDialogState();
}

class _SyncConflictDialogState extends State<SyncConflictDialog> {
  final _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final theme = Theme.of(context);

    return AlertDialog(
      title: const Text('Sync conflicts'),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'These rows changed on both sides. The most recently edited '
              'version was kept.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 320),
              child: Scrollbar(
                controller: _scrollController,
                thumbVisibility: true,
                child: ListView.separated(
                  controller: _scrollController,
                  shrinkWrap: true,
                  physics: const ClampingScrollPhysics(),
                  itemCount: widget.conflicts.length,
                  separatorBuilder: (context, index) =>
                      const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final conflict = widget.conflicts[index];
                    final winnerLabel =
                        conflict.winner == ConflictResolution.keepRemote
                            ? 'remote'
                            : 'local';

                    return Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            conflict.id.isEmpty ? 'Unnamed row' : conflict.id,
                            style: theme.textTheme.titleSmall,
                          ),
                          if (conflict.fileName.isNotEmpty)
                            Text(
                              conflict.fileName,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          const SizedBox(height: 4),
                          Text(
                            'Kept the $winnerLabel version.',
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        AppButton(
          label: 'Got it',
          onPressed: () {
            widget.onAcknowledge?.call();
            Navigator.of(context).pop();
          },
        ),
      ],
    );
  }
}
