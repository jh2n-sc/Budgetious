import 'package:flutter/material.dart';

enum AppButtonVariant { primary, secondary, tertiary }

class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = AppButtonVariant.primary,
    this.icon,
    this.expanded = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final AppButtonVariant variant;
  final IconData? icon;
  final bool expanded;

  @override
  Widget build(BuildContext context) {
    final content = icon == null
        ? Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 18),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          );

    // A leading icon reads as drifting toward its own edge under the default
    // symmetric padding, so the icon side gets 2px less than the text side.
    final style = icon == null
        ? null
        : switch (variant) {
            AppButtonVariant.primary ||
            AppButtonVariant.secondary =>
              FilledButton.styleFrom(
                padding: const EdgeInsetsDirectional.fromSTEB(14, 0, 16, 0),
              ),
            AppButtonVariant.tertiary => TextButton.styleFrom(
                padding: const EdgeInsetsDirectional.fromSTEB(10, 0, 12, 0),
              ),
          };

    final button = switch (variant) {
      AppButtonVariant.primary => FilledButton(
          onPressed: onPressed,
          style: style,
          child: content,
        ),
      AppButtonVariant.secondary => FilledButton.tonal(
          onPressed: onPressed,
          style: style,
          child: content,
        ),
      AppButtonVariant.tertiary => TextButton(
          onPressed: onPressed,
          style: style,
          child: content,
        ),
    };

    if (!expanded) {
      return button;
    }

    return SizedBox(width: double.infinity, child: button);
  }
}
