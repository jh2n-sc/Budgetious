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

  static bool isOverBudget(Budget budget, double totalSpent) {
    return totalSpent > budget.amount;
  }
}

class BudgetSummary {
  const BudgetSummary({required this.budget, required this.totalSpent});

  final Budget budget;
  final double totalSpent;

  double get remaining => BudgetMath.remaining(budget, totalSpent);

  double get spentRatio => BudgetMath.spentRatio(budget, totalSpent);

  bool get isOverBudget => BudgetMath.isOverBudget(budget, totalSpent);
}
