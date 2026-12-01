import 'package:budgetious/features/goals/data/goal_repository.dart';
import 'package:budgetious/features/goals/domain/monthly_goal.dart';
import 'package:budgetious/features/goals/presentation/providers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mocktail/mocktail.dart';

class MockGoalRepository extends Mock implements GoalRepository {}

void main() {
  setUpAll(() {
    registerFallbackValue(DateTime(2026));
    registerFallbackValue(
      MonthlyGoal(
        id: 'fallback',
        month: DateTime(2026),
        amount: 0,
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
      ),
    );
  });

  late MockGoalRepository repository;

  setUp(() {
    repository = MockGoalRepository();
    when(() => repository.fetchForMonth(any())).thenAnswer((_) async => null);
    when(() => repository.save(any())).thenAnswer((_) async {});
    when(() => repository.delete(any())).thenAnswer((_) async {});
  });

  ProviderContainer createContainer() {
    final container = ProviderContainer(
      overrides: [goalRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);
    return container;
  }

  test('setGoal refreshes a watcher keyed on the budget month start day',
      () async {
    final container = createContainer();
    // The dashboard watches the goal with the selected budget month, whose day
    // is the configured start day (25 here), while the stored goal normalizes
    // to day 1.
    final budgetMonth = DateTime(2026, 3, 25);

    await container.read(goalForMonthProvider(budgetMonth).future);

    await container.read(goalControllerProvider).setGoal(
          DateTime(2026, 3, 25),
          500,
        );

    await container.read(goalForMonthProvider(budgetMonth).future);
    // One read for the initial load, one inside setGoal, one after the
    // invalidation. Without invalidating the whole family the last read would
    // be served from cache and this would stay at 2.
    verify(() => repository.fetchForMonth(any())).called(3);
  });

  test('setGoal refreshes a watcher keyed on day 1', () async {
    final container = createContainer();
    final calendarMonth = DateTime(2026, 3);

    await container.read(goalForMonthProvider(calendarMonth).future);
    await container.read(goalControllerProvider).setGoal(
          DateTime(2026, 3, 25),
          500,
        );
    await container.read(goalForMonthProvider(calendarMonth).future);

    verify(() => repository.fetchForMonth(any())).called(3);
  });

  test('clear refreshes watchers regardless of the month day', () async {
    final container = createContainer();
    final budgetMonth = DateTime(2026, 3, 25);

    await container.read(goalForMonthProvider(budgetMonth).future);
    await container.read(goalControllerProvider).clear(budgetMonth);
    await container.read(goalForMonthProvider(budgetMonth).future);

    verify(() => repository.delete(any())).called(1);
    verify(() => repository.fetchForMonth(any())).called(2);
  });
}
