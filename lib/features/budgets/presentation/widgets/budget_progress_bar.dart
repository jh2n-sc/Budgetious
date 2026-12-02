import 'package:flutter/material.dart';

class BudgetProgressBar extends StatelessWidget {
  const BudgetProgressBar({
    super.key,
    required this.ratio,
    this.overBudget = false,
  });

  final double ratio;
  final bool overBudget;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    final Color color;
    if (overBudget || ratio >= 1.0) {
      color = scheme.error;
    } else if (ratio >= 0.75) {
      color = scheme.secondary;
    } else {
      color = scheme.primary;
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: LinearProgressIndicator(
        value: ratio.clamp(0.0, 1.0).toDouble(),
        minHeight: 8,
        backgroundColor: scheme.surfaceContainerHighest,
        color: color,
      ),
    );
  }
}
