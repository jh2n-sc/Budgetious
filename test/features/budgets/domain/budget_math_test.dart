import 'package:budgetious/features/budgets/domain/budget.dart';
import 'package:budgetious/features/budgets/domain/budget_math.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final budget = Budget(
    id: 'budget-1',
    name: 'Food',
    categoryId: 'cat-1',
    amount: 500,
    periodStart: DateTime.utc(2026, 1, 1),
    periodEnd: DateTime.utc(2026, 1, 31),
    createdAt: DateTime.utc(2026, 1, 1),
    updatedAt: DateTime.utc(2026, 1, 1),
  );

  test('remaining subtracts spending from the limit', () {
    expect(BudgetMath.remaining(budget, 200), 300);
    expect(BudgetMath.remaining(budget, 650), -150);
  });

  test('spentRatio is spending over the limit', () {
    expect(BudgetMath.spentRatio(budget, 250), 0.5);
  });

  test('spentRatio clamps between 0 and 1', () {
    expect(BudgetMath.spentRatio(budget, -50), 0);
    expect(BudgetMath.spentRatio(budget, 900), 1);
  });

  test('isOverBudget is true only above the limit', () {
    expect(BudgetMath.isOverBudget(budget, 500), isFalse);
    expect(BudgetMath.isOverBudget(budget, 500.01), isTrue);
  });

  test('zero limit handles spending safely', () {
    final zero = budget.copyWith(amount: 0);
    expect(BudgetMath.spentRatio(zero, 10), 1);
    expect(BudgetMath.spentRatio(zero, 0), 0);
  });

  test('BudgetSummary derives remaining, ratio and over-budget', () {
    final summary = BudgetSummary(budget: budget, totalSpent: 600);

    expect(summary.remaining, -100);
    expect(summary.spentRatio, 1);
    expect(summary.remainingRatio, 0);
    expect(summary.isOverBudget, isTrue);
  });

  test('remainingRatio is 1 when unspent, tracks remaining, and clamps to 0',
      () {
    expect(BudgetMath.remainingRatio(budget, 0), 1.0);
    expect(BudgetMath.remainingRatio(budget, 200), 0.6);
    expect(BudgetMath.remainingRatio(budget, 500), 0.0);
    expect(BudgetMath.remainingRatio(budget, 650), 0.0);
    expect(BudgetMath.remainingRatio(budget.copyWith(amount: 0), 0), 0.0);

    final credited =
        BudgetSummary(budget: budget, totalSpent: 250, credit: 500);
    expect(credited.remainingRatio, 0.75);
    expect(BudgetSummary(budget: budget, totalSpent: 0).remainingRatio, 1.0);
  });
}
