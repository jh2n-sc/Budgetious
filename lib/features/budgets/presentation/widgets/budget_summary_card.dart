import 'package:budgetious/core/domain/category.dart';
import 'package:budgetious/core/domain/category_icons.dart';
import 'package:budgetious/core/widgets/app_card.dart';
import 'package:budgetious/core/widgets/app_empty_state.dart';
import 'package:budgetious/core/widgets/currency_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/budget.dart';
import '../../domain/budget_math.dart';
import '../providers.dart';
import 'budget_progress_bar.dart';

class BudgetSummaryCard extends ConsumerWidget {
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
  Widget build(BuildContext context, WidgetRef ref) {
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

    final category = _findCategory(ref, value.budget.categoryId);
    final scheme = Theme.of(context).colorScheme;
    final remainingStyle = Theme.of(context).textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.w600,
          color: value.isOverBudget ? scheme.error : scheme.primary,
        );

    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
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
                      style: Theme.of(context)
                          .textTheme
                          .titleSmall
                          ?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    if (value.budget.type == BudgetType.offBudget) ...[
                      const SizedBox(height: 4),
                      _TypeBadge(label: value.budget.type.label),
                    ],
                    if (category != null || categoryName != null) ...[
                      const SizedBox(height: 4),
                      _CategoryChip(
                        label: category?.name ?? categoryName!,
                        colorValue: category?.colorValue,
                        iconKey: category?.icon,
                      ),
                    ],
                  ],
                ),
              ),
              if (trailing != null) trailing!,
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Remaining',
                      style: Theme.of(context)
                          .textTheme
                          .labelSmall
                          ?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerStart,
                      child: CurrencyText(
                        amount: value.remaining,
                        style: remainingStyle,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      'Budget',
                      style: Theme.of(context)
                          .textTheme
                          .labelSmall
                          ?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerEnd,
                      child: CurrencyText(amount: value.budget.amount),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          BudgetProgressBar(
            remainingRatio: value.remainingRatio,
            overBudget: value.isOverBudget,
            categoryColor: category == null
                ? null
                : CategoryIcons.colorFor(category.colorValue),
          ),
          if (value.isOverBudget) ...[
            const SizedBox(height: 6),
            Text(
              'Over budget',
              style: Theme.of(context)
                  .textTheme
                  .labelMedium
                  ?.copyWith(color: scheme.error),
            ),
          ],
        ],
      ),
    );
  }

  static Category? _findCategory(WidgetRef ref, String categoryId) {
    final categories = ref.watch(categoryListProvider).valueOrNull;
    if (categories == null) {
      return null;
    }
    for (final category in categories) {
      if (category.id == categoryId) {
        return category;
      }
    }
    return null;
  }
}

class _TypeBadge extends StatelessWidget {
  const _TypeBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: Theme.of(context)
            .textTheme
            .labelSmall
            ?.copyWith(color: scheme.onSurfaceVariant),
      ),
    );
  }
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({required this.label, this.colorValue, this.iconKey});

  final String label;
  final int? colorValue;
  final String? iconKey;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hasColor = colorValue != null;
    final background = hasColor
        ? CategoryIcons.colorFor(colorValue!)
        : scheme.primaryContainer;
    final foreground = hasColor
        ? CategoryIcons.onColor(background)
        : scheme.onPrimaryContainer;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(CategoryIcons.iconFor(iconKey), size: 14, color: foreground),
          const SizedBox(width: 4),
          Flexible(
            child: Tooltip(
              message: label,
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context)
                    .textTheme
                    .labelSmall
                    ?.copyWith(color: foreground),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
