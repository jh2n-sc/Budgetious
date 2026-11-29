import 'package:budgetious/core/widgets/app_button.dart';
import 'package:budgetious/core/widgets/app_card.dart';
import 'package:budgetious/core/widgets/app_empty_state.dart';
import 'package:budgetious/core/widgets/app_loading_indicator.dart';
import 'package:budgetious/core/widgets/tag_chip.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../domain/sync_status.dart';
import 'providers.dart';
import 'widgets/sync_conflict_dialog.dart';
import 'widgets/sync_settings_panel.dart';
import 'widgets/sync_status_badge.dart';

/// Optional, user-triggered cloud sync for the local CSV files.
class SyncScreen extends ConsumerWidget {
  const SyncScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final syncState = ref.watch(syncControllerProvider);
    final controller = ref.read(syncControllerProvider.notifier);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Sync'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: SyncStatusBadge(status: syncState.status),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _StatusCard(
              state: syncState,
              onSyncNow: syncState.status.isBusy ? null : controller.syncNow,
            ),
            if (syncState.conflicts.isNotEmpty) ...[
              const SizedBox(height: 12),
              AppCard(
                onTap: () => showDialog<void>(
                  context: context,
                  builder: (context) => SyncConflictDialog(
                    conflicts: syncState.conflicts,
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${syncState.conflicts.length} conflict(s) resolved '
                        'by the most recent edit.',
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                    const Icon(Icons.chevron_right),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),
            const SyncSettingsPanel(),
            const SizedBox(height: 16),
            if (syncState.status == SyncStatus.offline)
              const AppEmptyState(
                title: 'Working offline',
                message:
                    'Your budgets and expenses are safe on this device. '
                    'Connect a cloud account and tap Sync now when you are '
                    'ready.',
                icon: Icons.cloud_off_outlined,
              ),
          ],
        ),
      ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({super.key, required this.state, required this.onSyncNow});

  final SyncState state;
  final VoidCallback? onSyncNow;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lastSyncedAt = state.lastSyncedAt;
    final lastSyncedLabel = lastSyncedAt == null
        ? 'Never synced'
        : 'Last synced ${DateFormat.yMMMd().add_jm().format(lastSyncedAt)}';

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SyncStatusBadge(status: state.status),
              const Spacer(),
              if (state.status == SyncStatus.syncing)
                const AppLoadingIndicator(size: 18),
            ],
          ),
          const SizedBox(height: 12),
          Text(lastSyncedLabel, style: theme.textTheme.bodyMedium),
          if (state.message != null) ...[
            const SizedBox(height: 8),
            TagChip(label: state.message!),
          ],
          const SizedBox(height: 16),
          AppButton(
            label: state.status == SyncStatus.syncing
                ? 'Syncing…'
                : 'Sync now',
            icon: Icons.sync,
            expanded: true,
            onPressed: state.status == SyncStatus.syncing ? null : onSyncNow,
          ),
        ],
      ),
    );
  }
}
