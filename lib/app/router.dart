import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../features/budgets/presentation/budgets_screen.dart';
import '../features/expenses/presentation/expenses_screen.dart';
import '../features/sync/presentation/sync_screen.dart';
import 'home_screen.dart';

final router = GoRouter(
  initialLocation: '/',
  routes: [
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) => HomeScreen(
        navigationShell: navigationShell,
      ),
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/',
              builder: (context, state) => const _HomePlaceholder(),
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
              path: '/sync',
              builder: (context, state) => const SyncScreen(),
            ),
          ],
        ),
      ],
    ),
  ],
);

class _HomePlaceholder extends StatelessWidget {
  const _HomePlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: Center(child: Text('Home')));
  }
}
