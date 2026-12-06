import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class _NavItem {
  const _NavItem(this.icon, this.filledIcon, this.label);

  final IconData icon;
  final IconData filledIcon;
  final String label;
}

const _navItems = <_NavItem>[
  _NavItem(Icons.home_outlined, Icons.home, 'Home'),
  _NavItem(
    Icons.account_balance_wallet_outlined,
    Icons.account_balance_wallet,
    'Budgets',
  ),
  _NavItem(Icons.receipt_long_outlined, Icons.receipt_long, 'Expenses'),
  _NavItem(Icons.savings_outlined, Icons.savings, 'Savings'),
  _NavItem(Icons.settings_outlined, Icons.settings, 'Settings'),
];

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  void _onTap(int index) => navigationShell.goBranch(
        index,
        initialLocation: index == navigationShell.currentIndex,
      );

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: Material(
        color: colorScheme.surfaceContainerLow,
        child: SafeArea(
          top: false,
          child: DecoratedBox(
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(
                  color: colorScheme.outlineVariant.withValues(alpha: 0.45),
                ),
              ),
            ),
            child: Row(
              children: [
                for (var i = 0; i < _navItems.length; i++)
                  Expanded(
                    child: _NavDestination(
                      item: _navItems[i],
                      selected: i == navigationShell.currentIndex,
                      colorScheme: colorScheme,
                      textStyle:
                          textTheme.labelSmall ?? const TextStyle(fontSize: 11),
                      onTap: () => _onTap(i),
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

class _NavDestination extends StatelessWidget {
  const _NavDestination({
    required this.item,
    required this.selected,
    required this.colorScheme,
    required this.textStyle,
    required this.onTap,
  });

  final _NavItem item;
  final bool selected;
  final ColorScheme colorScheme;
  final TextStyle textStyle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? colorScheme.primary : colorScheme.onSurfaceVariant;

    return Semantics(
      container: true,
      selected: selected,
      button: true,
      label: item.label,
      child: Tooltip(
        message: item.label,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 60),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(12),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              padding: const EdgeInsets.symmetric(vertical: 4),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    child: Icon(
                      selected ? item.filledIcon : item.icon,
                      key: ValueKey(selected),
                      color: color,
                      size: 22,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    item.label,
                    style: textStyle.copyWith(
                      color: color,
                      fontWeight:
                          selected ? FontWeight.bold : FontWeight.normal,
                    ),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
