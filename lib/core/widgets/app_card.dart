import 'package:flutter/material.dart';

class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.accent,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  /// Optional highlight color for the card border. `null` keeps the default
  /// quiet outline; a color (e.g. [ColorScheme.primary]) makes the card stand
  /// out with a soft tinted fill and a colored border.
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final accent = this.accent;
    final fill = accent == null
        ? (scheme.brightness == Brightness.dark
            ? scheme.surfaceContainer
            : scheme.surface)
        : accent.withValues(
            alpha: scheme.brightness == Brightness.dark ? 0.10 : 0.06);
    final border = BorderSide(
      color: accent?.withValues(alpha: 0.9) ??
          scheme.outlineVariant.withValues(alpha: 0.45),
      width: accent == null ? 1 : 1.5,
    );

    return Material(
      color: fill,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: border,
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}
