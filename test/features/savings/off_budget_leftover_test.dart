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
    BudgetType type = BudgetType.monthly,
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

  test('off-budget expenses do not reduce a closed month leftover', () async {
    const startDay = 1;
    final currentMonth = MonthBounds.monthStart(DateTime.now(), startDay);
    final previousMonth =
        MonthBounds.previousMonthStart(currentMonth, startDay);
    final seedMonth = MonthBounds.previousMonthStart(previousMonth, startDay);

    when(() => repository.fetch()).thenAnswer(
      (_) async => LeftoverPool(
        id: 'pool',
        lastClosedMonth: seedMonth,
        available: 0,
        createdAt: timestamp,
        updatedAt: timestamp,
      ),
    );

    final container = createContainer(
      monthStartDay: startDay,
      budgets: [
        budget(id: 'food', amount: 1000, createdAt: DateTime(2025, 1, 5)),
        budget(
          id: 'set-aside',
          amount: 500,
          createdAt: DateTime(2025, 1, 5),
          type: BudgetType.offBudget,
        ),
      ],
      expenses: [
        expense(
          'inside',
          300,
          DateTime(seedMonth.year, seedMonth.month, seedMonth.day + 6),
        ),
        // Booked against the off-budget budget: outside this month's ceiling.
        expense(
          'off-budget',
          200,
          DateTime(seedMonth.year, seedMonth.month, seedMonth.day + 7),
          budgetId: 'set-aside',
        ),
      ],
    );

    final available = await container.read(availableLeftoverProvider.future);

    // Only the on-budget 300 eats into the 1000 ceiling.
    expect(available, 700);
    final saved = verify(() => repository.save(captureAny())).captured.single
        as LeftoverPool;
    expect(saved.available, 700);
  });
}
