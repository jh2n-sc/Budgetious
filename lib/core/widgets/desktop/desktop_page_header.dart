import 'package:flutter/material.dart';

/// The web-app workspace header bar used by every desktop screen: a page title
/// (and optional subtitle), an optional context widget, and right-aligned
/// actions such as Refresh and `+ Add expense`. No mobile `AppBar` chrome.
class DesktopPageHeader extends StatelessWidget {
  const DesktopPageHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.center,
    this.actions = const <Widget>[],
    this.onRefresh,
    this.onAddExpense,
  });

  final String title;
  final String? subtitle;
  final Widget? center;
  final List<Widget> actions;
  final VoidCallback? onRefresh;
  final VoidCallback? onAddExpense;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Container(
      constraints: const BoxConstraints(minHeight: 64),
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: scheme.outlineVariant.withValues(alpha: 0.35),
          ),
        ),
      ),
      child: Row(
        children: [
          Flexible(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (subtitle != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      subtitle!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
            ),
          ),
          if (center != null)
            Expanded(
              child: Center(child: center),
            ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (onRefresh != null)
                IconButton(
                  key: const ValueKey('desktop-header-refresh'),
                  tooltip: 'Refresh',
                  onPressed: onRefresh,
                  icon: const Icon(Icons.refresh),
                ),
              for (final action in actions)
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: action,
                ),
              if (onAddExpense != null)
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: FilledButton.icon(
                    key: const ValueKey('desktop-header-add-expense'),
                    onPressed: onAddExpense,
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Add expense'),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
