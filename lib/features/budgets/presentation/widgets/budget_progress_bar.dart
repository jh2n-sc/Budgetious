import 'package:flutter/material.dart';

class BudgetProgressBar extends StatelessWidget {
  const BudgetProgressBar({
    super.key,
    required this.remainingRatio,
    this.overBudget = false,
    this.categoryColor,
  });

  /// Fraction of the budget remaining (`1.0` when nothing is spent, `0.0`
  /// when depleted or overspent).
  final double remainingRatio;
  final bool overBudget;

  /// Colour of the budget's category. When given, the bar is filled with it so
  /// the bar matches the category chip shown on the same card.
  final Color? categoryColor;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final clamped = remainingRatio.clamp(0.0, 1.0).toDouble();
    final isDepleted = overBudget || clamped <= 0.0;

    final Color color;
    if (isDepleted) {
      color = scheme.error;
    } else if (categoryColor != null) {
      color = categoryColor!;
    } else if (clamped <= 0.25) {
      color = scheme.secondary;
    } else {
      color = scheme.primary;
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: LinearProgressIndicator(
        value: overBudget ? 0.0 : clamped,
        minHeight: 8,
        backgroundColor:
            isDepleted ? scheme.errorContainer : scheme.surfaceContainerHighest,
        color: color,
      ),
    );
  }
}
