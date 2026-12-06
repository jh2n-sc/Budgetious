import 'package:budgetious/app/theme.dart';
import 'package:budgetious/core/platform/desktop_window_service.dart';
import 'package:budgetious/core/widgets/app_card.dart';
import 'package:budgetious/core/widgets/currency_text.dart';
import 'package:budgetious/core/widgets/desktop/desktop_page_header.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../sync/presentation/widgets/sync_section.dart';
import '../domain/app_settings.dart';
import 'providers.dart';
import 'settings_screen.dart' show SettingsCardTitle, compactSegmented;
import 'widgets/backup_settings_card.dart';
import 'widgets/budget_data_card.dart';
import 'widgets/category_manager_card.dart';

/// The four web-app sections of the desktop Settings workspace.
enum DesktopSettingsTab { general, categories, sync, backups }

/// Which sub-navigation tab the desktop Settings workspace shows.
final desktopSettingsTabProvider = StateProvider<DesktopSettingsTab>(
  (ref) => DesktopSettingsTab.general,
);

/// Yubico-style desktop Settings workspace: a page header, a sub-navigation tab
/// row (General | Categories | Cloud Sync | Data & Backups) and a centred,
/// width-constrained scrolling panel.
///
/// Every card is the same widget the mobile screen uses, so preferences,
/// categories, cloud sync and backups read and write the identical providers;
/// only the arrangement differs.
class DesktopSettingsScreen extends ConsumerWidget {
  const DesktopSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tab = ref.watch(desktopSettingsTabProvider);

    return Scaffold(
      backgroundColor: DesktopSurfaceTokens.of(context).canvasBackground,
      body: Column(
        children: [
          const DesktopPageHeader(
            title: 'Settings',
            subtitle:
                'Preferences, categories, cloud sync, and local CSV backups',
          ),
          _DesktopSettingsTabBar(
            selected: tab,
            onSelected: (next) =>
                ref.read(desktopSettingsTabProvider.notifier).state = next,
          ),
          Expanded(
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1040),
                child: SizedBox(
                  width: double.infinity,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: switch (tab) {
                      DesktopSettingsTab.general => const _GeneralTab(),
                      DesktopSettingsTab.categories =>
                        const CategoryManagerCard(),
                      DesktopSettingsTab.sync => const SyncSection(),
                      DesktopSettingsTab.backups => const _BackupsTab(),
                    },
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Flush-left tab row with a subtle bottom border, mirroring the sidebar's
/// stadium selection language.
///
/// The row adapts to the workspace width: with room to spare (>= [_labelsAbove])
/// each tab shows its icon and label; on narrower windows the tabs collapse to
/// icon-only pills with tooltips, so all four stay fully visible and the row
/// never scrolls or clips.
class _DesktopSettingsTabBar extends StatelessWidget {
  const _DesktopSettingsTabBar({
    required this.selected,
    required this.onSelected,
  });

  /// Workspace width at or above which tabs show their labels.
  static const _labelsAbove = 760.0;

  final DesktopSettingsTab selected;
  final ValueChanged<DesktopSettingsTab> onSelected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return LayoutBuilder(
      builder: (context, constraints) {
        final showLabels = constraints.maxWidth >= _labelsAbove;

        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: scheme.outlineVariant.withValues(alpha: 0.45),
              ),
            ),
          ),
          // A `Wrap` (not a scrolling row) keeps every tab reachable without
          // clipping at any supported width.
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _DesktopSettingsTabButton(
                key: const ValueKey('desktop-settings-tab-general'),
                icon: Icons.tune_outlined,
                selectedIcon: Icons.tune,
                label: 'General',
                tab: DesktopSettingsTab.general,
                selected: selected,
                showLabel: showLabels,
                onSelected: onSelected,
              ),
              _DesktopSettingsTabButton(
                key: const ValueKey('desktop-settings-tab-categories'),
                icon: Icons.category_outlined,
                selectedIcon: Icons.category,
                label: 'Categories',
                tab: DesktopSettingsTab.categories,
                selected: selected,
                showLabel: showLabels,
                onSelected: onSelected,
              ),
              _DesktopSettingsTabButton(
                key: const ValueKey('desktop-settings-tab-sync'),
                icon: Icons.cloud_sync_outlined,
                selectedIcon: Icons.cloud_sync,
                label: 'Cloud Sync',
                tab: DesktopSettingsTab.sync,
                selected: selected,
                showLabel: showLabels,
                onSelected: onSelected,
              ),
              _DesktopSettingsTabButton(
                key: const ValueKey('desktop-settings-tab-backups'),
                icon: Icons.folder_zip_outlined,
                selectedIcon: Icons.folder_zip,
                label: 'Data & Backups',
                tab: DesktopSettingsTab.backups,
                selected: selected,
                showLabel: showLabels,
                onSelected: onSelected,
              ),
            ],
          ),
        );
      },
    );
  }
}

