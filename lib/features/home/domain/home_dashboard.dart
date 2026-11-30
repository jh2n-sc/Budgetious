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
  });

  final double budgetLimit;

  /// Cumulative spend per day of the current month (index 0 = day 1).
  final List<double> currentCumulative;

  /// Cumulative spend per day of the previous month (index 0 = day 1).
  final List<double> lastCumulative;

  final int daysInCurrentMonth;
  final int daysInLastMonth;

  bool get isEmpty =>
      budgetLimit <= 0 &&
      currentCumulative.every((value) => value == 0) &&
      lastCumulative.every((value) => value == 0);
}

/// Aggregated view-model for the Home dashboard.
class HomeDashboard {
  HomeDashboard._({
    required this.now,
    required this.budgetLimit,
    required this.currentSpend,
    required this.lastSpend,
    required this.categorySpending,
    required this.budgets,
    required this.expenses,
  });

  factory HomeDashboard.from({
    required DateTime now,
    required List<Budget> budgets,
    required List<Expense> expenses,
  }) {
    final currentStart = DateTime(now.year, now.month);
    final currentEnd = DateTime(now.year, now.month + 1);
    final lastStart = DateTime(now.year, now.month - 1);
    final lastEnd = currentStart;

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

    var currentSpend = 0.0;
    var lastSpend = 0.0;
    final spendingByCategory = <String, double>{};

    for (final expense in expenses) {
      if (_isWithin(expense.spentAt, currentStart, currentEnd)) {
        currentSpend += expense.amount;
        spendingByCategory[expense.categoryId] =
            (spendingByCategory[expense.categoryId] ?? 0) + expense.amount;
      } else if (_isWithin(expense.spentAt, lastStart, lastEnd)) {
        lastSpend += expense.amount;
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
      budgetLimit: budgetLimit,
      currentSpend: currentSpend,
      lastSpend: lastSpend,
      categorySpending: categorySpending,
      budgets: monthBudgets,
      expenses: expenses,
    );
  }

  final DateTime now;

  /// Sum of every budget whose period overlaps the current month.
  final double budgetLimit;

  final double currentSpend;
  final double lastSpend;

  /// Current-month spend per category, highest first.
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

  DateTime get currentMonthStart => DateTime(now.year, now.month);

  DateTime get currentMonthEndExclusive => DateTime(now.year, now.month + 1);

  DateTime get lastMonthStart => DateTime(now.year, now.month - 1);

  int get daysInCurrentMonth => DateTime(now.year, now.month + 1, 0).day;

  int get daysInLastMonth => DateTime(now.year, now.month, 0).day;

  HomeProgressSeries progressFor(String? categoryId) {
    final currentStart = currentMonthStart;
    final currentEnd = currentMonthEndExclusive;
    final lastStart = lastMonthStart;

    final limit = categoryId == null
        ? budgetLimit
        : budgets
            .where((budget) => budget.categoryId == categoryId)
            .fold<double>(0, (total, budget) => total + budget.amount);

    final currentByDay = List<double>.filled(daysInCurrentMonth, 0);
    final lastByDay = List<double>.filled(daysInLastMonth, 0);

    for (final expense in expenses) {
      if (categoryId != null && expense.categoryId != categoryId) {
        continue;
      }
      if (_isWithin(expense.spentAt, currentStart, currentEnd)) {
        final index = expense.spentAt.day - 1;
        if (index >= 0 && index < currentByDay.length) {
          currentByDay[index] += expense.amount;
        }
      } else if (_isWithin(expense.spentAt, lastStart, currentStart)) {
        final index = expense.spentAt.day - 1;
        if (index >= 0 && index < lastByDay.length) {
          lastByDay[index] += expense.amount;
        }
      }
    }

    return HomeProgressSeries(
      budgetLimit: limit,
      currentCumulative: _cumulative(currentByDay),
      lastCumulative: _cumulative(lastByDay),
      daysInCurrentMonth: daysInCurrentMonth,
      daysInLastMonth: daysInLastMonth,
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
