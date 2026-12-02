import 'budget.dart';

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