class _DesktopSettingsTabButton extends StatelessWidget {
  const _DesktopSettingsTabButton({
    super.key,
    required this.icon,
    required this.selectedIcon,
    required this.label,
    required this.tab,
    required this.selected,
    required this.showLabel,
    required this.onSelected,
  });

  final IconData icon;

  /// Filled counterpart of [icon], drawn while the tab is selected.
  final IconData selectedIcon;
  final String label;
  final DesktopSettingsTab tab;
  final DesktopSettingsTab selected;

  /// When false the tab renders as an icon-only pill labelled by a tooltip.
  final bool showLabel;

  final ValueChanged<DesktopSettingsTab> onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isSelected = tab == selected;
    final foreground =
        isSelected ? scheme.onPrimaryContainer : scheme.onSurfaceVariant;

    final content = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(isSelected ? selectedIcon : icon, size: 18, color: foreground),
        if (showLabel) ...[
          const SizedBox(width: 8),
          Text(
            label,
            style: theme.textTheme.labelLarge?.copyWith(
              color: foreground,
              fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
            ),
          ),
        ],
      ],
    );

    final pill = Material(
      color: isSelected ? scheme.primaryContainer : Colors.transparent,
      borderRadius: BorderRadius.circular(999),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => onSelected(tab),
        borderRadius: BorderRadius.circular(999),
        child: Padding(
          padding: showLabel
              ? const EdgeInsetsDirectional.fromSTEB(12, 10, 14, 10)
              : const EdgeInsets.all(10),
          child: content,
        ),
      ),
    );

    return showLabel
        ? pill
        : Tooltip(
            message: label,
            child: Semantics(
              label: label,
              button: true,
              selected: isSelected,
              child: pill,
            ),
          );
  }
}

/// General preferences: currency, appearance, the budget month start day and
/// the display/accessibility controls, laid out as a two-column card grid on
/// wide windows and a single column on narrow ones.
class _GeneralTab extends ConsumerWidget {
  const _GeneralTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsControllerProvider);
    final controller = ref.read(settingsControllerProvider.notifier);

    final cards = <Widget>[
      _CurrencyCard(settings: settings, controller: controller),
      _AppearanceCard(settings: settings, controller: controller),
      _MonthStartDayCard(settings: settings, controller: controller),
      _DisplayAndAccessibilityCard(settings: settings, controller: controller),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        const spacing = 16.0;
        final isWide = constraints.maxWidth >= 720;

        if (!isWide) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < cards.length; i++) ...[
                if (i > 0) const SizedBox(height: spacing),
                cards[i],
              ],
            ],
          );
        }

        final cardWidth = (constraints.maxWidth - spacing) / 2;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final card in cards) SizedBox(width: cardWidth, child: card),
          ],
        );
      },
    );
  }
}

/// Currency selector card. Persists through `settingsControllerProvider`.
class _CurrencyCard extends StatelessWidget {
  const _CurrencyCard({required this.settings, required this.controller});

  final AppSettings settings;
  final SettingsController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AppCard(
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
    );
  }
}

/// Appearance (System / Light / Dark) card.
class _AppearanceCard extends StatelessWidget {
  const _AppearanceCard({required this.settings, required this.controller});

  final AppSettings settings;
  final SettingsController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AppCard(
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
    );
  }
}

/// Budget month start day (1-31) card.
class _MonthStartDayCard extends StatelessWidget {
  const _MonthStartDayCard({required this.settings, required this.controller});

