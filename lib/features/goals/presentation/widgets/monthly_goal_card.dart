import 'package:budgetious/core/widgets/app_card.dart';
import 'package:budgetious/core/widgets/currency_text.dart';
import 'package:flutter/material.dart';

/// Shared monthly goal card: read-only on Home, editable on Budgets.
class MonthlyGoalCard extends StatelessWidget {
  const MonthlyGoalCard({super.key, required this.amount, this.onEdit});

  /// The goal amount for the displayed month; `0` means no goal is set.
  final double amount;

  /// When provided, an edit/set button is shown.
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final hasGoal = amount > 0;
    final edit = onEdit;

    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: scheme.tertiaryContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              Icons.flag_outlined,
              size: 18,
              color: scheme.onTertiaryContainer,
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
              icon: Icon(hasGoal ? Icons.edit_outlined : Icons.add),
              onPressed: edit,
            ),
        ],
      ),
    );
  }
}
