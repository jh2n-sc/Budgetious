import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/budgets/presentation/providers.dart';
import '../features/expenses/presentation/providers.dart';
import '../features/expenses/presentation/widgets/add_expense_fab.dart';
import '../features/home/presentation/providers.dart';
import '../features/savings/presentation/providers.dart';
import '../features/settings/presentation/desktop_settings_screen.dart';
import '../features/settings/presentation/providers.dart';
import '../features/sync/domain/cloud_provider.dart';
import '../features/sync/domain/sync_status.dart';
import '../features/sync/presentation/providers.dart';
import 'desktop_sidebar_state.dart';
import 'theme.dart';

/// One entry of the Yubico-style primary navigation rail.
class _DesktopNavItemData {
  const _DesktopNavItemData({
    required this.label,
    required this.icon,
    required this.filledIcon,
  });

  final String label;
  final IconData icon;
  final IconData filledIcon;
}

const _primaryNavItems = <_DesktopNavItemData>[
  _DesktopNavItemData(
    label: 'Home',
    icon: Icons.home_outlined,
    filledIcon: Icons.home,
  ),
  _DesktopNavItemData(
    label: 'Budgets',
    icon: Icons.account_balance_wallet_outlined,
    filledIcon: Icons.account_balance_wallet,
  ),
  _DesktopNavItemData(
    label: 'Expenses',
    icon: Icons.receipt_long_outlined,
    filledIcon: Icons.receipt_long,
  ),
  _DesktopNavItemData(
    label: 'Savings',
    icon: Icons.savings_outlined,
    filledIcon: Icons.savings,
  ),
];

const _settingsNavItem = _DesktopNavItemData(
  label: 'Settings',
  icon: Icons.settings_outlined,
  filledIcon: Icons.settings,
);

/// The desktop presentation shell: a fixed Yubico Authenticator-style left rail
/// on a dark canvas, with the shared [StatefulNavigationShell] workspace on the
/// right. All data still comes from the shared Riverpod providers.
class DesktopShell extends ConsumerWidget {
  const DesktopShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  void _goBranch(int index) => navigationShell.goBranch(
    index,
    initialLocation: index == navigationShell.currentIndex,
  );

  /// Invalidates the local list providers and kicks a non-blocking sync check,
  /// matching `F5` / `Ctrl+R` in DESKTOP.md section 5.3.
  void _refresh(WidgetRef ref) {
    ref
      ..invalidate(budgetListProvider)
      ..invalidate(expenseListProvider)
      ..invalidate(categoryListProvider)
      ..invalidate(savingsPotsProvider)
      ..invalidate(homeDashboardProvider);
    ref.read(syncControllerProvider.notifier).syncOnStartup();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = DesktopSurfaceTokens.of(context);

    void toggleSidebar() => ref
        .read(desktopSidebarChoiceProvider.notifier)
        .toggle(windowWidth: MediaQuery.sizeOf(context).width);

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.digit1, control: true): () =>
            _goBranch(0),
        const SingleActivator(LogicalKeyboardKey.digit2, control: true): () =>
            _goBranch(1),
        const SingleActivator(LogicalKeyboardKey.digit3, control: true): () =>
            _goBranch(2),
        const SingleActivator(LogicalKeyboardKey.digit4, control: true): () =>
            _goBranch(3),
        const SingleActivator(LogicalKeyboardKey.comma, control: true): () =>
            _goBranch(4),
        const SingleActivator(LogicalKeyboardKey.keyN, control: true): () {
          showAddExpenseSheet(context, ref);
        },
        const SingleActivator(LogicalKeyboardKey.f5): () => _refresh(ref),
        const SingleActivator(LogicalKeyboardKey.keyR, control: true): () =>
            _refresh(ref),
        const SingleActivator(LogicalKeyboardKey.keyB, control: true):
            toggleSidebar,
        // Ctrl+= / Ctrl+- / Ctrl+0 zoom the UI (DESKTOP.md section 5.3).
        const SingleActivator(LogicalKeyboardKey.equal, control: true): () =>
            ref.read(settingsControllerProvider.notifier).zoomIn(),
        const SingleActivator(
          LogicalKeyboardKey.numpadAdd,
          control: true,
        ): () =>
            ref.read(settingsControllerProvider.notifier).zoomIn(),
        const SingleActivator(LogicalKeyboardKey.minus, control: true): () =>
            ref.read(settingsControllerProvider.notifier).zoomOut(),
        const SingleActivator(
          LogicalKeyboardKey.numpadSubtract,
          control: true,
        ): () =>
            ref.read(settingsControllerProvider.notifier).zoomOut(),
        const SingleActivator(LogicalKeyboardKey.digit0, control: true): () =>
            ref.read(settingsControllerProvider.notifier).resetZoom(),
        const SingleActivator(LogicalKeyboardKey.numpad0, control: true): () =>
            ref.read(settingsControllerProvider.notifier).resetZoom(),
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          backgroundColor: tokens.canvasBackground,
          body: Row(
            children: [
              DesktopSidebar(navigationShell: navigationShell),
              Expanded(child: navigationShell),
            ],
          ),
        ),
      ),
    );
  }
}

