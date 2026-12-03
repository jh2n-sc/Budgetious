import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/platform/app_layout_mode.dart';
import '../features/budgets/presentation/budgets_screen.dart';
import '../features/expenses/presentation/expenses_screen.dart';
import '../features/home/presentation/home_dashboard_screen.dart';
import '../features/savings/presentation/savings_screen.dart';
import '../features/settings/presentation/settings_screen.dart';
import 'desktop_shell.dart';
import 'home_screen.dart';

/// Routes to the mobile bottom-navigation shell or the Yubico-style desktop
/// shell. Screens, providers and CSV storage are identical in both modes.
class AdaptiveAppShell extends ConsumerWidget {
  const AdaptiveAppShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final layoutMode = ref.watch(appLayoutModeProvider);
    if (layoutMode.isDesktop) {
      return DesktopShell(navigationShell: navigationShell);
    }
    return HomeScreen(navigationShell: navigationShell);
  }
}

final router = GoRouter(
  initialLocation: '/',
  routes: [
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) => AdaptiveAppShell(
        navigationShell: navigationShell,
      ),
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/',
              builder: (context, state) => const HomeDashboardScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/budgets',
              builder: (context, state) => const BudgetsScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/expenses',
              builder: (context, state) => const ExpensesScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/savings',
              builder: (context, state) => const SavingsScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/settings',
              builder: (context, state) => const SettingsScreen(),
            ),
          ],
        ),
      ],
    ),
  ],
);
