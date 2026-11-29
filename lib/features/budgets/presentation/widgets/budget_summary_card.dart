import 'package:budgetious/core/widgets/app_card.dart';
import 'package:budgetious/core/widgets/app_empty_state.dart';
import 'package:budgetious/core/widgets/currency_text.dart';
import 'package:budgetious/core/widgets/tag_chip.dart';
import 'package:flutter/material.dart';

import '../../domain/budget_math.dart';
import 'budget_progress_bar.dart';

class BudgetSummaryCard extends StatelessWidget {
  const BudgetSummaryCard({
    super.key,
    this.summary,
    this.categoryName,
    this.trailing,
    this.onTap,
  });

  final BudgetSummary? summary;
  final String? categoryName;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final value = summary;
    if (value == null) {
      return const AppCard(
        child: AppEmptyState(
          title: 'No budget selected',
          message: 'Add a budget to track your spending.',
          icon: Icons.account_balance_wallet_outlined,
        ),
      );
    }

    final scheme = Theme.of(context).colorScheme;
    final remainingStyle = Theme.of(context).textTheme.headlineSmall?.copyWith(
      fontWeight: FontWeight.w600,
      color: value.isOverBudget ? scheme.error : scheme.onSurface,
    );

    return AppCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      value.budget.name,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    if (categoryName != null) ...[
                      const SizedBox(height: 6),
                      TagChip(label: categoryName!),
                    ],
                  ],
                ),
              ),
              if (trailing != null) trailing!,
            ],
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Remaining',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 4),
                  CurrencyText(amount: value.remaining, style: remainingStyle),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    'Spent',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 4),
                  CurrencyText(amount: value.totalSpent),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          BudgetProgressBar(
            ratio: value.spentRatio,
            overBudget: value.isOverBudget,
          ),
          if (value.isOverBudget) ...[
            const SizedBox(height: 10),
            Text(
              'Over budget',
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: scheme.error,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
