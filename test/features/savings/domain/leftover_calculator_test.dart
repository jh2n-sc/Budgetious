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

    // December keeps its whole ceiling, January keeps 750 and February 100.
    expect(rollover.available, 1750);
    final saved = rollover.pool;
    expect(saved, isNotNull);
    expect(saved!.lastClosedMonth, DateTime(2026, 2));
    expect(saved.available, 1750);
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
    final seedMonth = MonthBounds.previousMonthStart(previousMonth, startDay);

    final rollover = LeftoverCalculator.closeCompletedMonths(
      budgets: [monthlyBudget()],
      expenses: [
        expense(
          'inside-december',
          100,
          DateTime(
            seedMonth.year,
            seedMonth.month,
            MonthBounds.daysInMonth(seedMonth.year, seedMonth.month),
          ),
        ),
      ],
      pool: pool(lastClosedMonth: seedMonth),
      monthStartDay: startDay,
      now: now,
    );

    // Only December is completed; its 1000 ceiling keeps 900 after 100 spent.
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
}
