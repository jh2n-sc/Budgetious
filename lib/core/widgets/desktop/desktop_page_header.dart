import 'package:flutter/material.dart';

/// The web-app workspace header bar used by every desktop screen: a page title
/// (and optional subtitle), an optional context widget, and right-aligned
/// actions such as Refresh and `+ Add expense`. No mobile `AppBar` chrome.
///
/// The header is width aware so it never overflows at the 840px minimum window
/// (a ~584px workspace once the sidebar is taken into account):
///
/// * the title always ellipsizes and keeps a [minTitleWidth] floor,
/// * [actionsBuilder] lets a screen swap its actions for icon-only variants
///   when the available width is below [compactBreakpoint],
/// * the `Add expense` action collapses to an icon-only button below
///   [addExpenseLabelBreakpoint],
/// * a `FittedBox` guard scales the action row down as a last resort, so the
///   header can never overflow even with unresponsive actions.
class DesktopPageHeader extends StatelessWidget {
  const DesktopPageHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.center,
    this.actions = const <Widget>[],
    this.onRefresh,
    this.onAddExpense,
    this.actionsBuilder,
  });

  final String title;
  final String? subtitle;

  /// Optional widget shown between the title and the actions on wide headers.
  /// It is hidden on compact headers to leave room for the actions.
  final Widget? center;

  /// Right-aligned actions. Ignored when [actionsBuilder] is provided.
  final List<Widget> actions;

  /// Builds the right-aligned actions with knowledge of the header width.
  /// [compact] is `true` when the header is narrower than
  /// [compactBreakpoint].
  final List<Widget> Function(BuildContext context, bool compact)?
      actionsBuilder;

  final VoidCallback? onRefresh;
  final VoidCallback? onAddExpense;

  /// Below this width the header is compact and screens should switch their
  /// actions to icon-only variants.
  static const double compactBreakpoint = 720;

  /// Below this width the `Add expense` action loses its label.
  static const double addExpenseLabelBreakpoint = 560;

  /// Smallest width reserved for the title so it never collapses to zero.
  static const double minTitleWidth = 96;

  /// Baseline height of the header bar.
  static const double minHeight = 64;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Container(
      constraints: const BoxConstraints(minHeight: minHeight),
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: scheme.outlineVariant.withValues(alpha: 0.35),
          ),
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final compact = width < compactBreakpoint;
          final resolved = actionsBuilder?.call(context, compact) ?? actions;
          final center = this.center;
          final showAddExpenseLabel = width >= addExpenseLabelBreakpoint;

          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                flex: 2,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: minTitleWidth),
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
              ),
              if (center != null && !compact)
                Expanded(
                  flex: 4,
                  child: Center(child: center),
                ),
              Flexible(
                flex: 5,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerEnd,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (onRefresh != null)
                        IconButton(
                          key: const ValueKey('desktop-header-refresh'),
                          tooltip: 'Refresh',
                          onPressed: onRefresh,
                          icon: const Icon(Icons.refresh),
                        ),
                      for (final action in resolved)
                        Padding(
                          padding: const EdgeInsetsDirectional.only(start: 12),
                          child: action,
                        ),
                      if (onAddExpense != null)
                        Padding(
                          padding: const EdgeInsetsDirectional.only(start: 12),
                          child: showAddExpenseLabel
                              ? FilledButton.icon(
                                  key: const ValueKey(
                                    'desktop-header-add-expense',
                                  ),
                                  onPressed: onAddExpense,
                                  icon: const Icon(Icons.add, size: 18),
                                  label: const Text(
                                    'Add expense',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                )
                              : IconButton.filled(
                                  key: const ValueKey(
                                    'desktop-header-add-expense',
                                  ),
                                  tooltip: 'Add expense',
                                  onPressed: onAddExpense,
                                  icon: const Icon(Icons.add),
                                ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
