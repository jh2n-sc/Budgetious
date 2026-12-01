import 'package:budgetious/core/domain/month_bounds.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('MonthBounds.monthStart', () {
    test('start day 1 matches the calendar month', () {
      expect(
        MonthBounds.monthStart(DateTime(2026, 3, 15), 1),
        DateTime(2026, 3, 1),
      );
      expect(
        MonthBounds.monthStart(DateTime(2026, 3, 1), 1),
        DateTime(2026, 3, 1),
      );
      expect(
        MonthBounds.monthStart(DateTime(2026, 3, 31), 1),
        DateTime(2026, 3, 1),
      );
    });

    test('a date on the start day belongs to that month', () {
      expect(
        MonthBounds.monthStart(DateTime(2026, 3, 25), 25),
        DateTime(2026, 3, 25),
      );
    });

    test('a date before the start day belongs to the previous month', () {
      expect(
        MonthBounds.monthStart(DateTime(2026, 3, 24), 25),
        DateTime(2026, 2, 25),
      );
    });

    test('start day 31 in February does not overflow into March', () {
      // February 2026 has 28 days, so the budget month holding Feb 15 began on
      // Jan 31 and ends on Feb 28. Before the clamp fix this returned Feb 28
      // (a date after Feb 15).
      final start = MonthBounds.monthStart(DateTime(2026, 2, 15), 31);

      expect(start, DateTime(2026, 1, 31));
      expect(start.isAfter(DateTime(2026, 2, 15)), isFalse);
    });

    test('start day 31 in a leap February does not overflow into March', () {
      final start = MonthBounds.monthStart(DateTime(2024, 2, 15), 31);

      expect(start, DateTime(2024, 1, 31));
    });

    test('start day 31 clamps to the last day of a short month', () {
      // Feb 28 2026 is where the Feb budget month starts when start day is 31.
      expect(
        MonthBounds.monthStart(DateTime(2026, 2, 28), 31),
        DateTime(2026, 2, 28),
      );
      expect(
        MonthBounds.monthStart(DateTime(2024, 2, 29), 31),
        DateTime(2024, 2, 29),
      );
      // A 30-day month starts on its 30th when 31 is configured.
      expect(
        MonthBounds.monthStart(DateTime(2026, 4, 30), 31),
        DateTime(2026, 4, 30),
      );
      expect(
        MonthBounds.monthStart(DateTime(2026, 4, 29), 31),
        DateTime(2026, 3, 31),
      );
    });

    test('start day 29 and 30 in February fall back to the 28th', () {
      expect(
        MonthBounds.monthStart(DateTime(2026, 3, 10), 29),
        DateTime(2026, 2, 28),
      );
      expect(
        MonthBounds.monthStart(DateTime(2026, 3, 10), 30),
        DateTime(2026, 2, 28),
      );
      expect(
        MonthBounds.monthStart(DateTime(2026, 2, 28), 29),
        DateTime(2026, 2, 28),
      );
      expect(
        MonthBounds.monthStart(DateTime(2026, 2, 27), 30),
        DateTime(2026, 1, 30),
      );
      // Outside February the configured day is kept as-is.
      expect(
        MonthBounds.monthStart(DateTime(2026, 1, 10), 29),
        DateTime(2025, 12, 29),
      );
      expect(
        MonthBounds.monthStart(DateTime(2026, 1, 10), 30),
        DateTime(2025, 12, 30),
      );
    });

    test('start day 29 in a leap February uses the 29th', () {
      expect(
        MonthBounds.monthStart(DateTime(2024, 3, 10), 29),
        DateTime(2024, 2, 29),
      );
    });

    test('start day 25 crossing the year boundary', () {
      expect(
        MonthBounds.monthStart(DateTime(2026, 1, 10), 25),
        DateTime(2025, 12, 25),
      );
      expect(
        MonthBounds.monthStart(DateTime(2026, 1, 25), 25),
        DateTime(2026, 1, 25),
      );
      expect(
        MonthBounds.monthStart(DateTime(2025, 12, 31), 25),
        DateTime(2025, 12, 25),
      );
    });

    test('start day is clamped into the supported range', () {
      expect(
        MonthBounds.monthStart(DateTime(2026, 3, 5), 0),
        DateTime(2026, 3, 1),
      );
      expect(
        MonthBounds.monthStart(DateTime(2026, 3, 5), 99),
        DateTime(2026, 2, 28),
      );
    });

    test('time of day is ignored', () {
      expect(
        MonthBounds.monthStart(DateTime(2026, 3, 25, 23, 59), 25),
        DateTime(2026, 3, 25),
      );
      expect(
        MonthBounds.monthStart(DateTime(2026, 3, 24, 23, 59), 25),
        DateTime(2026, 2, 25),
      );
    });
  });

  group('MonthBounds.nextMonthStart / previousMonthStart', () {
    test('a 31-clamped February start returns to the 31st in March', () {
      // Feb 15 belongs to the budget month that starts on Jan 31.
      final start = MonthBounds.monthStart(DateTime(2026, 2, 15), 31);

      expect(start, DateTime(2026, 1, 31));
      expect(MonthBounds.nextMonthStart(start, 31), DateTime(2026, 2, 28));
      expect(
        MonthBounds.nextMonthStart(DateTime(2026, 2, 28), 31),
        DateTime(2026, 3, 31),
      );
      expect(MonthBounds.previousMonthStart(start, 31), DateTime(2025, 12, 31));
    });

    test('advancing repeatedly stays inside the configured month length', () {
      var month = DateTime(2026, 1, 31);
      final expected = [
        DateTime(2026, 2, 28),
        DateTime(2026, 3, 31),
        DateTime(2026, 4, 30),
        DateTime(2026, 5, 31),
      ];
      for (final next in expected) {
        month = MonthBounds.nextMonthStart(month, 31);
        expect(month, next);
      }
    });

    test('crossing December forward and January backward', () {
      expect(
        MonthBounds.nextMonthStart(DateTime(2025, 12, 25), 25),
        DateTime(2026, 1, 25),
      );
      expect(
        MonthBounds.previousMonthStart(DateTime(2026, 1, 25), 25),
        DateTime(2025, 12, 25),
      );
    });

    test('previousMonthStart is the inverse of nextMonthStart', () {
      for (final startDay in [1, 15, 25, 29, 30, 31]) {
        final start = MonthBounds.monthStart(DateTime(2026, 2, 15), startDay);
        final next = MonthBounds.nextMonthStart(start, startDay);

        expect(MonthBounds.previousMonthStart(next, startDay), start);
      }
    });

    test('monthEnd is the exclusive end of the budget month', () {
      final start = MonthBounds.monthStart(DateTime(2026, 2, 15), 31);

      expect(MonthBounds.monthEnd(start, 31), DateTime(2026, 2, 28));
    });
  });

  group('MonthBounds.daysInMonth', () {
    test('is leap-year aware', () {
      expect(MonthBounds.daysInMonth(2026, 2), 28);
      expect(MonthBounds.daysInMonth(2024, 2), 29);
      expect(MonthBounds.daysInMonth(2100, 2), 28);
      expect(MonthBounds.daysInMonth(2000, 2), 29);
    });

    test('handles 30- and 31-day months including December', () {
      expect(MonthBounds.daysInMonth(2026, 4), 30);
      expect(MonthBounds.daysInMonth(2026, 1), 31);
      expect(MonthBounds.daysInMonth(2026, 12), 31);
    });
  });

  group('MonthBounds.clampStartDay', () {
    test('clamps to 1-31', () {
      expect(MonthBounds.clampStartDay(0), 1);
      expect(MonthBounds.clampStartDay(-5), 1);
      expect(MonthBounds.clampStartDay(15), 15);
      expect(MonthBounds.clampStartDay(31), 31);
      expect(MonthBounds.clampStartDay(32), 31);
    });
  });
}