  final AppSettings settings;
  final SettingsController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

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
            value: settings.monthStartDay,
            isExpanded: true,
            items: [
              for (var day = minMonthStartDay; day <= maxMonthStartDay; day++)
                DropdownMenuItem<int>(
                  value: day,
                  child: Text(
                    day == 1 ? '1st (calendar month)' : _dayLabel(day),
                  ),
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

  /// Ordinal label for a month start day (`21st`, `22nd`, `23rd`, …).
  String _dayLabel(int day) {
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

/// Display & accessibility card: global UI zoom plus the desktop window size
/// preset restored on launch.
///
/// Zoom writes `settings.uiScale`, which [BudgetiousApp] consumes to scale the
/// whole viewport; the window preset is persisted here and re-applied natively
/// as soon as it changes.
class _DisplayAndAccessibilityCard extends ConsumerWidget {
  const _DisplayAndAccessibilityCard({
    required this.settings,
    required this.controller,
  });

  final AppSettings settings;
  final SettingsController controller;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final uiScale = clampUiScale(settings.uiScale);
    // A stored scale outside the labelled list would break the dropdown's
    // value/item contract, so it is offered as an extra option.
    final zoomOptions = <double>{...supportedUiScales, uiScale}.toList()
      ..sort();

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SettingsCardTitle(
            icon: Icons.accessibility_new_outlined,
            title: 'Display & accessibility',
            background: theme.colorScheme.secondaryContainer,
            foreground: theme.colorScheme.onSecondaryContainer,
          ),
          const SizedBox(height: 4),
          Text(
            'Scale text, icons and layout for comfort. Shortcuts: Ctrl + / '
            'Ctrl − / Ctrl 0.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 16),
          Text('UI Zoom', style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          Row(
            children: [
              IconButton(
                key: const ValueKey('settings-zoom-out'),
                tooltip: 'Zoom out',
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.remove),
                onPressed: uiScale <= minUiScale ? null : controller.zoomOut,
              ),
              const SizedBox(width: 4),
              Expanded(
                child: DropdownButton<double>(
                  key: const ValueKey('settings-ui-scale-dropdown'),
                  value: uiScale,
                  isExpanded: true,
                  items: [
                    for (final scale in zoomOptions)
                      DropdownMenuItem<double>(
                        value: scale,
                        child: Text(
                          scale == defaultUiScale
                              ? '${(scale * 100).round()}% (Default)'
                              : '${(scale * 100).round()}%',
                        ),
                      ),
                  ],
                  onChanged: (scale) {
                    if (scale != null) {
                      controller.setUiScale(scale);
                    }
                  },
                ),
              ),
              const SizedBox(width: 4),
              IconButton(
                key: const ValueKey('settings-zoom-in'),
                tooltip: 'Zoom in',
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.add),
                onPressed: uiScale >= maxUiScale ? null : controller.zoomIn,
              ),
              if (uiScale != defaultUiScale)
                TextButton(
                  key: const ValueKey('settings-zoom-reset'),
                  onPressed: controller.resetZoom,
                  child: const Text('Reset'),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Text('Window Size', style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          DropdownButton<DesktopWindowSizePreset>(
            key: const ValueKey('settings-window-size-preset'),
            value: settings.windowSizePreset,
            isExpanded: true,
            items: [
              for (final preset in DesktopWindowSizePreset.values)
                DropdownMenuItem<DesktopWindowSizePreset>(
                  value: preset,
                  child: Text(_windowPresetLabel(preset)),
                ),
            ],
            onChanged: (preset) {
              if (preset == null) {
                return;
              }
              controller.setWindowSizePreset(preset);
              ref.read(desktopWindowServiceProvider).applyPreset(preset);
            },
          ),
        ],
      ),
    );
  }

  String _windowPresetLabel(DesktopWindowSizePreset preset) {
    return switch (preset) {
      DesktopWindowSizePreset.auto => 'Auto (Fit screen)',
      DesktopWindowSizePreset.standard => 'Standard (1280 × 800)',
      DesktopWindowSizePreset.large => 'Large (1520 × 940)',
      DesktopWindowSizePreset.maximized => 'Maximized',
    };
  }
}

/// Data & Backups: whole-app ZIP import/export beside the pre-sync snapshot
/// manager, two columns on wide windows and stacked on narrow ones.
class _BackupsTab extends StatelessWidget {
  const _BackupsTab();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 760) {
          return const Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              BudgetDataCard(),
              SizedBox(height: 16),
              BackupSettingsCard(),
            ],
          );
        }

        return const Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: BudgetDataCard()),
            SizedBox(width: 16),
            Expanded(child: BackupSettingsCard()),
          ],
        );
      },
    );
  }
}
