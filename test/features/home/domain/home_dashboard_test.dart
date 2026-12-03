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
    String? budgetId,
  }) {
    return Expense(
      id: id,
      budgetId: budgetId,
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

  group('elapsed-day projection', () {
    // March 2026 has 31 days; on Mar 15 exactly 15 days have elapsed and the
    // only current-month expenses are e1 (Mar 2, 100) and e2 (Mar 10, 300).
    // e3 is dated Mar 20 - after today - and must not feed the pace.
    HomeDashboard buildWithToday({
      required DateTime today,
      DateTime? month,
      int monthStartDay = 1,
      List<Expense>? withExpenses,
    }) {
      return HomeDashboard.from(
        now: month ?? now,
        today: today,
        budgets: budgets,
        expenses: withExpenses ?? expenses,
        monthStartDay: monthStartDay,
      );
    }

    test('projects the month-end total from the pace so far', () {
      final dashboard = buildWithToday(today: DateTime(2026, 3, 15));
      final series = dashboard.progressFor(null);

      expect(dashboard.elapsedDays, 15);
      expect(series.elapsedDays, 15);
      expect(series.isCurrentMonth, isTrue);
      // Only days 0..14 count: e3 (Mar 20) is ignored.
      expect(series.currentCumulative[14], 400);
      expect(series.currentCumulative.last, 600);
      expect(series.dailyPace, closeTo(400 / 15, 1e-9));
      expect(series.hasProjection, isTrue);
      expect(series.projectedCumulative, hasLength(17));
      expect(series.projectedCumulative.first, 400);
      expect(series.projectedCumulative.last, closeTo((400 / 15) * 31, 1e-9));
      expect(series.projectedTotal, closeTo((400 / 15) * 31, 1e-9));
      expect(
        series.projectedCumulative.last,
        closeTo(series.projectedTotal!, 1e-9),
      );
    });

    test('projects a filtered category from its own pace', () {
      final series =
          buildWithToday(today: DateTime(2026, 3, 15)).progressFor('cat-food');

      expect(series.budgetLimit, 1000);
      expect(series.elapsedDays, 15);
      // Food spend to date is 400 (e1 + e2); e4 is in the previous month.
      expect(series.projectedCumulative.first, 400);
      expect(series.dailyPace, closeTo(400 / 15, 1e-9));
      expect(series.projectedTotal, closeTo((400 / 15) * 31, 1e-9));
    });

    test('day 1 has no projection yet', () {
      final dashboard = buildWithToday(today: DateTime(2026, 3, 1));
      final series = dashboard.progressFor(null);

      expect(dashboard.elapsedDays, 1);
      expect(series.elapsedDays, 1);
      expect(series.hasProjection, isFalse);
      expect(series.projectedCumulative, isEmpty);
      expect(series.projectedTotal, isNull);
    });

    test('zero spend to date has no projection', () {
      final series = buildWithToday(
        today: DateTime(2026, 3, 15),
        withExpenses: [
          expense(
            id: 'future',
            categoryId: 'cat-food',
            amount: 250,
            spentAt: DateTime(2026, 3, 20),
          ),
        ],
      ).progressFor(null);

      expect(series.elapsedDays, 15);
      expect(series.dailyPace, 0);
      expect(series.hasProjection, isFalse);
      expect(series.projectedTotal, isNull);
    });

    test('a completed past month is never projected', () {
      final dashboard = buildWithToday(
        today: DateTime(2026, 3, 15),
        month: DateTime(2026, 2, 1),
      );
      final series = dashboard.progressFor(null);

      expect(dashboard.elapsedDays, 28);
      expect(series.elapsedDays, 28);
      expect(series.isCurrentMonth, isFalse);
      expect(series.hasProjection, isFalse);
      expect(series.projectedTotal, isNull);
    });

    test('a future month has zero elapsed days', () {
      final dashboard = buildWithToday(
        today: DateTime(2026, 3, 15),
        month: DateTime(2026, 4, 1),
      );
      final series = dashboard.progressFor(null);

      expect(dashboard.elapsedDays, 0);
      expect(series.elapsedDays, 0);
      expect(series.isCurrentMonth, isFalse);
      expect(series.dailyPace, 0);
      expect(series.hasProjection, isFalse);
      expect(series.projectedTotal, isNull);
    });

    test('custom month start day shifts the elapsed day count', () {
      final dashboard = buildWithToday(
        today: DateTime(2026, 3, 15),
        monthStartDay: 25,
        withExpenses: const [],
      );
      final series = dashboard.progressFor(null);

      expect(dashboard.currentMonthStart, DateTime(2026, 2, 25));
      expect(dashboard.daysInCurrentMonth, 28);
      expect(dashboard.elapsedDays, 19);
      expect(series.elapsedDays, 19);
    });
  });

  group('configurable month start day', () {
    // With start day 25 the budget month holding Mar 15 2026 runs from
    // Feb 25 to Mar 25, and the previous one from Jan 25 to Feb 25.
    HomeDashboard buildWithStartDay({
      int monthStartDay = 25,
      List<Expense>? withExpenses,
    }) {
      return HomeDashboard.from(
        now: now,
        budgets: budgets,
        expenses: withExpenses ?? expenses,
        monthStartDay: monthStartDay,
      );
    }

    test('month bounds follow the configured start day', () {
      final dashboard = buildWithStartDay();

      expect(dashboard.currentMonthStart, DateTime(2026, 2, 25));
      expect(dashboard.currentMonthEndExclusive, DateTime(2026, 3, 25));
      expect(dashboard.lastMonthStart, DateTime(2026, 1, 25));
      expect(dashboard.daysInCurrentMonth, 28);
      expect(dashboard.daysInLastMonth, 31);
    });

    test('spending is bucketed by budget month, not calendar month', () {
      final dashboard = buildWithStartDay(
        withExpenses: [
          expense(
            id: 'feb-26',
            categoryId: 'cat-food',
            amount: 40,
            spentAt: DateTime(2026, 2, 26),
          ),
          expense(
            id: 'early-feb',
            categoryId: 'cat-food',
            amount: 60,
            spentAt: DateTime(2026, 2, 20),
          ),
          expense(
            id: 'mar-2',
            categoryId: 'cat-food',
            amount: 100,
            spentAt: DateTime(2026, 3, 2),
          ),
          expense(
            id: 'mar-20',
            categoryId: 'cat-food',
            amount: 30,
            spentAt: DateTime(2026, 3, 20),
          ),
          expense(
            id: 'mar-25',
            categoryId: 'cat-food',
            amount: 999,
            spentAt: DateTime(2026, 3, 25),
          ),
        ],
      );

      // Feb 20 belongs to the previous budget month; Feb 26 and the March
      // dates up to Mar 24 belong to the current one.
      expect(dashboard.currentSpend, 170);
      expect(dashboard.lastSpend, 60);
      expect(dashboard.categorySpending.single.amount, 170);
    });

    test('progress indices are relative to the budget month start', () {
      final series = buildWithStartDay(
        withExpenses: [
          expense(
            id: 'early-feb',
            categoryId: 'cat-food',
            amount: 60,
            spentAt: DateTime(2026, 2, 20),
          ),
          expense(
            id: 'mar-2',
            categoryId: 'cat-food',
            amount: 100,
            spentAt: DateTime(2026, 3, 2),
          ),
          expense(
            id: 'mar-20',
            categoryId: 'cat-food',
            amount: 30,
            spentAt: DateTime(2026, 3, 20),
          ),
        ],
      ).progressFor(null);

      expect(series.daysInCurrentMonth, 28);
      expect(series.daysInLastMonth, 31);

      // Feb 25 -> Mar 2 is day 5, Feb 25 -> Mar 20 is day 23.
      expect(series.currentCumulative[4], 0);
      expect(series.currentCumulative[5], 100);
      expect(series.currentCumulative[22], 100);
      expect(series.currentCumulative[23], 130);
      expect(series.currentCumulative.last, 130);

      // Jan 25 -> Feb 20 is day 26.
      expect(series.lastCumulative[25], 0);
      expect(series.lastCumulative[26], 60);
      expect(series.lastCumulative.last, 60);
    });

    test('progress series keeps the category ceiling', () {
      final series = buildWithStartDay().progressFor('cat-food');

      // Both monthly budgets (Mar 1-31 and Feb 1-28) overlap the shifted
      // Feb 25 - Mar 25 window, so their amounts add up.
      expect(series.budgetLimit, 1999);
      expect(
          buildWithStartDay(monthStartDay: 1)
              .progressFor('cat-food')
              .budgetLimit,
          1000);
    });

    test('start day 31 in February does not skip a month', () {
      final dashboard = HomeDashboard.from(
        now: DateTime(2026, 2, 15),
        budgets: const [],
        expenses: [
          expense(
            id: 'jan-31',
            categoryId: 'cat-food',
            amount: 10,
            spentAt: DateTime(2026, 1, 31),
          ),
          expense(
            id: 'feb-27',
            categoryId: 'cat-food',
            amount: 20,
            spentAt: DateTime(2026, 2, 27),
          ),
          expense(
            id: 'mar-2',
            categoryId: 'cat-food',
            amount: 40,
            spentAt: DateTime(2026, 3, 2),
          ),
        ],
        monthStartDay: 31,
      );

      expect(dashboard.currentMonthStart, DateTime(2026, 1, 31));
      expect(dashboard.currentMonthEndExclusive, DateTime(2026, 2, 28));
      expect(dashboard.lastMonthStart, DateTime(2025, 12, 31));
      expect(dashboard.daysInCurrentMonth, 28);
      expect(dashboard.currentSpend, 30);
      expect(dashboard.lastSpend, 0);
    });

    test('start day 1 keeps calendar months', () {
      final dashboard = buildWithStartDay(monthStartDay: 1);

      expect(dashboard.currentMonthStart, DateTime(2026, 3, 1));
      expect(dashboard.currentMonthEndExclusive, DateTime(2026, 4, 1));
      expect(dashboard.lastMonthStart, DateTime(2026, 2, 1));
      expect(dashboard.daysInCurrentMonth, 31);
      expect(dashboard.daysInLastMonth, 28);
    });

    test('monthStartDay is exposed clamped', () {
      expect(buildWithStartDay().monthStartDay, 25);
      expect(buildWithStartDay(monthStartDay: 99).monthStartDay, 31);
    });
  });

  group('off-budget expenses', () {
    final offBudgetBudget = budget(
      id: 'off-budget',
      categoryId: 'cat-food',
      amount: 500,
      start: DateTime(2026, 3, 1),
      end: DateTime(2026, 3, 31),
    ).copyWith(type: BudgetType.offBudget);

    final offBudgetExpense = expense(
      id: 'off-1',
      categoryId: 'cat-food',
      amount: 250,
      spentAt: DateTime(2026, 3, 5),
      budgetId: 'off-budget',
    );

    final lastMonthOffBudgetExpense = expense(
      id: 'off-2',
      categoryId: 'cat-food',
      amount: 175,
      spentAt: DateTime(2026, 2, 10),
      budgetId: 'off-budget',
    );

    final onBudgetExpense = expense(
      id: 'on-1',
      categoryId: 'cat-food',
      amount: 100,
      spentAt: DateTime(2026, 3, 2),
    );

    HomeDashboard build() => HomeDashboard.from(
          now: now,
          today: DateTime(2026, 3, 15),
          budgets: [...budgets, offBudgetBudget],
          expenses: [
            onBudgetExpense,
            offBudgetExpense,
            lastMonthOffBudgetExpense,
            expense(
              id: 'on-2',
              categoryId: 'cat-food',
              amount: 60,
              spentAt: DateTime(2026, 2, 11),
            ),
          ],
        );

    test('do not count toward current spend, last spend or leftover', () {
      final dashboard = build();

      expect(dashboard.budgetLimit, 1400);
      expect(dashboard.currentSpend, 100);
      expect(dashboard.lastSpend, 60);
      expect(dashboard.leftover, 1300);
      expect(dashboard.offBudgetSpend, 250);
    });

    test('are grouped under their own category bucket', () {
      final dashboard = build();

      expect(dashboard.categorySpending, hasLength(2));
      expect(
        dashboard.categorySpending.first.categoryId,
        HomeDashboard.offBudgetCategoryId,
      );
      expect(dashboard.categorySpending.first.amount, 250);
      expect(dashboard.categorySpending.last.categoryId, 'cat-food');
      expect(dashboard.categorySpending.last.amount, 100);
    });

    test('are excluded from the unfiltered progress series', () {
      final series = build().progressFor(null);

      expect(series.budgetLimit, 1400);
      expect(series.currentCumulative.length, 31);
      // Only the on-budget expense counts, on day 2 (index 1).
      expect(series.currentCumulative[1], 100);
      expect(series.currentCumulative.last, 100);
      expect(series.lastCumulative.last, 60);
      expect(series.dailyPace, closeTo(100 / 15, 1e-9));
      expect(series.projectedTotal, closeTo((100 / 15) * 31, 1e-9));
    });

    test('are excluded from a category-filtered progress series', () {
      final series = build().progressFor('cat-food');

      expect(series.currentCumulative.last, 100);
      expect(series.lastCumulative.last, 60);
      expect(series.dailyPace, closeTo(100 / 15, 1e-9));
      expect(series.projectedTotal, closeTo((100 / 15) * 31, 1e-9));
    });

    test('an expense pointing at a monthly budget still counts', () {
      final dashboard = HomeDashboard.from(
        now: now,
        budgets: [...budgets, offBudgetBudget],
        expenses: [
          expense(
            id: 'linked-monthly',
            categoryId: 'cat-food',
            amount: 40,
            spentAt: DateTime(2026, 3, 3),
            budgetId: 'food',
          ),
        ],
      );

      expect(dashboard.currentSpend, 40);
      expect(dashboard.offBudgetSpend, 0);
      expect(
        dashboard.categorySpending.single.categoryId,
        'cat-food',
      );
    });

    test('no off-budget budgets means no off-budget bucket', () {
      final dashboard = HomeDashboard.from(
        now: now,
        budgets: budgets,
        expenses: [
          expense(
            id: 'orphan',
            categoryId: 'cat-food',
            amount: 30,
            spentAt: DateTime(2026, 3, 4),
            budgetId: 'off-budget',
          ),
        ],
      );

      // The referenced budget is not in the list, so the expense is on-budget.
      expect(dashboard.offBudgetSpend, 0);
      expect(dashboard.currentSpend, 30);
      expect(dashboard.categorySpending.single.amount, 30);
    });
  });
}
