import 'package:budgetious/features/budgets/domain/budget.dart';
import 'package:budgetious/features/expenses/domain/expense.dart';
import 'package:budgetious/features/home/domain/home_dashboard.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 3, 15);
  final timestamp = DateTime.utc(2026, 1, 1);

  Budget budget({
    required String id,
    required String categoryId,
    required double amount,
    required DateTime start,
    required DateTime end,
  }) {
    return Budget(
      id: id,
      name: id,
      categoryId: categoryId,
      amount: amount,
      periodStart: start,
      periodEnd: end,
      createdAt: timestamp,
      updatedAt: timestamp,
    );
  }

  Expense expense({
    required String id,
    required String categoryId,
    required double amount,
    required DateTime spentAt,
  }) {
    return Expense(
      id: id,
      categoryId: categoryId,
      amount: amount,
      spentAt: spentAt,
      createdAt: spentAt,
      updatedAt: spentAt,
    );
  }

  final budgets = [
    budget(
      id: 'food',
      categoryId: 'cat-food',
      amount: 1000,
      start: DateTime(2026, 3, 1),
      end: DateTime(2026, 3, 31),
    ),
    budget(
      id: 'transport',
      categoryId: 'cat-transport',
      amount: 400,
      start: DateTime(2026, 3, 1),
      end: DateTime(2026, 3, 31),
    ),
    budget(
      id: 'old-food',
      categoryId: 'cat-food',
      amount: 999,
      start: DateTime(2026, 2, 1),
      end: DateTime(2026, 2, 28),
    ),
  ];

  final expenses = [
    expense(
      id: 'e1',
      categoryId: 'cat-food',
      amount: 100,
      spentAt: DateTime(2026, 3, 2),
    ),
    expense(
      id: 'e2',
      categoryId: 'cat-food',
      amount: 300,
      spentAt: DateTime(2026, 3, 10),
    ),
    expense(
      id: 'e3',
      categoryId: 'cat-transport',
      amount: 200,
      spentAt: DateTime(2026, 3, 20),
    ),
    expense(
      id: 'e4',
      categoryId: 'cat-food',
      amount: 300,
      spentAt: DateTime(2026, 2, 5),
    ),
  ];

  HomeDashboard buildDashboard() =>
      HomeDashboard.from(now: now, budgets: budgets, expenses: expenses);

  test('budget limit only includes budgets overlapping the current month', () {
    final dashboard = buildDashboard();

    expect(dashboard.budgetLimit, 1400);
  });

  test('current and previous month spending are separated', () {
    final dashboard = buildDashboard();

    expect(dashboard.currentSpend, 600);
    expect(dashboard.lastSpend, 300);
  });

  test('trend reflects an increase over last month', () {
    final dashboard = buildDashboard();

    expect(dashboard.spendingIncreased, isTrue);
    expect(dashboard.spendingDecreased, isFalse);
    expect(dashboard.trendRatio, closeTo(1.0, 0.0001));
  });

  test('trend treats a jump from zero as a full increase', () {
    final dashboard = HomeDashboard.from(
      now: now,
      budgets: budgets,
      expenses: [
        expense(
          id: 'only',
          categoryId: 'cat-food',
          amount: 25,
          spentAt: DateTime(2026, 3, 1),
        ),
      ],
    );

    expect(dashboard.lastSpend, 0);
    expect(dashboard.trendRatio, 1);
    expect(dashboard.spendingIncreased, isTrue);
  });

  test('category spending is ranked highest first', () {
    final dashboard = buildDashboard();

    expect(dashboard.categorySpending, hasLength(2));
    expect(dashboard.categorySpending.first.categoryId, 'cat-food');
    expect(dashboard.categorySpending.first.amount, 400);
    expect(dashboard.categorySpending.last.categoryId, 'cat-transport');
    expect(dashboard.categorySpending.last.amount, 200);
  });

  test('progress series accumulates current and previous month spending', () {
    final series = buildDashboard().progressFor(null);

    expect(series.budgetLimit, 1400);
    expect(series.daysInCurrentMonth, 31);
    expect(series.daysInLastMonth, 28);
    expect(series.currentCumulative.length, 31);
    expect(series.lastCumulative.length, 28);
    expect(series.currentCumulative[0], 0);
    expect(series.currentCumulative[1], 100);
    expect(series.currentCumulative[9], 400);
    expect(series.currentCumulative.last, 600);
    expect(series.lastCumulative[4], 300);
    expect(series.lastCumulative.last, 300);
  });

  test('progress series can be filtered by category', () {
    final series = buildDashboard().progressFor('cat-food');

    expect(series.budgetLimit, 1000);
    expect(series.currentCumulative.last, 400);
    expect(series.lastCumulative.last, 300);
  });

  test('empty dashboard reports no progress', () {
    final dashboard = HomeDashboard.from(
      now: now,
      budgets: const [],
      expenses: const [],
    );

    expect(dashboard.progressFor(null).isEmpty, isTrue);
    expect(dashboard.categorySpending, isEmpty);
  });

  test('off-budget budgets are excluded from the ceiling', () {
    final setAside = budget(
      id: 'set-aside',
      categoryId: 'cat-food',
      amount: 500,
      start: DateTime(2026, 3, 1),
      end: DateTime(2026, 3, 31),
    ).copyWith(type: BudgetType.offBudget);

    final dashboard = HomeDashboard.from(
      now: now,
      budgets: [...budgets, setAside],
      expenses: expenses,
    );

    expect(dashboard.budgetLimit, 1400);
  });

  test('leftover is ceiling minus spend, floored at zero', () {
    expect(buildDashboard().leftover, 800);

    final overspent = HomeDashboard.from(
      now: now,
      budgets: budgets,
      expenses: [
        expense(
          id: 'big',
          categoryId: 'cat-food',
          amount: 5000,
          spentAt: DateTime(2026, 3, 2),
        ),
      ],
    );
    expect(overspent.leftover, 0);
  });
}
