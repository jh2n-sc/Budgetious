import 'package:budgetious/core/domain/month_bounds.dart';

import '../../budgets/domain/budget.dart';
import '../../expenses/domain/expense.dart';

/// Total spending for a single category within the current month.
class HomeCategorySpend {
  const HomeCategorySpend({required this.categoryId, required this.amount});

  final String categoryId;
  final double amount;
}

/// A pair of cumulative-spend lines used by the progress graph.
class HomeProgressSeries {
  const HomeProgressSeries({
    required this.budgetLimit,
    required this.currentCumulative,
    required this.lastCumulative,
    required this.daysInCurrentMonth,
    required this.daysInLastMonth,
    this.elapsedDays = 0,
    this.projectedCumulative = const <double>[],
    this.dailyPace = 0,
    this.projectedTotal,
  });

  /// The earliest elapsed day count that yields a meaningful daily pace.
  ///
  /// Projecting from day 1 would extrapolate a single day's spend across the
  /// whole month, which reads as noise rather than a trend.
  static const int minProjectionDays = 2;

  final double budgetLimit;

  /// Cumulative spend per day of the current month (index 0 = day 1).
  final List<double> currentCumulative;

  /// Cumulative spend per day of the previous month (index 0 = day 1).
  final List<double> lastCumulative;

  final int daysInCurrentMonth;
  final int daysInLastMonth;

  /// Elapsed days of the displayed budget month, 1-indexed.
  ///
  /// Equals [daysInCurrentMonth] for a past, completed month and `0` for a
  /// month that has not started yet.
  final int elapsedDays;

  /// Straight-line projection of cumulative spend for the remaining days.
  ///
  /// Index `0` is anchored at today's cumulative spend and every following
  /// entry steps by [dailyPace] through month-end. Empty when not projecting.
  final List<double> projectedCumulative;

  /// Average spend per elapsed day (`spentToDate / elapsedDays`), else `0`.
  final double dailyPace;

  /// Month-end total of [projectedCumulative], or `null` when not projecting.
  final double? projectedTotal;

  bool get isEmpty =>
      budgetLimit <= 0 && currentCumulative.every((value) => value == 0);

  bool get hasProjection => projectedCumulative.isNotEmpty;

  /// `true` only for the month in progress, not for past or future months.
  bool get isCurrentMonth =>
      elapsedDays > 0 && elapsedDays < daysInCurrentMonth;
}

/// Aggregated view-model for the Home dashboard.
class HomeDashboard {
  HomeDashboard._({
    required this.now,
    required this.monthStartDay,
    required this.currentMonthStart,
    required this.currentMonthEndExclusive,
    required this.lastMonthStart,
    required this.daysInCurrentMonth,
    required this.daysInLastMonth,
    required this.elapsedDays,
    required this.budgetLimit,
    required this.currentSpend,
    required this.lastSpend,
    required this.offBudgetSpend,
    required this.categorySpending,
    required this.budgets,
    required this.expenses,
    required Set<String> offBudgetIds,
  }) : _offBudgetIds = offBudgetIds;

  /// Synthetic category id that buckets spending on off-budget budgets.
  ///
  /// Off-budget budgets are outside the monthly ceiling, so their expenses are
  /// excluded from [currentSpend], [lastSpend], [leftover] and every progress
  /// series, yet they still deserve a row in the category breakdown.
  static const String offBudgetCategoryId = '__off_budget__';

