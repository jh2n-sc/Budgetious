import 'package:budgetious/features/expenses/domain/expense.dart';

import 'budget.dart';

/// Totals expenses per budget id, counting only expenses that fall inside the
/// budget's own period. This lets a recurring budget reset its spending each
/// month even though the row (and id) is rolled forward in place.
///
/// Expenses without a budget id, or booked against an unknown budget, are
/// ignored.
Map<String, double> computeSpentByBudget(
  List<Budget> budgets,
  List<Expense> expenses,
) {
  final budgetsById = {for (final budget in budgets) budget.id: budget};
  final totals = <String, double>{};

  for (final expense in expenses) {
    final budgetId = expense.budgetId;
    if (budgetId == null || budgetId.isEmpty) {
      continue;
    }
    final budget = budgetsById[budgetId];
    if (budget == null) {
      continue;
    }
    if (!_withinPeriod(expense.spentAt, budget)) {
      continue;
    }
    totals[budgetId] = (totals[budgetId] ?? 0.0) + expense.amount;
  }

  return totals;
}

bool _withinPeriod(DateTime spentAt, Budget budget) {
  final start = DateTime(
    budget.periodStart.year,
    budget.periodStart.month,
    budget.periodStart.day,
  );
  final endExclusive = DateTime(
    budget.periodEnd.year,
    budget.periodEnd.month,
    budget.periodEnd.day,
  ).add(const Duration(days: 1));
  return !spentAt.isBefore(start) && spentAt.isBefore(endExclusive);
}

abstract final class BudgetMath {
  static double remaining(Budget budget, double totalSpent) {
    return budget.amount - totalSpent;
  }

  static double spentRatio(Budget budget, double totalSpent) {
    if (budget.amount <= 0) {
      return totalSpent > 0 ? 1.0 : 0.0;
    }
    return (totalSpent / budget.amount).clamp(0.0, 1.0).toDouble();
  }

  static double remainingRatio(Budget budget, double totalSpent) {
    if (budget.amount <= 0) {
      return 0.0;
    }
    return ((budget.amount - totalSpent) / budget.amount)
        .clamp(0.0, 1.0)
        .toDouble();
  }

  static bool isOverBudget(Budget budget, double totalSpent) {
    return totalSpent > budget.amount;
  }
}

class BudgetSummary {
  const BudgetSummary({
    required this.budget,
    required this.totalSpent,
    this.credit = 0,
  });

  final Budget budget;
  final double totalSpent;
  final double credit;

  double get availableAmount => budget.amount + credit;

  double get remaining => availableAmount - totalSpent;

  double get spentRatio {
    if (availableAmount <= 0) {
      return totalSpent > 0 ? 1.0 : 0.0;
    }
    return (totalSpent / availableAmount).clamp(0.0, 1.0).toDouble();
  }

  double get remainingRatio {
    if (availableAmount <= 0) {
      return 0.0;
    }
    return (remaining / availableAmount).clamp(0.0, 1.0).toDouble();
  }

  bool get isOverBudget => totalSpent > availableAmount;
}
