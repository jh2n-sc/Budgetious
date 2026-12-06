import 'package:budgetious/core/domain/month_bounds.dart';
import 'package:budgetious/features/budgets/domain/budget.dart';
import 'package:budgetious/features/budgets/domain/budget_credit.dart';
import 'package:budgetious/features/expenses/domain/expense.dart';
import 'package:budgetious/features/savings/domain/leftover_calculator.dart';
import 'package:budgetious/features/savings/domain/leftover_pool.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 3, 15);
  final timestamp = DateTime(2026, 1, 1);

  Budget monthlyBudget({
    String id = 'food',
    double amount = 1000,
    DateTime? createdAt,
    BudgetType type = BudgetType.monthly,
  }) {
    final created = createdAt ?? DateTime(2026, 1, 5);
    return Budget(
      id: id,
      name: id,
      categoryId: 'cat-food',
      amount: amount,
      periodStart: DateTime(created.year, created.month),
      periodEnd: DateTime(created.year, created.month + 1, 0),
      createdAt: created,
      updatedAt: created,
      type: type,
    );
  }

  Expense expense(
    String id,
    double amount,
    DateTime spentAt, {
    String? budgetId,
  }) {
    return Expense(
      id: id,
      budgetId: budgetId,
      categoryId: 'cat-food',
      amount: amount,
      spentAt: spentAt,
      createdAt: spentAt,
      updatedAt: spentAt,
    );
  }

  LeftoverPool pool({
    DateTime? lastClosedMonth,
    double available = 0,
  }) {
    return LeftoverPool(
      id: 'pool',
      lastClosedMonth: lastClosedMonth ?? DateTime(2025, 12),
      available: available,
      createdAt: timestamp,
      updatedAt: timestamp,
    );
  }

  test('closes completed months into the pool', () {
    final rollover = LeftoverCalculator.closeCompletedMonths(
      budgets: [monthlyBudget()],
      expenses: [
        expense('jan', 250, DateTime(2026, 1, 12), budgetId: 'food'),
        expense('feb', 900, DateTime(2026, 2, 1), budgetId: 'food'),
      ],
      pool: pool(lastClosedMonth: DateTime(2025, 12)),
      monthStartDay: 1,
      now: now,
    );

    // Only the months after the stored watermark are closed: January keeps 750
    // and February 100.
    expect(rollover.available, 850);
    final saved = rollover.pool;
    expect(saved, isNotNull);
    expect(saved!.lastClosedMonth, DateTime(2026, 2));
    expect(saved.available, 850);
    expect(saved.id, 'pool');
    expect(saved.createdAt, timestamp);
    expect(saved.updatedAt, now);
  });

  test('re-running on the persisted pool is idempotent', () {
    LeftoverRollover run() => LeftoverCalculator.closeCompletedMonths(
          budgets: [monthlyBudget()],
          expenses: [
            expense('jan', 250, DateTime(2026, 1, 12), budgetId: 'food'),
          ],
          pool: pool(lastClosedMonth: DateTime(2025, 12)),
          monthStartDay: 1,
          now: now,
        );

    final first = run();
    final second = LeftoverCalculator.closeCompletedMonths(
      budgets: [monthlyBudget()],
      expenses: [
        expense('jan', 250, DateTime(2026, 1, 12), budgetId: 'food'),
      ],
      pool: first.pool,
      monthStartDay: 1,
      now: now,
    );

    expect(first.available, 1750);
    expect(second.available, first.available);
    expect(second.pool, isNull, reason: 'nothing left to close or rewrite');
  });

  test('nothing to close leaves the stored pool untouched', () {
    final rollover = LeftoverCalculator.closeCompletedMonths(
      budgets: [monthlyBudget()],
      expenses: [
        expense('feb', 400, DateTime(2026, 2, 10), budgetId: 'food'),
      ],
      pool: pool(lastClosedMonth: DateTime(2026, 2), available: 1200),
      monthStartDay: 1,
      now: now,
    );

    expect(rollover.available, 1200);
    expect(rollover.pool, isNull);
  });

  test('an overspent month is clamped to zero instead of going negative', () {
    final rollover = LeftoverCalculator.closeCompletedMonths(
      budgets: [monthlyBudget()],
      expenses: [
        expense('jan', 4000, DateTime(2026, 1, 20), budgetId: 'food'),
      ],
      pool: pool(lastClosedMonth: DateTime(2025, 12), available: 500),
      monthStartDay: 1,
      now: now,
    );

    // January is clamped to 0 and February contributes its full ceiling.
    expect(rollover.available, 1500);
  });

  test('budget credits raise the closed month without touching the ceiling',
      () {
    final rollover = LeftoverCalculator.closeCompletedMonths(
      budgets: [monthlyBudget()],
      expenses: [
        expense('jan', 1000, DateTime(2026, 1, 20), budgetId: 'food'),
      ],
      credits: [
        BudgetCredit(
          id: 'credit-1',
          budgetId: 'food',
          month: DateTime(2026, 1),
          amount: 300,
          createdAt: timestamp,
        ),
      ],
      pool: pool(lastClosedMonth: DateTime(2025, 12)),
      monthStartDay: 1,
      now: now,
    );

    // 1000 ceiling + 300 credit - 1000 spent for January, plus February.
    expect(rollover.available, 1300);
  });

  test('credits in another month are not counted', () {
    final rollover = LeftoverCalculator.closeCompletedMonths(
      budgets: [monthlyBudget()],
      expenses: [
        expense('jan', 1000, DateTime(2026, 1, 20), budgetId: 'food'),
      ],
      credits: [
        BudgetCredit(
          id: 'credit-march',
          budgetId: 'food',
          month: DateTime(2026, 3),
          amount: 5000,
          createdAt: timestamp,
        ),
      ],
      pool: pool(lastClosedMonth: DateTime(2025, 12)),
      monthStartDay: 1,
      now: now,
    );

    expect(rollover.available, 1000);
  });

  test('off-budget expenses never eat into the leftover', () {
    final rollover = LeftoverCalculator.closeCompletedMonths(
      budgets: [
        monthlyBudget(),
        monthlyBudget(
          id: 'set-aside',
          amount: 500,
          type: BudgetType.offBudget,
        ),
      ],
      expenses: [
        expense('jan', 200, DateTime(2026, 1, 9), budgetId: 'food'),
        expense('off', 400, DateTime(2026, 1, 10), budgetId: 'set-aside'),
      ],
      pool: pool(lastClosedMonth: DateTime(2025, 12)),
      monthStartDay: 1,
      now: now,
    );

    // Only the 1000 monthly ceiling counts; February adds another 1000.
    expect(rollover.available, 1800);
  });

  test('no monthly budgets yields no leftover and no pool write', () {
    final rollover = LeftoverCalculator.closeCompletedMonths(
      budgets: [
        monthlyBudget(id: 'set-aside', type: BudgetType.offBudget),
      ],
      expenses: const [],
      pool: pool(lastClosedMonth: DateTime(2025, 12), available: 999),
      monthStartDay: 1,
      now: now,
    );

    expect(rollover.available, 0);
    expect(rollover.pool, isNull);
  });

  test('closes months on the configured start day', () {
    const startDay = 25;
    final currentMonth = MonthBounds.monthStart(now, startDay);
    final previousMonth =
        MonthBounds.previousMonthStart(currentMonth, startDay);
    final inside = DateTime(
      previousMonth.year,
      previousMonth.month,
      previousMonth.day + 1,
    );

    final rollover = LeftoverCalculator.closeCompletedMonths(
      budgets: [monthlyBudget()],
      expenses: [
        expense('inside', 100, inside),
        // Same instant as the exclusive end of the closed month: excluded.
        expense(
          'edge',
          5000,
          MonthBounds.nextMonthStart(previousMonth, startDay),
        ),
      ],
      pool: pool(
        lastClosedMonth:
            MonthBounds.previousMonthStart(previousMonth, startDay),
      ),
      monthStartDay: startDay,
      now: now,
    );

    // Only the month starting on the 25th is completed; its 1000 ceiling keeps
    // 900 after 100 spent.
    expect(rollover.available, 900);
    expect(rollover.pool?.lastClosedMonth, previousMonth);
  });

  test('a day-1 persisted pool is snapped back onto the start day', () {
    const startDay = 25;
    final currentMonth = MonthBounds.monthStart(now, startDay);
    final previousMonth =
        MonthBounds.previousMonthStart(currentMonth, startDay);

    // `leftovers.csv` stores YYYY-MM, so the month reads back on day 1.
    final rollover = LeftoverCalculator.closeCompletedMonths(
      budgets: [monthlyBudget()],
      expenses: const [],
      pool: pool(
        lastClosedMonth: DateTime(previousMonth.year, previousMonth.month),
        available: 250,
      ),
      monthStartDay: startDay,
      now: now,
    );

    expect(rollover.available, 250);
    expect(rollover.pool, isNull);
  });

  test('no pool in the creation month closes nothing', () {
    final rollover = LeftoverCalculator.closeCompletedMonths(
      budgets: [monthlyBudget(createdAt: DateTime(2026, 1, 5))],
      expenses: [
        expense('jan', 200, DateTime(2026, 1, 12), budgetId: 'food'),
      ],
      pool: null,
      monthStartDay: 1,
      now: DateTime(2026, 1, 20),
    );

    expect(rollover.available, 0);
    expect(rollover.pool, isNull);
  });

  test('the first rollover closes the creation month, not the month before it',
      () {
    final rollover = LeftoverCalculator.closeCompletedMonths(
      budgets: [monthlyBudget(createdAt: DateTime(2026, 1, 5))],
      expenses: [
        expense('jan', 250, DateTime(2026, 1, 12), budgetId: 'food'),
      ],
      credits: [
        BudgetCredit(
          id: 'credit-jan',
          budgetId: 'food',
          month: DateTime(2026, 1),
          amount: 100,
          createdAt: timestamp,
        ),
      ],
      pool: null,
      monthStartDay: 1,
      now: DateTime(2026, 2, 10),
    );

    // January only: 1000 ceiling + 100 credit - 250 spent.
    expect(rollover.available, 850);
    expect(rollover.pool?.lastClosedMonth, DateTime(2026, 1));
  });

  test('a later rollover closes only the months after the watermark', () {
    final rollover = LeftoverCalculator.closeCompletedMonths(
      budgets: [monthlyBudget(createdAt: DateTime(2026, 1, 5))],
      expenses: [
        expense('jan', 250, DateTime(2026, 1, 12), budgetId: 'food'),
        expense('feb', 400, DateTime(2026, 2, 12), budgetId: 'food'),
      ],
      pool: pool(lastClosedMonth: DateTime(2026, 1), available: 850),
      monthStartDay: 1,
      now: DateTime(2026, 3, 15),
    );

    // January stays closed at 850; February adds its 600.
    expect(rollover.available, 1450);
    expect(rollover.pool?.lastClosedMonth, DateTime(2026, 2));
  });

  test('a multi-month gap closes every month in between', () {
    final rollover = LeftoverCalculator.closeCompletedMonths(
      budgets: [monthlyBudget(createdAt: DateTime(2026, 1, 5))],
      expenses: [
        expense('feb', 400, DateTime(2026, 2, 12), budgetId: 'food'),
      ],
      pool: pool(lastClosedMonth: DateTime(2026, 1), available: 850),
      monthStartDay: 1,
      now: DateTime(2026, 4, 3),
    );

    // February keeps 600 and March its full 1000.
    expect(rollover.available, 2450);
    expect(rollover.pool?.lastClosedMonth, DateTime(2026, 3));
  });

  group('v1.1 blocker regressions (B1, B2)', () {
    test('B1: budget created in March does not retroactively inflate Jan/Feb',
        () {
      final rollover = LeftoverCalculator.closeCompletedMonths(
        budgets: [
          monthlyBudget(
            id: 'food',
            amount: 500,
            createdAt: DateTime(2026, 1, 1),
          ),
          monthlyBudget(
            id: 'transport',
            amount: 300,
            createdAt: DateTime(2026, 3, 1),
          ),
        ],
        expenses: const [],
        pool: pool(lastClosedMonth: DateTime(2025, 12)),
        monthStartDay: 1,
        now: DateTime(2026, 4, 10),
      );

      // Jan: 500, Feb: 500, Mar: 800 => 1800 (not 3 * 800 = 2400).
      expect(rollover.available, 1800);
    });

    test('B1: future-dated budget does not inflate earlier closed months', () {
      final rollover = LeftoverCalculator.closeCompletedMonths(
        budgets: [
          monthlyBudget(
            id: 'food',
            amount: 500,
            createdAt: DateTime(2026, 1, 1),
          ),
          Budget(
            id: 'vacation',
            name: 'Vacation',
            categoryId: 'cat-food',
            amount: 4000,
            periodStart: DateTime(2026, 6, 1),
            periodEnd: DateTime(2026, 6, 30),
            createdAt: DateTime(2026, 3, 1),
            updatedAt: DateTime(2026, 3, 1),
            type: BudgetType.monthly,
          ),
        ],
        expenses: const [],
        pool: pool(lastClosedMonth: DateTime(2025, 12)),
        monthStartDay: 1,
        now: DateTime(2026, 4, 10),
      );

      // Jan..Mar each only had the 500 budget => 1500 (not 13500).
      expect(rollover.available, 1500);
    });

    test(
      'B2: credit created mid-period with monthStartDay=25 counts in that period',
      () {
        final periodStart = DateTime(2026, 2, 25);
        final periodEnd = DateTime(2026, 3, 24);
        final rollover = LeftoverCalculator.closeCompletedMonths(
          budgets: [
            Budget(
              id: 'food',
              name: 'Food',
              categoryId: 'cat-food',
              amount: 1000,
              periodStart: periodStart,
              periodEnd: periodEnd,
              createdAt: periodStart,
              updatedAt: periodStart,
              type: BudgetType.monthly,
            ),
          ],
          expenses: [
            expense('mar-spend', 900, DateTime(2026, 3, 5), budgetId: 'food'),
          ],
          credits: [
            BudgetCredit(
              id: 'cred-1',
              budgetId: 'food',
              month: DateTime(2026, 3, 1),
              amount: 200,
              createdAt: DateTime(2026, 3, 1),
            ),
          ],
          pool: pool(lastClosedMonth: DateTime(2026, 1)),
          monthStartDay: 25,
          now: DateTime(2026, 3, 26),
        );

        // 1000 ceiling + 200 credit - 900 spend = 300 leftover.
        expect(rollover.available, 300);
      },
    );
  });
}
