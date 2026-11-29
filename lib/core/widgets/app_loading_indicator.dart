import 'package:flutter/material.dart';

class AppLoadingIndicator extends StatelessWidget {
  const AppLoadingIndicator({
    super.key,
    this.size = 24,
    this.fullScreen = false,
    this.label,
  });

  final double size;
  final bool fullScreen;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final indicator = SizedBox(
      width: size,
      height: size,
      child: CircularProgressIndicator(
        strokeWidth: 2.5,
        color: scheme.primary,
      ),
    );

    final content = label == null
        ? indicator
        : Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              indicator,
              const SizedBox(height: 12),
              Text(label!, style: Theme.of(context).textTheme.bodyMedium),
            ],
          );

    if (!fullScreen) {
      return Center(child: content);
    }

    return ColoredBox(
      color: scheme.surface,
      child: Center(child: content),
    );
  }
}
