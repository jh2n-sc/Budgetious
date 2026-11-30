import 'package:flutter/material.dart';

import '../../domain/budget.dart';
import '../../domain/budget_math.dart';
import 'budget_summary_card.dart';

class BudgetList extends StatelessWidget {
  const BudgetList({
    super.key,
    required this.summaries,
    this.categoryNames = const {},
    this.onTap,
    this.onAddMoney,
    this.onDelete,
  });

  final List<BudgetSummary> summaries;
  final Map<String, String> categoryNames;
  final ValueChanged<Budget>? onTap;
  final ValueChanged<Budget>? onAddMoney;
  final ValueChanged<Budget>? onDelete;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 88),
      itemCount: summaries.length,
      separatorBuilder: (context, index) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final summary = summaries[index];
        final budget = summary.budget;
        final tap = onTap;
        final addMoney = onAddMoney;
        final remove = onDelete;

        return BudgetSummaryCard(
          summary: summary,
          categoryName: categoryNames[budget.categoryId],
          onTap: tap == null ? null : () => tap(budget),
          trailing: (addMoney == null && remove == null)
              ? null
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (addMoney != null)
                      IconButton(
                        tooltip: 'Add money',
                        iconSize: 20,
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        icon: const Icon(Icons.add_circle_outline),
                        onPressed: () => addMoney(budget),
                      ),
                    if (remove != null)
                      IconButton(
                        tooltip: 'Delete budget',
                        iconSize: 20,
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => remove(budget),
                      ),
                  ],
                ),
        );
      },
    );
  }
}
