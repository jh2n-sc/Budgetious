import 'package:budgetious/core/platform/app_layout_mode.dart';
import 'package:budgetious/core/widgets/app_card.dart';
import 'package:budgetious/core/widgets/currency_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../sync/presentation/widgets/sync_section.dart';
import '../domain/app_settings.dart';
import 'desktop_settings_screen.dart';
import 'providers.dart';
import 'widgets/backup_settings_card.dart';
import 'widgets/budget_data_card.dart';
import 'widgets/category_manager_card.dart';

/// Compact segmented-button style: smaller labels (12sp) and icons so the
/// segments fit on one line even on narrow phones and at larger text scales.
SegmentedButton<T> compactSegmented<T>({
  required List<ButtonSegment<T>> segments,
  required Set<T> selected,
  ValueChanged<Set<T>>? onSelectionChanged,
  Key? key,
}) {
  return SegmentedButton<T>(
    key: key,
    segments: segments,
    selected: selected,
    onSelectionChanged: onSelectionChanged,
    style: const ButtonStyle(
      textStyle: WidgetStatePropertyAll(TextStyle(fontSize: 12)),
      iconSize: WidgetStatePropertyAll(16.0),
      visualDensity: VisualDensity(horizontal: -2, vertical: -2),
      padding: WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      ),
    ),
  );
}

/// Card title with a soft colored leading icon badge, keeping the Settings
/// screen lively and scannable without changing labels or actions.
class SettingsCardTitle extends StatelessWidget {
  const SettingsCardTitle({
    super.key,
    required this.icon,
    required this.title,
    required this.background,
    required this.foreground,
  });

  final IconData icon;
  final String title;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 18, color: foreground),
        ),
        const SizedBox(width: 10),
        Flexible(
          child: Text(title, style: Theme.of(context).textTheme.titleMedium),
        ),
      ],
    );
  }
}

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Linux/Windows render the sub-tabbed web-app workspace; iOS/Android keep
    // the original single-column stack untouched.
    if (ref.watch(appLayoutModeProvider).isDesktop) {
      return const DesktopSettingsScreen();
    }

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
                  SettingsCardTitle(
                    icon: Icons.payments_outlined,
                    title: 'Currency',
                    background: theme.colorScheme.primaryContainer,
                    foreground: theme.colorScheme.onPrimaryContainer,
                  ),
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
                  SettingsCardTitle(
                    icon: Icons.palette_outlined,
                    title: 'Appearance',
                    background: theme.colorScheme.tertiaryContainer,
                    foreground: theme.colorScheme.onTertiaryContainer,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Choose whether Budgetious follows the system theme.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 16),
                  compactSegmented<ThemeMode>(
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
            const SizedBox(height: 16),
            const BudgetDataCard(),
            const SizedBox(height: 16),
            _MonthStartDayCard(settings: settings),
            const SizedBox(height: 24),
            Padding(
              padding: const EdgeInsetsDirectional.only(bottom: 8),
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

/// Picker for the starting day of the budget month (1-31). Start days beyond
/// a month's length (29-31 in February, 31 in 30-day months) are clamped to
/// that month's last day; leap years are handled the same way.
class _MonthStartDayCard extends ConsumerWidget {
  const _MonthStartDayCard({required this.settings});

  final AppSettings settings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final controller = ref.read(settingsControllerProvider.notifier);
    final day = settings.monthStartDay;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SettingsCardTitle(
            icon: Icons.calendar_month_outlined,
            title: 'Starting day of the month',
            background: theme.colorScheme.primaryContainer,
            foreground: theme.colorScheme.onPrimaryContainer,
          ),
          const SizedBox(height: 4),
          Text(
            'Day each new budget month begins. The dashboard resets for the '
            'new month while previous months stay available via the month '
            'selector on Home.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          DropdownButton<int>(
            key: const ValueKey('settings-month-start-day'),
            value: day,
            isExpanded: true,
            items: [
              for (var d = minMonthStartDay; d <= maxMonthStartDay; d++)
                DropdownMenuItem<int>(
                  value: d,
                  child: Text(d == 1 ? '1st (calendar month)' : _ordinal(d)),
                ),
            ],
            onChanged: (value) {
              if (value != null) {
                controller.setMonthStartDay(value);
              }
            },
          ),
        ],
      ),
    );
  }

  String _ordinal(int day) {
    if (day >= 11 && day <= 13) {
      return '${day}th';
    }
    return switch (day % 10) {
      1 => '${day}st',
      2 => '${day}nd',
      3 => '${day}rd',
      _ => '${day}th',
    };
  }
}
