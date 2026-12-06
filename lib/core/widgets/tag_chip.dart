import 'package:flutter/material.dart';

class TagChip extends StatelessWidget {
  const TagChip({
    super.key,
    required this.label,
    this.color,
    this.textColor,
    this.onTap,
  });

  final String label;
  final Color? color;
  final Color? textColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final onTap = this.onTap;
    final interactive = onTap != null;

    // Content tags never paint the interactive surface, so a chip that only
    // describes a record cannot be mistaken for a tappable control.
    final background = color ??
        (interactive
            ? scheme.primaryContainer
            : scheme.surfaceContainerHighest);
    final foreground = textColor ??
        (interactive ? scheme.onPrimaryContainer : scheme.onSurfaceVariant);

    final content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Text(
        label,
        style: theme.textTheme.labelMedium?.copyWith(color: foreground),
      ),
    );

    if (!interactive) {
      return DecoratedBox(
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(999),
        ),
        child: content,
      );
    }

    return Material(
      color: background,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: content,
      ),
    );
  }
}
