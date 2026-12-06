import 'package:budgetious/core/domain/month_bounds.dart';
import 'package:budgetious/features/budgets/domain/budget.dart';
import 'package:budgetious/features/budgets/domain/budget_credit.dart';
import 'package:budgetious/features/budgets/presentation/providers.dart';
import 'package:budgetious/features/expenses/domain/expense.dart';
import 'package:budgetious/features/expenses/presentation/providers.dart';
import 'package:budgetious/features/savings/data/leftover_repository.dart';
import 'package:budgetious/features/savings/domain/leftover_pool.dart';
import 'package:budgetious/features/savings/presentation/providers.dart';
import 'package:budgetious/features/settings/domain/app_settings.dart';
import 'package:budgetious/features/settings/presentation/providers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mocktail/mocktail.dart';

class MockLeftoverRepository extends Mock implements LeftoverRepository {}

class _FixedSettingsController extends SettingsController {
  _FixedSettingsController(this.settings);

  final AppSettings settings;

  @override
  AppSettings build() => settings;
}

void main() {
  final timestamp = DateTime.utc(2025, 1, 1);

  late MockLeftoverRepository repository;

  setUpAll(() {
    registerFallbackValue(
      LeftoverPool(
        id: 'fallback',
        lastClosedMonth: DateTime(2025),
        available: 0,
        createdAt: timestamp,
        updatedAt: timestamp,
      ),
    );
  });

  setUp(() {
    repository = MockLeftoverRepository();
    when(() => repository.save(any())).thenAnswer((_) async {});
  });

  Budget budget({
    required String id,
    required double amount,
    required DateTime createdAt,
  }) {
    return Budget(
      id: id,
      name: id,
      categoryId: 'cat-food',
      amount: amount,
      periodStart: DateTime(2025, 1, 1),
      periodEnd: DateTime(2025, 12, 31),
      createdAt: createdAt,
      updatedAt: createdAt,
    );
  }

  Expense expense(String id, double amount, DateTime spentAt) {
    return Expense(
      id: id,
      categoryId: 'cat-food',
      amount: amount,
      spentAt: spentAt,
      createdAt: spentAt,
      updatedAt: spentAt,
    );
  }

  ProviderContainer createContainer({
    required int monthStartDay,
    required List<Budget> budgets,
    required List<Expense> expenses,
  }) {
    final container = ProviderContainer(
      overrides: [
        budgetListProvider.overrideWith((ref) async => budgets),
        expenseListProvider.overrideWith((ref) async => expenses),
        leftoverRepositoryProvider.overrideWithValue(repository),
        budgetCreditsProvider
            .overrideWith((ref) async => const <BudgetCredit>[]),
        settingsControllerProvider.overrideWith(
          () => _FixedSettingsController(
            AppSettings(monthStartDay: monthStartDay),
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  test('closes budget months that start on the configured day', () async {
    const startDay = 25;
    final currentMonth = MonthBounds.monthStart(DateTime.now(), startDay);
    final previousMonth =
        MonthBounds.previousMonthStart(currentMonth, startDay);

    final inside = DateTime(
      previousMonth.year,
      previousMonth.month,
      previousMonth.day + 5,
    );

    when(() => repository.fetch()).thenAnswer(
      (_) async => LeftoverPool(
        id: 'pool',
        lastClosedMonth: MonthBounds.previousMonthStart(
          previousMonth,
          startDay,
        ),
        available: 0,
        createdAt: timestamp,
        updatedAt: timestamp,
      ),
    );

    final container = createContainer(
      monthStartDay: startDay,
      budgets: [
        budget(id: 'food', amount: 1000, createdAt: DateTime(2025, 1, 5)),
      ],
      expenses: [
        expense('inside', 200, inside),
        // Same instant as the exclusive end of the closed month: excluded.
        expense(
          'edge',
          999,
          MonthBounds.nextMonthStart(previousMonth, startDay),
        ),
      ],
    );

    final available = await container.read(availableLeftoverProvider.future);

    expect(available, 800);
    final saved = verify(() => repository.save(captureAny())).captured.single
        as LeftoverPool;
    expect(saved.lastClosedMonth, previousMonth);
    expect(saved.available, 800);
  });

  test('a day-1 persisted pool is snapped onto the start day', () async {
    const startDay = 25;
    final currentMonth = MonthBounds.monthStart(DateTime.now(), startDay);
    final previousMonth =
        MonthBounds.previousMonthStart(currentMonth, startDay);

    // `leftovers.csv` only keeps YYYY-MM, so the stored month reads back as
    // day 1 even though the closed month began on day 25.
    when(() => repository.fetch()).thenAnswer(
      (_) async => LeftoverPool(
        id: 'pool',
        lastClosedMonth: DateTime(previousMonth.year, previousMonth.month),
        available: 250,
        createdAt: timestamp,
        updatedAt: timestamp,
      ),
    );

    final container = createContainer(
      monthStartDay: startDay,
      budgets: [
        budget(id: 'food', amount: 1000, createdAt: DateTime(2025, 1, 5)),
      ],
      expenses: const [],
    );

    final available = await container.read(availableLeftoverProvider.future);

    // Already closed through the previous budget month: nothing to recompute
    // and no rewrite needed.
    expect(available, 250);
    verifyNever(() => repository.save(any()));
  });

  test('start day 1 closes calendar months', () async {
    final now = DateTime.now();
    final currentMonth = MonthBounds.monthStart(now, 1);
    final previousMonth = MonthBounds.previousMonthStart(currentMonth, 1);

    when(() => repository.fetch()).thenAnswer(
      (_) async => LeftoverPool(
        id: 'pool',
        lastClosedMonth: MonthBounds.previousMonthStart(previousMonth, 1),
        available: 0,
        createdAt: timestamp,
        updatedAt: timestamp,
      ),
    );

    final container = createContainer(
      monthStartDay: 1,
      budgets: [
        budget(id: 'food', amount: 1000, createdAt: DateTime(2025, 1, 5)),
      ],
      expenses: [
        expense(
          'inside',
          300,
          DateTime(previousMonth.year, previousMonth.month, 7),
        ),
        expense('outside', 900, MonthBounds.nextMonthStart(previousMonth, 1)),
      ],
    );

    expect(await container.read(availableLeftoverProvider.future), 700);
  });

  test('no monthly budgets yields no leftover', () async {
    when(() => repository.fetch()).thenAnswer((_) async => null);

    final container = createContainer(
      monthStartDay: 25,
      budgets: const [],
      expenses: const [],
    );

    expect(await container.read(availableLeftoverProvider.future), 0);
    verifyNever(() => repository.save(any()));
  });
}
