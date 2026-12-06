import 'package:budgetious/core/platform/app_layout_mode.dart';
import 'package:budgetious/core/platform/directory_picker.dart';
import 'package:budgetious/core/widgets/app_button.dart';
import 'package:budgetious/core/widgets/app_card.dart';
import 'package:budgetious/core/widgets/app_dialog.dart';
import 'package:budgetious/core/widgets/app_loading_indicator.dart';
import 'package:budgetious/features/settings/data/backup_service.dart';
import 'package:budgetious/features/sync/presentation/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../domain/app_settings.dart';
import '../providers.dart';
import '../settings_screen.dart' show SettingsCardTitle, compactSegmented;

/// Pre-sync backup controls plus the list of saved local snapshots.
///
/// Holds only UI state (which action is busy); reading/writing snapshots and
/// packing them into ZIPs stays in `BackupService` and
/// `AppDataArchiveService`, reached through providers.
class BackupSettingsCard extends ConsumerStatefulWidget {
  const BackupSettingsCard({super.key});

  @override
  ConsumerState<BackupSettingsCard> createState() => _BackupSettingsCardState();
}

class _BackupSettingsCardState extends ConsumerState<BackupSettingsCard> {
  /// Snapshot folder name currently being exported, if any.
  String? _exportingSnapshot;

  /// Snapshot folder name currently being deleted, if any.
  String? _deletingSnapshot;

  /// True while `Snapshot now` is running.
  bool _creatingSnapshot = false;

