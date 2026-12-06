import 'package:budgetious/core/platform/app_layout_mode.dart';
import 'package:budgetious/core/widgets/app_button.dart';
import 'package:budgetious/core/widgets/app_card.dart';
import 'package:budgetious/core/widgets/app_list_tile.dart';
import 'package:budgetious/features/settings/presentation/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../settings/presentation/settings_screen.dart'
    show SettingsCardTitle;
import '../../domain/cloud_provider.dart';
import '../providers.dart';

/// Connect/disconnect panel for the local folder and the OAuth cloud accounts.
///
/// Values and callbacks come from providers; the panel holds no business logic.
/// Cloud state stays in the sync feature and never touches local providers.
///
/// Desktop additionally offers a plain local-folder target, for users who
/// already run a Dropbox, Google Drive, OneDrive or Syncthing client and would
/// rather point Budgetious at that synced directory. Mobile keeps the original
/// OAuth-only layout.
class SyncSettingsPanel extends ConsumerWidget {
  const SyncSettingsPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isDesktop = ref.watch(appLayoutModeProvider).isDesktop;
    final selected = ref.watch(selectedCloudProviderProvider);
    final controller = ref.read(syncControllerProvider.notifier);
    final oauthProviders = CloudProvider.values
        .where((provider) => provider.isOAuth)
        .toList(growable: false);
    final connections = <CloudProvider, AsyncValue<bool>>{
      for (final provider in oauthProviders)
        provider: ref.watch(cloudConnectionProvider(provider)),
    };

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (isDesktop) ...[
            _LocalFolderSection(
              selectedProvider: selected,
              controller: controller,
            ),
            const Divider(height: 32),
          ],
          SettingsCardTitle(
            icon: Icons.cloud_outlined,
            title: 'Cloud accounts',
            background: theme.colorScheme.tertiaryContainer,
            foreground: theme.colorScheme.onTertiaryContainer,
          ),
          const SizedBox(height: 8),
          Text(
            'Sync is optional and only runs when you start it. '
            'Your data stays on this device otherwise.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          for (final provider in oauthProviders)
            _ProviderTile(
              provider: provider,
              selected: provider == selected,
              connected: connections[provider]?.valueOrNull,
              onConnect: () => controller.connect(provider),
              onDisconnect: () => controller.disconnect(provider),
              onSelect: () => controller.selectProvider(provider),
              allowSelect: isDesktop,
            ),
        ],
      ),
    );
  }
}

/// Desktop-only section: pick a folder another desktop client already syncs.
class _LocalFolderSection extends ConsumerWidget {
  const _LocalFolderSection({
    required this.selectedProvider,
    required this.controller,
  });

  final CloudProvider selectedProvider;
  final SyncController controller;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final path = ref.watch(
      settingsControllerProvider.select(
        (settings) => settings.localSyncFolderPath,
      ),
    );
    final connected = ref
            .watch(cloudConnectionProvider(CloudProvider.localFolder))
            .valueOrNull ??
        false;
    final isActive = selectedProvider == CloudProvider.localFolder;
    final hasPath = path != null && path.trim().isNotEmpty;
    final statusLabel = !hasPath
        ? 'No folder selected'
        : isActive
            ? 'Active'
            : 'Configured (not selected)';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SettingsCardTitle(
          icon: Icons.folder_open_outlined,
          title: 'Local folder sync',
          background: theme.colorScheme.secondaryContainer,
          foreground: theme.colorScheme.onSecondaryContainer,
        ),
        const SizedBox(height: 8),
        Text(
          'Already syncing with the Dropbox, Google Drive, OneDrive or '
          'Syncthing desktop client? Pick that synced folder and Budgetious '
          'will use it directly — no account connection needed.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Icon(
              Icons.folder_open_outlined,
              size: 18,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Tooltip(
                message: hasPath ? path : 'No folder selected',
                child: Text(
                  hasPath ? path : 'No folder selected',
                  key: const ValueKey('sync-local-folder-path'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Text(
              statusLabel,
              key: const ValueKey('sync-local-folder-status'),
              style: theme.textTheme.bodySmall?.copyWith(
                color: isActive && hasPath
                    ? theme.colorScheme.primary
                    : theme.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (!hasPath || !connected)
              KeyedSubtree(
                key: const ValueKey('sync-local-folder-choose'),
                child: AppButton(
                  label: hasPath ? 'Choose folder again' : 'Choose folder',
                  variant: AppButtonVariant.primary,
                  onPressed: controller.connectLocalFolder,
                ),
              )
            else ...[
              KeyedSubtree(
                key: const ValueKey('sync-local-folder-change'),
                child: AppButton(
                  label: 'Change',
                  variant: AppButtonVariant.secondary,
                  onPressed: controller.connectLocalFolder,
                ),
              ),
              if (!isActive)
                KeyedSubtree(
                  key: const ValueKey('sync-local-folder-select'),
                  child: AppButton(
                    label: 'Use',
                    variant: AppButtonVariant.primary,
                    onPressed: () =>
                        controller.selectProvider(CloudProvider.localFolder),
                  ),
                ),
              KeyedSubtree(
                key: const ValueKey('sync-local-folder-disconnect'),
                child: AppButton(
                  label: 'Disconnect',
                  variant: AppButtonVariant.tertiary,
                  onPressed: controller.disconnectLocalFolder,
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

class _ProviderTile extends StatelessWidget {
  const _ProviderTile({
    required this.provider,
    required this.selected,
    required this.connected,
    required this.onConnect,
    required this.onDisconnect,
    required this.onSelect,
    required this.allowSelect,
  });

  final CloudProvider provider;
  final bool selected;
  final bool? connected;
  final VoidCallback onConnect;
  final VoidCallback onDisconnect;

  /// Switches the active sync target; the mobile layout never shows it.
  final VoidCallback onSelect;

  /// Desktop only: lets a connected, unselected tile be switched to.
  final bool allowSelect;

  @override
  Widget build(BuildContext context) {
    final isConnected = connected ?? false;

    return AppListTile(
      title: provider.label,
      subtitle: switch (connected) {
        null => 'Checking connection…',
        true => selected ? 'Connected' : 'Connected (not selected)',
        false => 'Not connected',
      },
      leading: Icon(
        provider == CloudProvider.googleDrive
            ? Icons.cloud_queue_outlined
            : Icons.cloud_outlined,
      ),
      onTap: allowSelect && isConnected && !selected ? onSelect : null,
      trailing: isConnected
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (allowSelect && !selected)
                  AppButton(
                    label: 'Use',
                    variant: AppButtonVariant.secondary,
                    onPressed: onSelect,
                  ),
                AppButton(
                  label: 'Disconnect',
                  variant: AppButtonVariant.tertiary,
                  onPressed: onDisconnect,
                ),
              ],
            )
          : AppButton(
              label: 'Connect',
              variant: AppButtonVariant.primary,
              onPressed: onConnect,
            ),
    );
  }
}