  factory HomeDashboard.from({
    required DateTime now,
    required List<Budget> budgets,
    required List<Expense> expenses,
    int monthStartDay = 1,
    DateTime? today,
  }) {
    // [now] may be any date inside the displayed budget month; the effective
    // start is derived from the configured starting day of the month (1-31,
    // clamped to the month's length, which handles February and leap years).
    final startDay = MonthBounds.clampStartDay(monthStartDay);
    final currentStart = MonthBounds.monthStart(now, startDay);
    final currentEnd = MonthBounds.nextMonthStart(currentStart, startDay);
    final lastStart = MonthBounds.previousMonthStart(currentStart, startDay);
    final lastEnd = currentStart;
    final daysInCurrentMonth = _daysBetween(currentStart, currentEnd);

    // [today] defaults to [now] so callers and unit tests that only pass the
    // displayed month keep working; the extra parameter lets the UI express
    // "the month shown is not the month we live in".
    final effectiveToday = today ?? now;
    final elapsedOffset = _dayIndex(effectiveToday, currentStart);
    final int elapsedDays;
    if (elapsedOffset < 0) {
      // The displayed month has not started yet.
      elapsedDays = 0;
    } else if (elapsedOffset >= daysInCurrentMonth) {
      // The displayed month is over.
      elapsedDays = daysInCurrentMonth;
    } else {
      elapsedDays = elapsedOffset + 1;
    }

    final monthBudgets = budgets
        .where(
          (budget) =>
              budget.type == BudgetType.monthly &&
              _overlapsMonth(budget, currentStart, currentEnd),
        )
        .toList(growable: false);

    final budgetLimit = monthBudgets.fold<double>(
      0,
      (total, budget) => total + budget.amount,
    );

    final offBudgetIds = <String>{
      for (final budget in budgets)
        if (budget.type == BudgetType.offBudget) budget.id,
    };

    var currentSpend = 0.0;
    var lastSpend = 0.0;
    var offBudgetSpend = 0.0;
    final spendingByCategory = <String, double>{};

    for (final expense in expenses) {
      final offBudget =
          expense.budgetId != null && offBudgetIds.contains(expense.budgetId);
      if (_isWithin(expense.spentAt, currentStart, currentEnd)) {
        if (offBudget) {
          offBudgetSpend += expense.amount;
          spendingByCategory[offBudgetCategoryId] =
              (spendingByCategory[offBudgetCategoryId] ?? 0) + expense.amount;
        } else {
          currentSpend += expense.amount;
          spendingByCategory[expense.categoryId] =
              (spendingByCategory[expense.categoryId] ?? 0) + expense.amount;
        }
      } else if (_isWithin(expense.spentAt, lastStart, lastEnd)) {
        if (!offBudget) {
          lastSpend += expense.amount;
        }
      }
    }

    final categorySpending = spendingByCategory.entries
        .map(
          (entry) => HomeCategorySpend(
            categoryId: entry.key,
            amount: entry.value,
          ),
        )
        .toList(growable: false)
      ..sort((a, b) => b.amount.compareTo(a.amount));

    return HomeDashboard._(
      now: now,
      monthStartDay: startDay,
      currentMonthStart: currentStart,
      currentMonthEndExclusive: currentEnd,
      lastMonthStart: lastStart,
      daysInCurrentMonth: daysInCurrentMonth,
      daysInLastMonth: _daysBetween(lastStart, lastEnd),
      elapsedDays: elapsedDays,
      budgetLimit: budgetLimit,
      currentSpend: currentSpend,
      lastSpend: lastSpend,
      offBudgetSpend: offBudgetSpend,
      categorySpending: categorySpending,
      budgets: monthBudgets,
      expenses: expenses,
      offBudgetIds: offBudgetIds,
    );
  }

  final DateTime now;

  /// The configured starting day of the budget month (clamped to 1–31).
  ///
  /// Budget periods run from [currentMonthStart] to
  /// [currentMonthEndExclusive], which only matches calendar months when this
  /// is 1.
  final int monthStartDay;

  /// First day of the displayed budget month.
  final DateTime currentMonthStart;

  /// Exclusive end of the displayed budget month.
  final DateTime currentMonthEndExclusive;

  /// First day of the budget month before the displayed one.
  final DateTime lastMonthStart;

  /// Number of days in the displayed budget month.
  final int daysInCurrentMonth;

  /// Number of days in the previous budget month.
  final int daysInLastMonth;

  /// Elapsed days of the displayed budget month, 1-indexed.
  ///
  /// `daysInCurrentMonth` for a past month, `0` for a future one, and the
  /// day-of-month count so far for the month in progress.
  final int elapsedDays;

  /// Sum of every budget whose period overlaps the current month.
  final double budgetLimit;

  final double currentSpend;
  final double lastSpend;

  /// Current-month spend booked against off-budget budgets.
  ///
  /// Tracked separately because it never counts toward [budgetLimit],
  /// [leftover] or the progress series.
  final double offBudgetSpend;

  /// Ids of every off-budget budget, used to classify expenses.
  final Set<String> _offBudgetIds;

  /// Current-month spend per category, highest first.
  ///
  /// Spend on off-budget budgets is grouped under [offBudgetCategoryId].
  final List<HomeCategorySpend> categorySpending;

