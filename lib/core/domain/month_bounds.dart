/// Month-boundary helpers for the configurable "starting day of the month"
/// setting (1–31).
///
/// All functions clamp the configured start day to the last real day of the
/// month, which uniformly handles the edge cases:
/// - months with 30 days (start day 31 → day 30),
/// - February (start day 29–31 → day 28),
/// - leap years (start day 29–31 → day 29 in leap Februaries).
abstract final class MonthBounds {
  /// The effective start [DateTime] of the budget month containing [date].
  ///
  /// Example: with `startDay = 25`, March 1 belongs to the month that began
  /// on February 25.
  static DateTime monthStart(DateTime date, int startDay) {
    final day = clampStartDay(startDay);
    // The anchor must not overflow into the next month: `DateTime(2026, 2, 31)`
    // is 2026-03-03, which would make the previous-month shift skip a month.
    final anchor = DateTime(
      date.year,
      date.month,
      day.clamp(1, daysInMonth(date.year, date.month)),
    );
    if (date.isBefore(anchor)) {
      return _shift(anchor, -1, day);
    }
    return anchor;
  }

  /// The effective start of the budget month following the one starting at
  /// [monthStart].
  static DateTime nextMonthStart(DateTime monthStart, int startDay) {
    return _shift(monthStart, 1, clampStartDay(startDay));
  }

  /// The effective start of the budget month preceding the one starting at
  /// [monthStart].
  static DateTime previousMonthStart(DateTime monthStart, int startDay) {
    return _shift(monthStart, -1, clampStartDay(startDay));
  }

  /// Exclusive end of the budget month starting at [monthStart].
  static DateTime monthEnd(DateTime monthStart, int startDay) {
    return nextMonthStart(monthStart, startDay);
  }

  /// Clamps a configured start day into the supported 1–31 range.
  static int clampStartDay(int startDay) {
    if (startDay < 1) {
      return 1;
    }
    if (startDay > 31) {
      return 31;
    }
    return startDay;
  }

  /// Number of days in [month] (1–12) of [year], leap-year aware.
  static int daysInMonth(int year, int month) {
    if (month == 12) {
      return 31;
    }
    return DateTime(year, month + 1, 0).day;
  }

  /// Adds [offset] calendar months to [anchor] and clamps the start day to
  /// the resulting month's length.
  static DateTime _shift(DateTime anchor, int offset, int day) {
    var year = anchor.year;
    var month = anchor.month + offset;
    while (month < 1) {
      month += 12;
      year -= 1;
    }
    while (month > 12) {
      month -= 12;
      year += 1;
    }
    return DateTime(year, month, day.clamp(1, daysInMonth(year, month)));
  }
}
