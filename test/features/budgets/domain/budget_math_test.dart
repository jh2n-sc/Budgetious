import 'package:budgetious/features/budgets/domain/budget.dart';
import 'package:budgetious/features/budgets/domain/budget_math.dart';
import 'package:budgetious/features/expenses/domain/expense.dart';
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

  Expense expense(
    String id,
    double amount,
    DateTime spentAt, {
    String? budgetId,
  }) {
    return Expense(
      id: id,
      budgetId: budgetId,
      categoryId: 'cat-1',
      amount: amount,
      spentAt: spentAt,
      createdAt: spentAt,
      updatedAt: spentAt,
    );
  }

  group('computeSpentByBudget', () {
    test('counts only expenses inside each budget period', () {
      final totals = computeSpentByBudget(
        [budget],
        [
          expense(
            'inside',
            100,
            DateTime(2026, 1, 10),
            budgetId: 'budget-1',
          ),
          expense(
            'last-day',
            50,
            DateTime(2026, 1, 31, 23, 59),
            budgetId: 'budget-1',
          ),
          expense(
            'before',
            999,
            DateTime(2026, 1, 1).subtract(
              const Duration(minutes: 1),
            ),
            budgetId: 'budget-1',
          ),
          expense(
            'after',
            999,
            DateTime(2026, 2, 1),
            budgetId: 'budget-1',
          ),
        ],
      );

      expect(totals, {'budget-1': 150});
    });

    test('ignores expenses without a budget id or for unknown budgets', () {
      final totals = computeSpentByBudget(
        [budget],
        [
          expense('unbudgeted', 70, DateTime(2026, 1, 5)),
          expense('unknown', 80, DateTime(2026, 1, 5), budgetId: 'other'),
          expense('known', 25, DateTime(2026, 1, 5), budgetId: 'budget-1'),
        ],
      );

      expect(totals.keys, ['budget-1']);
      expect(totals['budget-1'], 25);
    });

    test('returns an empty map when there are no expenses', () {
      expect(computeSpentByBudget([budget], const []), isEmpty);
    });

    test('a recurring budget resets once its period is rolled forward', () {
      final rolled = budget.copyWith(
        periodStart: DateTime(2026, 2, 1),
        periodEnd: DateTime(2026, 2, 28),
      );

      final totals = computeSpentByBudget(
        [rolled],
        [
          expense('january', 400, DateTime(2026, 1, 15), budgetId: 'budget-1'),
          expense('february', 120, DateTime(2026, 2, 3), budgetId: 'budget-1'),
        ],
      );

      expect(totals['budget-1'], 120);
    });
  });
}
