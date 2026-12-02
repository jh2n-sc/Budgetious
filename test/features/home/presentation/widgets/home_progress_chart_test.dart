import 'package:budgetious/app/theme.dart';
import 'package:budgetious/core/domain/category.dart';
import 'package:budgetious/features/budgets/domain/budget.dart';
import 'package:budgetious/features/budgets/presentation/providers.dart';
import 'package:budgetious/features/expenses/domain/expense.dart';
import 'package:budgetious/features/expenses/presentation/providers.dart';
import 'package:budgetious/features/goals/domain/monthly_goal.dart';
import 'package:budgetious/features/goals/presentation/providers.dart';
import 'package:budgetious/features/home/presentation/providers.dart';
import 'package:budgetious/features/home/presentation/widgets/home_progress_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 3, 15);
  final timestamp = DateTime.utc(2026, 1, 1);

  final categories = [
    Category(
      id: 'cat-food',
      name: 'Food',
      colorValue: 0xFF2A6E47,
      createdAt: timestamp,
      updatedAt: timestamp,
      icon: 'groceries',
    ),
    Category(
      id: 'cat-transport',
      name: 'Transport',
      colorValue: 0xFF3B6FA8,
      createdAt: timestamp,
      updatedAt: timestamp,
      icon: 'transport',
    ),
  ];

  Budget budget({
    required String id,
    required String categoryId,
    required double amount,
  }) {
    return Budget(
      id: id,
      name: id,
      categoryId: categoryId,
      amount: amount,
      periodStart: DateTime(2026, 3, 1),
      periodEnd: DateTime(2026, 3, 31),
      createdAt: timestamp,
      updatedAt: timestamp,
    );
  }

  Budget februaryBudget({
    required String id,
    required String categoryId,
    required double amount,
  }) {
    return Budget(
      id: id,
      name: id,
      categoryId: categoryId,
      amount: amount,
      periodStart: DateTime(2026, 2, 1),
      periodEnd: DateTime(2026, 2, 28),
      createdAt: timestamp,
      updatedAt: timestamp,
    );
  }

  Expense expense(String categoryId, double amount, DateTime spentAt) {
    return Expense(
      id: '${categoryId}_${spentAt.day}_$amount',
      categoryId: categoryId,
      amount: amount,
      spentAt: spentAt,
      createdAt: spentAt,
      updatedAt: spentAt,
    );
  }

  MonthlyGoal goal(double amount) => MonthlyGoal(
        id: 'goal-1',
        month: DateTime(2026, 3),
        amount: amount,
        createdAt: timestamp,
        updatedAt: timestamp,
      );

  ProviderContainer containerWith({
    required List<Budget> budgets,
    required List<Expense> expenses,
    required DateTime today,
    MonthlyGoal? monthGoal,
  }) {
    return ProviderContainer(
      overrides: [
        budgetListProvider.overrideWith((ref) => budgets),
        expenseListProvider.overrideWith((ref) => expenses),
        categoryListProvider.overrideWith((ref) => categories),
        homeNowProvider.overrideWithValue(today),
        goalForMonthProvider.overrideWith((ref, month) async => monthGoal),
      ],
    );
  }

  Future<void> pumpChart(
    WidgetTester tester,
    ProviderContainer container,
  ) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(
            body: SingleChildScrollView(child: HomeProgressChart()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Icon pillIcon(WidgetTester tester) {
    return tester.widget<Icon>(
      find.descendant(
        of: find.byKey(const ValueKey('home-progress-projection-pill')),
        matching: find.byType(Icon),
      ),
    );
  }

  testWidgets('an in-progress month shows the projection pill and legend', (
    tester,
  ) async {
    final container = containerWith(
      budgets: [budget(id: 'food', categoryId: 'cat-food', amount: 1000)],
      expenses: [expense('cat-food', 400, DateTime(2026, 3, 10))],
      today: now,
    );
    addTearDown(container.dispose);

    await pumpChart(tester, container);

    expect(
      find.byKey(const ValueKey('home-progress-projection-pill')),
      findsOneWidget,
    );
    // 400 spent over 15 elapsed days -> 400 / 15 * 31 = 826.67.
    expect(find.text(r'Projected $827 · $27/day'), findsOneWidget);
    expect(find.text('Projected'), findsOneWidget);
    expect(find.text('Last month'), findsNothing);
    expect(
      find.byKey(const ValueKey('home-progress-gathering-pace')),
      findsNothing,
    );
    expect(find.byKey(const ValueKey('home-progress-chart')), findsOneWidget);
  });

  testWidgets('day 1 spend shows the gathering-pace caption only', (
    tester,
  ) async {
    final container = containerWith(
      budgets: [budget(id: 'food', categoryId: 'cat-food', amount: 1000)],
      expenses: [expense('cat-food', 40, DateTime(2026, 3, 1))],
      today: DateTime(2026, 3, 1),
    );
    addTearDown(container.dispose);

    await pumpChart(tester, container);

    expect(
      find.byKey(const ValueKey('home-progress-gathering-pace')),
      findsOneWidget,
    );
    expect(find.text('Projection available from day 2'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('home-progress-projection-pill')),
      findsNothing,
    );
    expect(find.text('Projected'), findsNothing);
  });

  testWidgets('a completed past month shows neither pill nor projection', (
    tester,
  ) async {
    final container = containerWith(
      budgets: [
        februaryBudget(id: 'feb-food', categoryId: 'cat-food', amount: 1000),
      ],
      expenses: [expense('cat-food', 500, DateTime(2026, 2, 10))],
      today: now,
    );
    addTearDown(container.dispose);
    // Browse back to February 2026, which is over.
    container.read(homeSelectedMonthProvider.notifier).previous();

    await pumpChart(tester, container);

    expect(
      find.byKey(const ValueKey('home-progress-projection-pill')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey('home-progress-gathering-pace')),
      findsNothing,
    );
    expect(find.text('Projected'), findsNothing);
    expect(find.byKey(const ValueKey('home-progress-chart')), findsOneWidget);
  });

  testWidgets('projection is primary coloured when on track', (tester) async {
    final container = containerWith(
      budgets: [budget(id: 'food', categoryId: 'cat-food', amount: 1000)],
      expenses: [expense('cat-food', 400, DateTime(2026, 3, 10))],
      today: now,
    );
    addTearDown(container.dispose);

    await pumpChart(tester, container);

    expect(pillIcon(tester).color, AppTheme.light.colorScheme.primary);
    expect(pillIcon(tester).icon, Icons.auto_graph);
  });

  testWidgets('projection turns amber when it exceeds the monthly goal', (
    tester,
  ) async {
    final container = containerWith(
      budgets: [budget(id: 'food', categoryId: 'cat-food', amount: 1000)],
      expenses: [expense('cat-food', 400, DateTime(2026, 3, 10))],
      today: now,
      monthGoal: goal(500),
    );
    addTearDown(container.dispose);

    await pumpChart(tester, container);

    expect(pillIcon(tester).color, AppTheme.light.colorScheme.secondary);
    expect(pillIcon(tester).icon, Icons.trending_up);
  });

  testWidgets('projection turns red when it exceeds the budget ceiling', (
    tester,
  ) async {
    final container = containerWith(
      budgets: [budget(id: 'food', categoryId: 'cat-food', amount: 500)],
      expenses: [expense('cat-food', 400, DateTime(2026, 3, 10))],
      today: now,
    );
    addTearDown(container.dispose);

    await pumpChart(tester, container);

    expect(pillIcon(tester).color, AppTheme.light.colorScheme.error);
    expect(pillIcon(tester).icon, Icons.trending_up);
  });

  testWidgets('the category filter updates the projected total', (
    tester,
  ) async {
    final container = containerWith(
      budgets: [
        budget(id: 'food', categoryId: 'cat-food', amount: 1000),
        budget(id: 'transport', categoryId: 'cat-transport', amount: 400),
      ],
      expenses: [
        expense('cat-food', 400, DateTime(2026, 3, 10)),
        expense('cat-transport', 200, DateTime(2026, 3, 12)),
      ],
      today: now,
    );
    addTearDown(container.dispose);

    await pumpChart(tester, container);

    // All categories: 600 spent over 15 days -> 600 / 15 * 31 = 1240.
    var series = container.read(homeProgressProvider).valueOrNull;
    expect(series!.projectedTotal, closeTo(1240, 1e-6));
    expect(find.text(r'Projected $1,240 · $40/day'), findsOneWidget);

    await tester.tap(find.text('All categories'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Transport').last);
    await tester.pumpAndSettle();

    // Transport only: 200 spent -> 200 / 15 * 31 = 413.33.
    series = container.read(homeProgressProvider).valueOrNull;
    expect(series!.budgetLimit, 400);
    expect(series.projectedTotal, closeTo(413.3333333, 1e-6));
    expect(find.text(r'Projected $413 · $13/day'), findsOneWidget);
  });
}
