import 'package:budgetious/features/home/presentation/providers.dart';
import 'package:budgetious/features/settings/domain/app_settings.dart';
import 'package:budgetious/features/settings/presentation/providers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Settings controller with in-memory state so tests never touch
/// SharedPreferences.
class _MutableSettingsController extends SettingsController {
  _MutableSettingsController(this.initial);

  final AppSettings initial;

  @override
  AppSettings build() => initial;

  void setStartDay(int day) => state = state.copyWith(monthStartDay: day);
}

void main() {
  final now = DateTime(2026, 3, 15);

  ProviderContainer containerWith(int monthStartDay) {
    final container = ProviderContainer(
      overrides: [
        homeNowProvider.overrideWithValue(now),
        settingsControllerProvider.overrideWith(
          () => _MutableSettingsController(
            AppSettings(monthStartDay: monthStartDay),
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  test('starts at the budget month of now', () {
    final container = containerWith(25);

    expect(container.read(homeSelectedMonthProvider), DateTime(2026, 2, 25));
  });

  test('start day 1 starts at the calendar month', () {
    final container = containerWith(1);

    expect(container.read(homeSelectedMonthProvider), DateTime(2026, 3, 1));
  });

  test('previous and next move by budget months, not calendar months', () {
    final container = containerWith(25);
    final controller = container.read(homeSelectedMonthProvider.notifier);

    controller.next();
    expect(container.read(homeSelectedMonthProvider), DateTime(2026, 3, 25));

    controller.previous();
    expect(container.read(homeSelectedMonthProvider), DateTime(2026, 2, 25));

    controller.previous();
    expect(container.read(homeSelectedMonthProvider), DateTime(2026, 1, 25));
  });

  test('previous and next stay on the configured day across short months', () {
    final container = containerWith(31);
    final controller = container.read(homeSelectedMonthProvider.notifier);

    // Mar 15 falls after the clamped Feb start, so it sits in the month that
    // began on Feb 28.
    expect(container.read(homeSelectedMonthProvider), DateTime(2026, 2, 28));

    controller.next();
    expect(container.read(homeSelectedMonthProvider), DateTime(2026, 3, 31));

    controller.next();
    expect(container.read(homeSelectedMonthProvider), DateTime(2026, 4, 30));

    controller.previous();
    expect(container.read(homeSelectedMonthProvider), DateTime(2026, 3, 31));

    controller.previous();
    expect(container.read(homeSelectedMonthProvider), DateTime(2026, 2, 28));

    controller.previous();
    expect(container.read(homeSelectedMonthProvider), DateTime(2026, 1, 31));
  });

  test('changing the setting re-derives the month from now', () {
    final container = containerWith(25);
    final settings = container.read(settingsControllerProvider.notifier)
        as _MutableSettingsController;

    expect(container.read(homeSelectedMonthProvider), DateTime(2026, 2, 25));

    settings.setStartDay(1);

    expect(container.read(homeSelectedMonthProvider), DateTime(2026, 3, 1));
  });
}
