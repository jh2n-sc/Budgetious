import 'package:budgetious/core/widgets/app_card.dart';
import 'package:budgetious/core/widgets/currency_text.dart';
import 'package:flutter/material.dart';

/// Shared monthly goal card: read-only on Home, editable on Budgets.
///
/// When [highlighted] the card is drawn with the green primary accent so the
/// goal stands out on the Budgets screen.
class MonthlyGoalCard extends StatelessWidget {
  const MonthlyGoalCard({
    super.key,
    required this.amount,
    this.onEdit,
    this.highlighted = false,
  });

  /// The goal amount for the displayed month; `0` means no goal is set.
  final double amount;

  /// When provided, an edit/set button is shown.
  final VoidCallback? onEdit;

  /// Draws the card with a green accent border and green goal amount.
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final hasGoal = amount > 0;
    final edit = onEdit;
    final highlighted = this.highlighted;

    return AppCard(
      accent: highlighted ? scheme.primary : null,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: highlighted
                  ? scheme.primaryContainer
                  : scheme.tertiaryContainer,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              Icons.flag_outlined,
              size: 16,
              color: highlighted
                  ? scheme.onPrimaryContainer
                  : scheme.onTertiaryContainer,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Monthly goal',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 2),
                if (hasGoal)
                  CurrencyText(
                    amount: amount,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: highlighted ? scheme.primary : null,
                    ),
                  )
                else
                  Text(
                    'No goal set',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
          if (edit != null)
            IconButton(
              tooltip: hasGoal ? 'Edit goal' : 'Set goal',
              icon: Icon(
                hasGoal ? Icons.edit_outlined : Icons.add_circle_outline,
              ),
              onPressed: edit,
            ),
        ],
      ),
    );
  }
}
