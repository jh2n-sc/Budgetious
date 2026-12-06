import 'package:flutter/material.dart';

/// A right-side inspector / history panel (e.g. savings history) used by
/// desktop screens instead of dragging the user away with a new page.
class DesktopSideDrawer extends StatelessWidget {
  const DesktopSideDrawer({
    super.key,
    required this.title,
    required this.child,
    this.width = 360,
    this.onClose,
  });

  final String title;
  final Widget child;
  final double width;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return SizedBox(
      width: width,
      child: Material(
        color: scheme.surfaceContainerLow,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: BorderDirectional(
              start: BorderSide(
                color: scheme.outlineVariant.withValues(alpha: 0.45),
              ),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.only(
                  start: 16,
                  top: 12,
                  end: 8,
                  bottom: 12,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (onClose != null)
                      IconButton(
                        tooltip: 'Close panel',
                        onPressed: onClose,
                        icon: const Icon(Icons.close),
                      ),
                  ],
                ),
              ),
              Divider(
                height: 1,
                color: scheme.outlineVariant.withValues(alpha: 0.25),
              ),
              Expanded(child: child),
            ],
          ),
        ),
      ),
    );
  }
}
