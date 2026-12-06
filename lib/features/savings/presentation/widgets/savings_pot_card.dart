import 'package:budgetious/core/domain/category_icons.dart';
import 'package:budgetious/core/widgets/app_card.dart';
import 'package:budgetious/core/widgets/currency_text.dart';
import 'package:flutter/material.dart';

import '../../domain/savings_pot.dart';

class SavingsPotCard extends StatelessWidget {
  const SavingsPotCard({
    super.key,
    required this.pot,
    this.onAddMoney,
    this.onMoveOut,
    this.onDelete,
  });

  final SavingsPot pot;
  final VoidCallback? onAddMoney;
  final VoidCallback? onMoveOut;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final add = onAddMoney;
    final moveOut = onMoveOut;
    final remove = onDelete;

    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: CategoryIcons.colorFor(pot.colorValue),
            child: Icon(
              CategoryIcons.iconFor(pot.icon),
              size: 20,
              color: CategoryIcons.onColor(
                CategoryIcons.colorFor(pot.colorValue),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  pot.name,
                  style: Theme.of(context)
                      .textTheme
                      .titleSmall
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 2),
                CurrencyText(
                  amount: pot.amount,
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
          if (add != null)
            IconButton(
              tooltip: 'Add money',
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.add_circle_outline),
              onPressed: add,
            ),
          if (add != null && moveOut != null) const SizedBox(width: 4),
          if (moveOut != null)
            IconButton(
              tooltip: 'Move money',
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.swap_horiz_outlined),
              onPressed: pot.amount > 0 ? moveOut : null,
            ),
          if ((add != null || moveOut != null) && remove != null)
            const SizedBox(width: 4),
          if (remove != null)
            IconButton(
              tooltip: 'Delete pot',
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.delete_outline),
              onPressed: remove,
            ),
        ],
      ),
    );
  }
}
