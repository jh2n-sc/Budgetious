import 'package:budgetious/core/widgets/app_card.dart';
import 'package:budgetious/core/widgets/currency_text.dart';
import 'package:flutter/material.dart';

import '../../domain/home_dashboard.dart';

class BudgetLimitCard extends StatelessWidget {
  const BudgetLimitCard({super.key, required this.amount});

  final double amount;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Label(
            icon: Icons.savings_outlined,
            text: 'Monthly budget',
            background: scheme.primaryContainer,
            foreground: scheme.onPrimaryContainer,
            labelColor: scheme.onSurfaceVariant,
          ),
          const SizedBox(height: 10),
          CurrencyText(
            amount: amount,
            style: Theme.of(context)
                .textTheme
                .headlineMedium
                ?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          Text(
            'Fixed ceiling for this month',
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class SpendTrendCard extends StatelessWidget {
  const SpendTrendCard({super.key, required this.dashboard});

  final HomeDashboard dashboard;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final overBudget = dashboard.budgetLimit > 0 &&
        dashboard.currentSpend > dashboard.budgetLimit;
    final pillColor = overBudget
        ? scheme.error
        : dashboard.leftover > 0
            ? scheme.primary
            : scheme.onSurfaceVariant;
    final pillIcon = overBudget
        ? Icons.warning_amber_outlined
        : Icons.account_balance_wallet_outlined;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Label(
            icon: Icons.receipt_long_outlined,
            text: 'Spent this month',
            background: scheme.tertiaryContainer,
            foreground: scheme.onTertiaryContainer,
            labelColor: scheme.onSurfaceVariant,
          ),
          const SizedBox(height: 10),
          CurrencyText(
            amount: dashboard.currentSpend,
            style: Theme.of(context)
                .textTheme
                .headlineMedium
                ?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: pillColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(pillIcon, size: 15, color: pillColor),
                const SizedBox(width: 6),
                CurrencyText(
                  amount: dashboard.leftover,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: pillColor,
                        fontWeight: FontWeight.w600,
                      ),
                ),
                const SizedBox(width: 4),
                Text(
                  'left',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: pillColor,
                      ),
                ),
              ],
            ),
          ),
          // Spending on off-budget budgets sits outside the monthly ceiling, so
          // it is shown here instead of inflating 'Spent this month'.
          if (dashboard.offBudgetSpend > 0) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Text(
                  'Off-budget: ',
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: scheme.onSurfaceVariant),
                ),
                CurrencyText(
                  amount: dashboard.offBudgetSpend,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label({
    required this.icon,
    required this.text,
    required this.background,
    required this.foreground,
    required this.labelColor,
  });

  final IconData icon;
  final String text;
  final Color background;
  final Color foreground;
  final Color labelColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 16, color: foreground),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context)
                .textTheme
                .labelMedium
                ?.copyWith(color: labelColor),
          ),
        ),
      ],
    );
  }
}