  bool get _busy =>
      _creatingSnapshot ||
      _exportingSnapshot != null ||
      _deletingSnapshot != null;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final settings = ref.watch(settingsControllerProvider);
    final controller = ref.read(settingsControllerProvider.notifier);
    final enabled = settings.backupBeforeSync;
    final isDesktop = ref.watch(appLayoutModeProvider).isDesktop;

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
          const SizedBox(height: 16),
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
          if (isDesktop) ...[
            const SizedBox(height: 16),
            _buildBackupFolderSection(theme, settings),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Saved snapshots',
                  style: theme.textTheme.titleSmall,
                ),
              ),
              AppButton(
                key: const ValueKey('settings-snapshot-now'),
                label: 'Snapshot now',
                icon: Icons.add_circle_outline,
                variant: AppButtonVariant.tertiary,
                onPressed: _busy ? null : () => _createSnapshot(settings),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _buildSnapshotList(theme),
        ],
      ),
    );
  }

  /// Desktop-only chooser for the snapshots folder.
  ///
  /// Mobile keeps the default documents directory, so this section is only
  /// built when the desktop layout is active.
  Widget _buildBackupFolderSection(ThemeData theme, AppSettings settings) {
    final customDir = settings.customBackupDir;
    final caption = customDir ?? 'Not chosen yet (will ask when backing up)';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text('Backup folder', style: theme.textTheme.titleSmall),
            ),
            if (customDir != null)
              IconButton(
                key: const ValueKey('settings-backup-reset-folder'),
                tooltip: 'Use default folder',
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.restart_alt),
                onPressed: _busy ? null : _resetBackupFolder,
              ),
          ],
        ),
        const SizedBox(height: 4),
        Tooltip(
          message: caption,
          child: Text(
            caption,
            key: const ValueKey('settings-backup-folder-path'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        const SizedBox(height: 8),
        AppButton(
          key: const ValueKey('settings-backup-choose-folder'),
          label: 'Choose folder',
          icon: Icons.folder_open_outlined,
          variant: AppButtonVariant.tertiary,
          onPressed: _busy ? null : _chooseBackupFolder,
        ),
      ],
    );
  }

  Widget _buildSnapshotList(ThemeData theme) {
    final snapshots = ref.watch(backupSnapshotsProvider);

    return snapshots.when(
      loading: () => const Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: AppLoadingIndicator(size: 20),
      ),
      // A test or an unsupported platform has no path_provider, so a failure
      // stays a quiet caption instead of a red error block.
      error: (_, __) => Text(
        'Could not load snapshots.',
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
      data: (list) {
        if (list.isEmpty) {
          return Text(
            'No snapshots yet. Snapshots are created automatically before '
            'cloud syncs and ZIP imports.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final snapshot in list) _buildSnapshotTile(theme, snapshot),
          ],
        );
      },
    );
  }

  Widget _buildSnapshotTile(ThemeData theme, BackupSnapshot snapshot) {
    final subtitle = snapshot.fileCount > 0
        ? '${snapshot.fileCount} table(s)'
        : snapshot.name;

    return ListTile(
      key: ValueKey('snapshot-${snapshot.name}'),
      contentPadding: EdgeInsets.zero,
      dense: true,
      visualDensity: VisualDensity.compact,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      leading: Icon(
        Icons.history,
        size: 20,
        color: theme.colorScheme.onSurfaceVariant,
      ),
      title: Text(
        DateFormat.yMMMd().add_jm().format(snapshot.createdAt.toLocal()),
        style: theme.textTheme.bodyMedium,
      ),
      subtitle: Text(subtitle, style: theme.textTheme.bodySmall),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            key: ValueKey('snapshot-export-${snapshot.name}'),
            tooltip: 'Export snapshot',
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.file_upload_outlined),
            onPressed: _busy ? null : () => _exportSnapshot(snapshot),
          ),
          const SizedBox(width: 4),
          IconButton(
            key: ValueKey('snapshot-delete-${snapshot.name}'),
            tooltip: 'Delete snapshot',
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.delete_outline),
            onPressed: _busy ? null : () => _deleteSnapshot(snapshot),
          ),
        ],
      ),
    );
  }

  /// Lets the user pick (and remember) the snapshots folder.
  Future<void> _chooseBackupFolder() async {
    final settings = ref.read(settingsControllerProvider);
    final picked = await ref.read(directoryPickerProvider).pickDirectory(
          dialogTitle: 'Choose backup folder',
          initialDirectory: settings.customBackupDir,
        );
    if (!mounted || picked == null || picked.trim().isEmpty) {
      return;
    }
    await ref
        .read(settingsControllerProvider.notifier)
        .setCustomBackupDir(picked);
    ref.invalidate(backupSnapshotsProvider);
  }

  /// Clears the custom folder so snapshots return to the app directory.
  Future<void> _resetBackupFolder() async {
    await ref
        .read(settingsControllerProvider.notifier)
        .setCustomBackupDir(null);
    ref.invalidate(backupSnapshotsProvider);
  }

  Future<void> _createSnapshot(AppSettings settings) async {
    if (_busy) {
      return;
    }
    final messenger = ScaffoldMessenger.of(context);

    // On desktop the folder is chosen once, on the first snapshot, instead of
    // silently writing into the app documents directory.
    if (ref.read(appLayoutModeProvider).isDesktop &&
        settings.customBackupDir == null) {
      final picked = await ref
          .read(directoryPickerProvider)
          .pickDirectory(dialogTitle: 'Choose backup folder');
      if (picked == null || picked.trim().isEmpty) {
        messenger.showSnackBar(
          const SnackBar(content: Text('Backup cancelled.')),
        );
        return;
      }
      await ref
          .read(settingsControllerProvider.notifier)
          .setCustomBackupDir(picked);
      if (!mounted) {
        return;
      }
    }

    setState(() => _creatingSnapshot = true);
    try {
      final snapshot = await _snapshot(settings);
      ref.invalidate(backupSnapshotsProvider);
      if (!mounted) {
        return;
      }
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            snapshot == null
                ? 'No local data to snapshot yet.'
                : 'Snapshot created.',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) {
        return;
      }
      messenger.showSnackBar(
        SnackBar(content: Text('Snapshot failed: $error')),
      );
    } finally {
      if (mounted) {
        setState(() => _creatingSnapshot = false);
      }
    }
  }

  /// Snapshots the local CSVs, carrying the synced preferences with them.
  ///
  /// Only a real customization is written as `settings.json` beside the CSVs;
  /// a snapshot of untouched defaults gains nothing from a settings file, and
  /// the restore path re-creates those defaults anyway.
  Future<BackupSnapshot?> _snapshot(AppSettings settings) {
    final service = ref.read(backupServiceProvider);
    final synced = settings.syncedSettings;
    if (!synced.hasNonDefaultValues) {
      return service.createSnapshot(
        strategy: settings.backupStrategy,
        maxCount: settings.backupMaxCount,
      );
    }
    return service.createSnapshot(
      strategy: settings.backupStrategy,
      maxCount: settings.backupMaxCount,
      settings: synced,
    );
  }

  Future<void> _deleteSnapshot(BackupSnapshot snapshot) async {
    if (_busy) {
      return;
    }
    final formattedTime = DateFormat.yMMMd().add_jm().format(
          snapshot.createdAt.toLocal(),
        );
    final confirmed = await AppDialog.confirm(
      context: context,
      title: 'Delete snapshot?',
      message: 'Delete the snapshot from $formattedTime? This cannot be '
          'undone.',
      confirmLabel: 'Delete',
    );
    if (confirmed != true || !mounted) {
      return;
    }
    setState(() => _deletingSnapshot = snapshot.name);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(backupServiceProvider).deleteSnapshot(snapshot);
      ref.invalidate(backupSnapshotsProvider);
      if (!mounted) {
        return;
      }
      messenger.showSnackBar(
        const SnackBar(content: Text('Snapshot deleted.')),
      );
    } catch (error) {
      if (!mounted) {
        return;
      }
      messenger.showSnackBar(SnackBar(content: Text('Delete failed: $error')));
    } finally {
      if (mounted) {
        setState(() => _deletingSnapshot = null);
      }
    }
  }

  Future<void> _exportSnapshot(BackupSnapshot snapshot) async {
    if (_busy) {
      return;
    }
    setState(() => _exportingSnapshot = snapshot.name);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final path = await ref
          .read(appDataArchiveServiceProvider)
          .exportSnapshot(snapshot);
      if (!mounted) {
        return;
      }
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            path == null ? 'Export cancelled.' : 'Exported snapshot to $path',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) {
        return;
      }
      messenger.showSnackBar(SnackBar(content: Text('Export failed: $error')));
    } finally {
      if (mounted) {
        setState(() => _exportingSnapshot = null);
      }
    }
  }
}
