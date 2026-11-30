import 'package:budgetious/core/domain/category.dart';
import 'package:budgetious/core/domain/category_icons.dart';
import 'package:budgetious/core/widgets/app_card.dart';
import 'package:budgetious/core/widgets/currency_text.dart';
import 'package:flutter/material.dart';

import '../../domain/home_dashboard.dart';

/// Ranked list of categories by current-month spend, highest first.
class CategoryRanking extends StatelessWidget {
  const CategoryRanking({
    super.key,
    required this.spending,
    required this.categories,
  });

  final List<HomeCategorySpend> spending;
  final Map<String, Category> categories;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final total = spending.fold<double>(0, (sum, item) => sum + item.amount);

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Category ranking',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 12),
          if (spending.isEmpty)
            Text(
              'No spending recorded this month.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
            )
          else
            for (var index = 0; index < spending.length; index++) ...[
              if (index > 0) const Divider(height: 20),
              _RankingRow(
                rank: index + 1,
                item: spending[index],
                category: categories[spending[index].categoryId],
                share: total <= 0 ? 0 : spending[index].amount / total,
              ),
            ],
        ],
      ),
    );
  }
}

class _RankingRow extends StatelessWidget {
  const _RankingRow({
    required this.rank,
    required this.item,
    required this.category,
    required this.share,
  });

  final int rank;
  final HomeCategorySpend item;
  final Category? category;
  final double share;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = category == null
        ? scheme.primary
        : CategoryIcons.colorFor(category!.colorValue);
    final label = category?.name ?? 'Uncategorized';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            SizedBox(
              width: 22,
              child: Text(
                '$rank',
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
              ),
            ),
            CircleAvatar(
              radius: 14,
              backgroundColor: color,
              child: Icon(
                category == null
                    ? Icons.category_outlined
                    : CategoryIcons.iconFor(category!.icon),
                size: 14,
                color: CategoryIcons.onColor(color),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                style: Theme.of(context).textTheme.bodyMedium,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Text(
              '${(share * 100).toStringAsFixed(0)}%',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
            ),
            const SizedBox(width: 12),
            CurrencyText(
              amount: item.amount,
              style: Theme.of(context).textTheme.labelLarge,
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: share.clamp(0.0, 1.0).toDouble(),
            minHeight: 5,
            backgroundColor: scheme.surfaceContainerHighest,
            color: color,
          ),
        ),
      ],
    );
  }
}
