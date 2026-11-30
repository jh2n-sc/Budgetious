import 'package:budgetious/core/widgets/app_card.dart';
import 'package:budgetious/core/widgets/currency_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../sync/presentation/widgets/sync_section.dart';
import '../domain/app_settings.dart';
import 'providers.dart';
import 'widgets/backup_settings_card.dart';
import 'widgets/category_manager_card.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsControllerProvider);
    final controller = ref.read(settingsControllerProvider.notifier);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Currency', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text(
                    'Amounts throughout the app use the selected currency.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButton<String>(
                    key: const ValueKey('settings-currency-dropdown'),
                    value: settings.currencyCode,
                    isExpanded: true,
                    items: [
                      for (final code in supportedCurrencyCodes)
                        DropdownMenuItem<String>(
                          value: code,
                          child: Text(
                            '$code  ${currencySymbol(code)}  '
                            '${currencyDisplayNames[code] ?? ''}',
                          ),
                        ),
                    ],
                    onChanged: (code) {
                      if (code != null) {
                        controller.setCurrencyCode(code);
                      }
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Appearance', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text(
                    'Choose whether Budgetious follows the system theme.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 16),
                  SegmentedButton<ThemeMode>(
                    key: const ValueKey('settings-theme-selector'),
                    segments: const [
                      ButtonSegment<ThemeMode>(
                        value: ThemeMode.system,
                        icon: Icon(Icons.brightness_auto_outlined),
                        label: Text('System'),
                      ),
                      ButtonSegment<ThemeMode>(
                        value: ThemeMode.light,
                        icon: Icon(Icons.light_mode_outlined),
                        label: Text('Light'),
                      ),
                      ButtonSegment<ThemeMode>(
                        value: ThemeMode.dark,
                        icon: Icon(Icons.dark_mode_outlined),
                        label: Text('Dark'),
                      ),
                    ],
                    selected: {settings.themeMode},
                    onSelectionChanged: (selection) {
                      controller.setThemeMode(selection.first);
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            const CategoryManagerCard(),
            const SizedBox(height: 24),
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 8),
              child: Text('Sync', style: theme.textTheme.titleLarge),
            ),
            const SyncSection(),
            const SizedBox(height: 16),
            const BackupSettingsCard(),
          ],
        ),
      ),
    );
  }
}