  final List<Budget> budgets;
  final List<Expense> expenses;

  /// Positive means this month's spending is higher than last month's.
  double get trendRatio {
    if (lastSpend <= 0) {
      return currentSpend > 0 ? 1 : 0;
    }
    return (currentSpend - lastSpend) / lastSpend;
  }

  bool get spendingIncreased => currentSpend > lastSpend;

  bool get spendingDecreased => currentSpend < lastSpend;

  /// Unspent budget this month (ceiling minus spend), never below zero.
  double get leftover {
    final value = budgetLimit - currentSpend;
    return value < 0 ? 0 : value;
  }

  HomeProgressSeries progressFor(String? categoryId) {
    final limit = categoryId == null
        ? budgetLimit
        : budgets
            .where((budget) => budget.categoryId == categoryId)
            .fold<double>(0, (total, budget) => total + budget.amount);

    final currentByDay = List<double>.filled(daysInCurrentMonth, 0);
    final lastByDay = List<double>.filled(daysInLastMonth, 0);

    for (final expense in expenses) {
      // Off-budget spending is outside the monthly ceiling, so it never feeds
      // the cumulative lines, the pace or the projection.
      if (expense.budgetId != null &&
          _offBudgetIds.contains(expense.budgetId)) {
        continue;
      }
      if (categoryId != null && expense.categoryId != categoryId) {
        continue;
      }
      if (_isWithin(
          expense.spentAt, currentMonthStart, currentMonthEndExclusive)) {
        final index = _dayIndex(expense.spentAt, currentMonthStart);
        if (index >= 0 && index < currentByDay.length) {
          currentByDay[index] += expense.amount;
        }
      } else if (_isWithin(
          expense.spentAt, lastMonthStart, currentMonthStart)) {
        final index = _dayIndex(expense.spentAt, lastMonthStart);
        if (index >= 0 && index < lastByDay.length) {
          lastByDay[index] += expense.amount;
        }
      }
    }

    final currentCumulative = _cumulative(currentByDay);

    // Only days 0..elapsedDays-1 feed the pace, so expenses dated after today
    // can never distort the projection.
    final spentToDate =
        elapsedDays > 0 ? currentCumulative[elapsedDays - 1] : 0.0;
    final dailyPace = elapsedDays > 0 ? spentToDate / elapsedDays : 0.0;

    var projectedCumulative = const <double>[];
    double? projectedTotal;
    if (elapsedDays >= HomeProgressSeries.minProjectionDays &&
        elapsedDays < daysInCurrentMonth &&
        spentToDate > 0) {
      final remainingDays = daysInCurrentMonth - elapsedDays;
      final projected = List<double>.generate(
        remainingDays + 1,
        (step) => spentToDate + dailyPace * step,
        growable: false,
      );
      projectedCumulative = projected;
      projectedTotal = projected.last;
    }

    return HomeProgressSeries(
      budgetLimit: limit,
      currentCumulative: currentCumulative,
      lastCumulative: _cumulative(lastByDay),
      daysInCurrentMonth: daysInCurrentMonth,
      daysInLastMonth: daysInLastMonth,
      elapsedDays: elapsedDays,
      projectedCumulative: projectedCumulative,
      dailyPace: dailyPace,
      projectedTotal: projectedTotal,
    );
  }

  static List<double> _cumulative(List<double> daily) {
    final result = List<double>.filled(daily.length, 0);
    var running = 0.0;
    for (var i = 0; i < daily.length; i++) {
      running += daily[i];
      result[i] = running;
    }
    return result;
  }

  /// Calendar-day offset of [value] from [start], independent of time of day
  /// and of DST transitions because both sides are compared in UTC.
  static int _dayIndex(DateTime value, DateTime start) {
    return DateTime.utc(value.year, value.month, value.day)
        .difference(DateTime.utc(start.year, start.month, start.day))
        .inDays;
  }

  static int _daysBetween(DateTime start, DateTime endExclusive) {
    return _dayIndex(endExclusive, start);
  }

  static bool _isWithin(DateTime value, DateTime start, DateTime endExclusive) {
    return !value.isBefore(start) && value.isBefore(endExclusive);
  }

  static bool _overlapsMonth(
    Budget budget,
    DateTime start,
    DateTime endExclusive,
  ) {
    return budget.periodStart.isBefore(endExclusive) &&
        !budget.periodEnd.isBefore(start);
  }
}
