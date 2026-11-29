import 'package:budgetious/core/widgets/app_button.dart';
import 'package:budgetious/core/widgets/app_card.dart';
import 'package:budgetious/core/widgets/app_list_tile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/cloud_provider.dart';
import '../providers.dart';

/// Connect/disconnect panel for Google Drive and Dropbox.
///
/// Values and callbacks come from providers; the panel holds no business logic.
/// Cloud state stays in the sync feature and never touches local providers.
class SyncSettingsPanel extends ConsumerWidget {
  const SyncSettingsPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(selectedCloudProviderProvider);
    final controller = ref.read(syncControllerProvider.notifier);
    final connections = <CloudProvider, AsyncValue<bool>>{
      for (final provider in CloudProvider.values)
        provider: ref.watch(cloudConnectionProvider(provider)),
    };

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Cloud accounts',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Text(
            'Sync is optional and only runs when you start it. '
            'Your data stays on this device otherwise.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          for (final provider in CloudProvider.values)
            _ProviderTile(
              provider: provider,
              selected: provider == selected,
              connected: connections[provider]?.valueOrNull,
              onConnect: () => controller.connect(provider),
              onDisconnect: () => controller.disconnect(provider),
            ),
        ],
      ),
    );
  }
}

class _ProviderTile extends StatelessWidget {
  const _ProviderTile({
    super.key,
    required this.provider,
    required this.selected,
    required this.connected,
    required this.onConnect,
    required this.onDisconnect,
  });

  final CloudProvider provider;
  final bool selected;
  final bool? connected;
  final VoidCallback onConnect;
  final VoidCallback onDisconnect;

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
            ? Icons.add_to_drive
            : Icons.cloud_outlined,
      ),
      trailing: isConnected
          ? AppButton(
              label: 'Disconnect',
              variant: AppButtonVariant.tertiary,
              onPressed: onDisconnect,
            )
          : AppButton(
              label: selected ? 'Connect' : 'Use',
              variant: selected
                  ? AppButtonVariant.primary
                  : AppButtonVariant.secondary,
              onPressed: onConnect,
            ),
    );
  }
}
