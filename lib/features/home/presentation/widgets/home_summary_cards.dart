import 'package:budgetious/core/widgets/app_card.dart';
import 'package:budgetious/core/widgets/currency_text.dart';
import 'package:budgetious/features/settings/presentation/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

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
            color: scheme.onSurfaceVariant,
          ),
          const SizedBox(height: 10),
          CurrencyText(
            amount: amount,
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
          ),
          const SizedBox(height: 4),
          Text(
            'Fixed ceiling for this month',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
          ),
        ],
      ),
    );
  }
}

class SpendTrendCard extends ConsumerWidget {
  const SpendTrendCard({super.key, required this.dashboard});

  final HomeDashboard dashboard;

  static const _decreaseColor = Color(0xFF2E7D32);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currencyCode = ref.watch(
      settingsControllerProvider.select((settings) => settings.currencyCode),
    );
    final scheme = Theme.of(context).colorScheme;
    final increased = dashboard.spendingIncreased;
    final decreased = dashboard.spendingDecreased;

    final Color trendColor;
    final IconData trendIcon;
    if (increased) {
      trendColor = scheme.error;
      trendIcon = Icons.arrow_upward;
    } else if (decreased) {
      trendColor = _decreaseColor;
      trendIcon = Icons.arrow_downward;
    } else {
      trendColor = scheme.onSurfaceVariant;
      trendIcon = Icons.remove;
    }

    final percent = dashboard.trendRatio.abs() * 100;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Label(
            icon: Icons.receipt_long_outlined,
            text: 'Spent this month',
            color: scheme.onSurfaceVariant,
          ),
          const SizedBox(height: 10),
          CurrencyText(
            amount: dashboard.currentSpend,
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(trendIcon, size: 18, color: trendColor),
              const SizedBox(width: 4),
              Text(
                '${percent.toStringAsFixed(1)}%',
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: trendColor,
                      fontWeight: FontWeight.w600,
                    ),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  'vs last month '
                  '(${_compact(dashboard.lastSpend, currencyCode)})',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static String _compact(double value, String currencyCode) {
    return NumberFormat.compactCurrency(
      locale: 'en_US',
      symbol: currencySymbol(currencyCode),
      decimalDigits: 0,
    ).format(value);
  }
}

class _Label extends StatelessWidget {
  const _Label({required this.icon, required this.text, required this.color});

  final IconData icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 6),
        Text(
          text,
          style: Theme.of(
            context,
          ).textTheme.labelMedium?.copyWith(color: color),
        ),
      ],
    );
  }
}
