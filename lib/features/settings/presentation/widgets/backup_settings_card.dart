import 'package:budgetious/core/widgets/app_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/app_settings.dart';
import '../providers.dart';
import '../settings_screen.dart' show SettingsCardTitle, compactSegmented;

/// Pre-sync backup controls: on/off, strategy, and retained snapshot count.
class BackupSettingsCard extends ConsumerWidget {
  const BackupSettingsCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final settings = ref.watch(settingsControllerProvider);
    final controller = ref.read(settingsControllerProvider.notifier);
    final enabled = settings.backupBeforeSync;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SettingsCardTitle(
            icon: Icons.backup_outlined,
            title: 'Local backups',
            background: theme.colorScheme.tertiaryContainer,
            foreground: theme.colorScheme.onTertiaryContainer,
          ),
          const SizedBox(height: 4),
          Text(
            'Snapshot your CSV files before each cloud sync so a merge can '
            'never cost you local data.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            key: const ValueKey('settings-backup-enabled'),
            contentPadding: EdgeInsets.zero,
            title: const Text('Back up before sync'),
            value: enabled,
            onChanged: (value) =>
                controller.setBackupBeforeSync(enabled: value),
          ),
          const Divider(),
          Text('Strategy', style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          compactSegmented<BackupStrategy>(
            key: const ValueKey('settings-backup-strategy'),
            segments: const [
              ButtonSegment<BackupStrategy>(
                value: BackupStrategy.timestamped,
                icon: Icon(Icons.history),
                label: Text('Timestamped'),
              ),
              ButtonSegment<BackupStrategy>(
                value: BackupStrategy.single,
                icon: Icon(Icons.filter_1),
                label: Text('Latest only'),
              ),
            ],
            selected: {settings.backupStrategy},
            onSelectionChanged: enabled
                ? (selection) => controller.setBackupStrategy(selection.first)
                : null,
          ),
          const SizedBox(height: 16),
          Text('Keep backups', style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          DropdownButton<int>(
            key: const ValueKey('settings-backup-max-count'),
            value: settings.backupMaxCount,
            isExpanded: true,
            onChanged:
                enabled && settings.backupStrategy == BackupStrategy.timestamped
                    ? (value) {
                        if (value != null) {
                          controller.setBackupMaxCount(value);
                        }
                      }
                    : null,
            items: [
              for (final count in supportedBackupCounts)
                DropdownMenuItem<int>(
                  value: count,
                  child: Text(count == 1 ? '1 snapshot' : '$count snapshots'),
                ),
            ],
          ),
          if (!enabled)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'Backups are off; nothing is snapshotted before syncing.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
