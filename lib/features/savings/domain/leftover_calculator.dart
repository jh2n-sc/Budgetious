import 'package:budgetious/core/domain/month_bounds.dart';
import 'package:budgetious/features/budgets/domain/budget.dart';
import 'package:budgetious/features/budgets/domain/budget_credit.dart';
import 'package:budgetious/features/expenses/domain/expense.dart';

import 'leftover_pool.dart';

/// Outcome of closing completed budget months into the leftover pool.
class LeftoverRollover {
  const LeftoverRollover({required this.available, this.pool});

  /// Unspent budget accumulated up to and including the previous month, minus
  /// anything already moved out of the pool.
  final double available;

  /// The pool that has to be persisted, or `null` when the stored pool already
  /// holds exactly this result and nothing needs to be written.
  final LeftoverPool? pool;
}

/// Closes completed budget months into a rollover pool: every finished month
/// contributes its unspent ceiling (`ceiling + credits - spent`, floored at 0)
/// and that sum accumulates in the pool.
///
/// Pure and deterministic: it reads no files and writes nothing, so the caller
/// decides when the returned pool is persisted.
abstract final class LeftoverCalculator {
  /// Rolls [pool] forward through every completed budget month before the one
  /// containing [now], starting after `pool.lastClosedMonth` (or at the earliest
  /// monthly budget's month when no pool exists yet) so each month is closed
  /// exactly once.
  ///
  /// [budgets] are the current budgets; only [BudgetType.monthly] ones count
  /// toward the ceiling, and expenses booked against an off-budget budget are
  /// tracked outside that ceiling, so they never eat into the leftover.
  /// [credits] are the one-time budget credits: they raise the closed month's
  /// available amount without inflating its recurring ceiling.
  static LeftoverRollover closeCompletedMonths({
    required List<Budget> budgets,
    required List<Expense> expenses,
    List<BudgetCredit> credits = const [],
    required LeftoverPool? pool,
    required int monthStartDay,
    required DateTime now,
  }) {
    final monthlyBudgets = budgets
        .where((budget) => budget.type == BudgetType.monthly)
        .toList(growable: false);
    if (monthlyBudgets.isEmpty) {
      return const LeftoverRollover(available: 0);
    }

    final offBudgetIds = <String>{
      for (final budget in budgets)
        if (budget.type == BudgetType.offBudget) budget.id,
    };
    final monthlyBudgetIds = {
      for (final budget in monthlyBudgets) budget.id,
    };

    var startMonth = MonthBounds.monthStart(
      monthlyBudgets.first.createdAt,
      monthStartDay,
    );
    for (final budget in monthlyBudgets.skip(1)) {
      final month = MonthBounds.monthStart(budget.createdAt, monthStartDay);
      if (month.isBefore(startMonth)) {
        startMonth = month;
      }
    }

    final currentMonth = MonthBounds.monthStart(now, monthStartDay);
    final previousMonth =
        MonthBounds.previousMonthStart(currentMonth, monthStartDay);

    // A rollover starts at the first month the pool has not closed yet: the
    // earliest budget month when nothing was ever closed, otherwise the month
    // after the stored watermark. `leftovers.csv` stores only YYYY-MM, so a
    // persisted month comes back on day 1; snap it back onto the start day.
    var month = pool == null
        ? startMonth
        : MonthBounds.nextMonthStart(
            _snapToStartDay(pool.lastClosedMonth, monthStartDay),
            monthStartDay,
          );
    var available = pool?.available ?? 0.0;
    DateTime? lastClosed;

    while (!month.isAfter(previousMonth)) {
      lastClosed = month;
      final nextMonth = MonthBounds.nextMonthStart(month, monthStartDay);
      final ceiling = _ceilingFor(monthlyBudgets, nextMonth, now);
      var spent = 0.0;
      for (final expense in expenses) {
        if (expense.spentAt.isBefore(month) ||
            !expense.spentAt.isBefore(nextMonth)) {
          continue;
        }
        if (expense.budgetId != null &&
            offBudgetIds.contains(expense.budgetId)) {
          continue;
        }
        spent += expense.amount;
      }
      final credited =
          _creditsFor(credits, month, monthlyBudgetIds, monthStartDay);
      final unspent = ceiling + credited - spent;
      available += unspent < 0 ? 0 : unspent;
      month = nextMonth;
    }

    // Nothing was closed, so the stored pool already holds this result.
    if (lastClosed == null) {
      return LeftoverRollover(available: available);
    }

    return LeftoverRollover(
      available: available,
      pool: LeftoverPool(
        id: pool?.id ?? 'leftover-${now.microsecondsSinceEpoch}',
        lastClosedMonth: lastClosed,
        available: available,
        createdAt: pool?.createdAt ?? now,
        updatedAt: now,
      ),
    );
  }

  /// Ceiling of the budget month ending at [nextMonthStart]: only the monthly
  /// budgets that already applied to that month contribute, so a budget added
  /// later cannot retroactively inflate an earlier closed month.
  static double _ceilingFor(
    List<Budget> monthlyBudgets,
    DateTime nextMonthStart,
    DateTime now,
  ) {
    var ceiling = 0.0;
    for (final budget in monthlyBudgets) {
      if (_appliesTo(budget, nextMonthStart, now)) {
        ceiling += budget.amount;
      }
    }
    return ceiling;
  }

  /// Whether [budget]'s amount covered the budget month ending at
  /// [nextMonthStart].
  static bool _appliesTo(Budget budget, DateTime nextMonthStart, DateTime now) {
    // A budget only counts from the month it was created in onwards.
    if (!budget.createdAt.isBefore(nextMonthStart)) {
      return false;
    }
    // Monthly budgets recur, so a period that already started keeps counting
    // for every later month.
    if (budget.periodStart.isBefore(nextMonthStart)) {
      return true;
    }
    // The period starts after this month ends. A recurring budget that the
    // repository rolled forward into the current month still covers the months
    // it already ran through; a period dated ahead of today (and of its last
    // edit) has not started yet.
    return !budget.periodStart.isAfter(now) &&
        !budget.periodStart.isAfter(budget.updatedAt);
  }

  /// Sum of the credits booked into [month] for the budgets still counted in
  /// the ceiling.
  static double _creditsFor(
    List<BudgetCredit> credits,
    DateTime month,
    Set<String> monthlyBudgetIds,
    int monthStartDay,
  ) {
    var total = 0.0;
    for (final credit in credits) {
      if (!monthlyBudgetIds.contains(credit.budgetId)) {
        continue;
      }
      // `credit.month` is the first of a calendar month (also after a CSV round
      // trip), so shift it onto the budget month that contains it before
      // comparing: with `monthStartDay = 25` a March 1 credit belongs to the
      // period that began on February 25.
      final creditMonth = MonthBounds.monthStart(credit.month, monthStartDay);
      if (!creditMonth.isAtSameMomentAs(month)) {
        continue;
      }
      total += credit.amount;
    }
    return total;
  }

  /// Places [month] on the configured start day without overflowing into the
  /// neighbouring month (`leftovers.csv` only keeps a `YYYY-MM` key).
  static DateTime _snapToStartDay(DateTime month, int startDay) {
    final day = MonthBounds.clampStartDay(startDay);
    return DateTime(
      month.year,
      month.month,
      day.clamp(1, MonthBounds.daysInMonth(month.year, month.month)),
    );
  }
}