/// The Yubico-style rail: brand wordmark, storage & sync status pill, four
/// primary destinations and bottom-pinned Settings.
///
/// The rail animates between [kSidebarExpandedWidth] and
/// [kSidebarCollapsedWidth]; collapsed it renders icon-only stadium buttons
/// with tooltips. The effective state comes from
/// [resolveSidebarCollapsed] so an explicit user choice always wins over the
/// window-width default.
class DesktopSidebar extends ConsumerWidget {
  const DesktopSidebar({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  void _goBranch(int index) => navigationShell.goBranch(
    index,
    initialLocation: index == navigationShell.currentIndex,
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = DesktopSurfaceTokens.of(context);
    final userChoice = ref.watch(desktopSidebarChoiceProvider);
    final windowWidth = MediaQuery.sizeOf(context).width;
    final collapsed = resolveSidebarCollapsed(
      userChoice: userChoice,
      windowWidth: windowWidth,
    );

    void toggle() => ref
        .read(desktopSidebarChoiceProvider.notifier)
        .toggle(windowWidth: windowWidth);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      width: collapsed ? kSidebarCollapsedWidth : kSidebarExpandedWidth,
      child: Material(
        color: tokens.sidebarBackground,
        borderRadius: const BorderRadius.horizontal(right: Radius.circular(16)),
        clipBehavior: Clip.antiAlias,
        child: ClipRect(
          child: LayoutBuilder(
            builder: (context, constraints) {
              // Labels stay hidden until the rail is wide enough to hold them
              // so neither state nor the transition between them can overflow.
              final iconOnly = constraints.maxWidth < 200;

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 20),
                  if (iconOnly)
                    Center(
                      child: _SidebarToggleButton(
                        collapsed: collapsed,
                        onPressed: toggle,
                      ),
                    )
                  else
                    Row(
                      children: [
                        _SidebarToggleButton(
                          collapsed: collapsed,
                          onPressed: toggle,
                        ),
                        Expanded(
                          child: Center(
                            child: Text(
                              'budgetious',
                              key: const ValueKey('desktop-brand-wordmark'),
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.5,
                                color: tokens.navActiveForeground,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  const SizedBox(height: 16),
                  _SyncStatusPill(
                    connectedNavigationShell: navigationShell,
                    iconOnly: iconOnly,
                  ),
                  const SizedBox(height: 14),
                  for (var i = 0; i < _primaryNavItems.length; i++)
                    _DesktopNavItem(
                      item: _primaryNavItems[i],
                      index: i,
                      selected: navigationShell.currentIndex == i,
                      onTap: () => _goBranch(i),
                      iconOnly: iconOnly,
                    ),
                  const Spacer(),
                  _DesktopNavItem(
                    item: _settingsNavItem,
                    index: 4,
                    selected: navigationShell.currentIndex == 4,
                    onTap: () => _goBranch(4),
                    iconOnly: iconOnly,
                  ),
                  const SizedBox(height: 12),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// The hamburger that collapses and expands the rail (`Ctrl+B` does the same).
class _SidebarToggleButton extends StatelessWidget {
  const _SidebarToggleButton({
    required this.collapsed,
    required this.onPressed,
  });

  final bool collapsed;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      key: const ValueKey('desktop-sidebar-toggle'),
      onPressed: onPressed,
      icon: const Icon(Icons.menu, size: 20),
      color: DesktopSurfaceTokens.of(context).navActiveForeground,
      tooltip: collapsed ? 'Expand sidebar' : 'Collapse sidebar',
    );
  }
}

/// Storage & sync status pill: Yubico's green `USB` pill, repurposed as the
/// live cloud-sync indicator. Tapping it syncs now (connected) or opens the
/// cloud sync settings (not connected).
class _SyncStatusPill extends ConsumerWidget {
  const _SyncStatusPill({
    required this.connectedNavigationShell,
    this.iconOnly = false,
  });

  final StatefulNavigationShell connectedNavigationShell;

  /// Collapsed rail: a 48px stadium holding just the status icon.
  final bool iconOnly;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = DesktopSurfaceTokens.of(context);
    final selected = ref.watch(selectedCloudProviderProvider);
    final syncStatus = ref.watch(syncControllerProvider).status;
    final connected = <CloudProvider, bool>{
      for (final provider in CloudProvider.values)
        provider:
            ref.watch(cloudConnectionProvider(provider)).valueOrNull ?? false,
    };

    // Prefer the selected provider when it is connected, otherwise fall back
    // to the first connected one in [CloudProvider.values] order.
    CloudProvider? active;
    if (connected[selected] ?? false) {
      active = selected;
    } else {
      for (final provider in CloudProvider.values) {
        if (connected[provider] ?? false) {
          active = provider;
          break;
        }
      }
    }

    final (String providerLabel, String statusLabel, IconData icon) = switch ((
      active,
      syncStatus,
    )) {
      (null, _) => (
        'Local CSV',
        'Offline · Local storage',
        Icons.folder_outlined,
      ),
      (final CloudProvider provider, SyncStatus.syncing) => (
        provider.label,
        'Syncing…',
        Icons.sync,
      ),
      (final CloudProvider provider, SyncStatus.synced)
          when provider == CloudProvider.localFolder =>
        (provider.label, 'Synced', Icons.check_circle_outline),
      (final CloudProvider provider, SyncStatus.error) => (
        provider.label,
        'Sync error',
        Icons.error_outline,
      ),
      (final CloudProvider provider, SyncStatus.offline)
          when provider == CloudProvider.localFolder =>
        (provider.label, 'Offline', Icons.folder_off_outlined),
      (final CloudProvider provider, SyncStatus.idle)
          when provider == CloudProvider.localFolder =>
        (provider.label, 'Ready to sync', Icons.folder_copy_outlined),
      (final CloudProvider provider, SyncStatus.synced) => (
        provider.label,
        'Synced',
        Icons.cloud_done_outlined,
      ),
      (final CloudProvider provider, SyncStatus.offline) => (
        provider.label,
        'Offline',
        Icons.cloud_off_outlined,
      ),
      (final CloudProvider provider, SyncStatus.idle) => (
        provider.label,
        'Ready to sync',
        Icons.cloud_queue,
      ),
    };

    void onTap() {
      if (active != null) {
        ref.read(syncControllerProvider.notifier).syncNow();
      } else {
        ref.read(desktopSettingsTabProvider.notifier).state =
            DesktopSettingsTab.sync;
        connectedNavigationShell.goBranch(
          4,
          initialLocation: connectedNavigationShell.currentIndex == 4,
        );
      }
    }

    if (iconOnly) {
      return Center(
        child: Tooltip(
          message: '$providerLabel · $statusLabel',
          child: Material(
            key: const ValueKey('desktop-sync-status-pill'),
            color: tokens.statusPillBackground,
            borderRadius: BorderRadius.circular(999),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              mouseCursor: SystemMouseCursors.click,
              onTap: onTap,
              child: SizedBox(
                width: 48,
                height: 48,
                child: Center(
                  child: Icon(
                    icon,
                    size: 20,
                    color: tokens.statusPillForeground,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(right: 12),
      child: Material(
        key: const ValueKey('desktop-sync-status-pill'),
        color: tokens.statusPillBackground,
        borderRadius: const BorderRadius.horizontal(
          right: Radius.circular(999),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          mouseCursor: SystemMouseCursors.click,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            child: Row(
              children: [
                Icon(icon, size: 20, color: tokens.statusPillForeground),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        providerLabel,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: tokens.statusPillForeground,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        statusLabel,
                        style: TextStyle(
                          fontSize: 11,
                          color: tokens.statusPillForeground.withValues(
                            alpha: 0.8,
                          ),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Flush-left, stadium-right navigation row. The active row paints a muted
/// evergreen pill behind a filled icon and w600 label. Collapsed, the row
/// becomes a centered icon-only stadium button with a tooltip.
class _DesktopNavItem extends StatelessWidget {
  const _DesktopNavItem({
    required this.item,
    required this.index,
    required this.selected,
    required this.onTap,
    this.iconOnly = false,
  });

  final _DesktopNavItemData item;
  final int index;
  final bool selected;
  final VoidCallback onTap;

  /// Collapsed rail: icon only, centered inside a 48px stadium.
  final bool iconOnly;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tokens = DesktopSurfaceTokens.of(context);
    final foreground = selected
        ? tokens.navActiveForeground
        : scheme.onSurfaceVariant;

    if (iconOnly) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Semantics(
          selected: selected,
          button: true,
          label: item.label,
          child: Tooltip(
            message: item.label,
            child: Center(
              child: Material(
                key: ValueKey('desktop-nav-$index'),
                color: selected
                    ? tokens.navActiveBackground
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(24),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: onTap,
                  hoverColor: tokens.navHoverBackground,
                  mouseCursor: SystemMouseCursors.click,
                  child: SizedBox(
                    width: 48,
                    height: 48,
                    child: Center(
                      child: Icon(
                        selected ? item.filledIcon : item.icon,
                        size: 20,
                        color: foreground,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(right: 12, bottom: 4),
      child: Semantics(
        selected: selected,
        button: true,
        label: item.label,
        child: Material(
          key: ValueKey('desktop-nav-$index'),
          color: selected ? tokens.navActiveBackground : Colors.transparent,
          borderRadius: const BorderRadius.horizontal(
            right: Radius.circular(28),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            hoverColor: tokens.navHoverBackground,
            mouseCursor: SystemMouseCursors.click,
            child: SizedBox(
              height: 48,
              child: Padding(
                padding: const EdgeInsets.only(left: 20, right: 12),
                child: Row(
                  children: [
                    Icon(
                      selected ? item.filledIcon : item.icon,
                      size: 20,
                      color: foreground,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        item.label,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: foreground,
                          fontWeight: selected
                              ? FontWeight.w600
                              : FontWeight.w500,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
