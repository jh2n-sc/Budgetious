import 'package:flutter/material.dart';

import '../../domain/sync_status.dart';

/// Compact indicator for [SyncStatus]: offline / syncing / synced / error.
class SyncStatusBadge extends StatelessWidget {
  const SyncStatusBadge({super.key, required this.status});

  final SyncStatus status;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (IconData icon, String label, Color color) = switch (status) {
      SyncStatus.idle => (
          Icons.cloud_queue_outlined,
          'Not synced',
          scheme.onSurfaceVariant,
        ),
      SyncStatus.syncing => (
          Icons.cloud_sync_outlined,
          'Syncing',
          scheme.tertiary,
        ),
      SyncStatus.synced => (
          Icons.cloud_done_outlined,
          'Synced',
          scheme.primary,
        ),
      SyncStatus.offline => (
          Icons.cloud_off_outlined,
          'Offline',
          scheme.secondary,
        ),
      SyncStatus.error => (Icons.error_outline, 'Sync error', scheme.error),
    };

    return Semantics(
      label: label,
      child: Container(
        padding: const EdgeInsetsDirectional.fromSTEB(10, 6, 12, 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: color),
            const SizedBox(width: 6),
            Text(
              label,
              style: Theme.of(context)
                  .textTheme
                  .labelMedium
                  ?.copyWith(color: color),
            ),
          ],
        ),
      ),
    );
  }
}
