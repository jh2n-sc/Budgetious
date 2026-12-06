import 'package:budgetious/app/theme.dart';
import 'package:budgetious/core/domain/category.dart';
import 'package:budgetious/features/budgets/domain/budget.dart';
import 'package:budgetious/features/budgets/presentation/providers.dart';
import 'package:budgetious/features/expenses/domain/expense.dart';
import 'package:budgetious/features/expenses/presentation/providers.dart';
import 'package:budgetious/features/goals/domain/monthly_goal.dart';
import 'package:budgetious/features/goals/presentation/providers.dart';
import 'package:budgetious/features/home/domain/home_dashboard.dart';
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
    List<Category>? categoryList,
  }) {
    return ProviderContainer(
      overrides: [
        budgetListProvider.overrideWith((ref) => budgets),
        expenseListProvider.overrideWith((ref) => expenses),
        categoryListProvider.overrideWith((ref) => categoryList ?? categories),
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

    expect(pillIcon(tester).color,
        AppTheme.goalAccent(AppTheme.light.colorScheme));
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

  /// Cumulative spend per day for a 31-day month from a sparse day -> amount
  /// map, so tests can describe only the days that matter.
  List<double> cumulativeFor({required Map<int, double> spendByDay}) {
    const daysInMonth = 31;
    final values = <double>[];
    var running = 0.0;
    for (var day = 1; day <= daysInMonth; day++) {
      running += spendByDay[day] ?? 0;
      values.add(running);
    }
    return values;
  }

  HomeProgressSeries seriesWith({
    required double budgetLimit,
    required int elapsedDays,
    required Map<int, double> spendByDay,
    double? projectedTotal,
  }) {
    final cumulative = cumulativeFor(spendByDay: spendByDay);
    final spentToDate = cumulative[elapsedDays - 1];
    final dailyPace = spentToDate / elapsedDays;
    return HomeProgressSeries(
      budgetLimit: budgetLimit,
      currentCumulative: cumulative,
      lastCumulative: const <double>[],
      daysInCurrentMonth: 31,
      daysInLastMonth: 28,
      elapsedDays: elapsedDays,
      dailyPace: dailyPace,
      projectedTotal: projectedTotal,
    );
  }

  test('computeMaxValue keeps the ceiling at 90% despite a runaway projection',
      () {
    // 3,763 spent over 2 elapsed days projects to 58,326.50 by month-end.
    final series = seriesWith(
      budgetLimit: 5000,
      elapsedDays: 2,
      spendByDay: {1: 1881, 2: 1882},
      projectedTotal: 58326.5,
    );
    expect(series.currentCumulative[1], 3763);

    final maxValue =
        ProgressChartPainter.computeMaxValue(series: series, goalAmount: 0);

    // The ceiling sits at 90% of the graph height, not ~43% as it would if the
    // projection were allowed to inflate the axis.
    expect(series.budgetLimit / maxValue, closeTo(0.90, 1e-6));
    expect(maxValue, closeTo(5000 / 0.90, 1e-6));
    expect(maxValue, isNot(closeTo(58326.5, 1)));
  });

  test('computeMaxValue scales past the ceiling when already overspent', () {
    // 6,000 already spent exceeds the 5,000 ceiling: the axis grows so the real
    // spend line stays inside the plot, still 90% at the spend level.
    final series = seriesWith(
      budgetLimit: 5000,
      elapsedDays: 2,
      spendByDay: {1: 3000, 2: 3000},
      projectedTotal: 93000,
    );
    expect(series.currentCumulative[1], 6000);

    final maxValue =
        ProgressChartPainter.computeMaxValue(series: series, goalAmount: 0);

    expect(maxValue, closeTo(6000 / 0.90, 1e-6));
    expect(series.currentCumulative[1] / maxValue, closeTo(0.90, 1e-6));
    // And it is still above the ceiling, so both lines remain visible.
    expect(series.budgetLimit / maxValue, closeTo(0.75, 1e-6));
  });

  test('computeMaxValue falls back when there is nothing to scale against', () {
    final empty = seriesWith(
      budgetLimit: 0,
      elapsedDays: 1,
      spendByDay: const {},
    );
    expect(
      ProgressChartPainter.computeMaxValue(series: empty, goalAmount: 0),
      1.0,
    );
  });

  test('computeMaxValue sizes the axis from the goal when no ceiling is set',
      () {
    final series = seriesWith(
      budgetLimit: 0,
      elapsedDays: 2,
      spendByDay: {1: 100},
    );
    final maxValue =
        ProgressChartPainter.computeMaxValue(series: series, goalAmount: 3000);
    expect(maxValue, closeTo(3000 / 0.90, 1e-6));
  });

  testWidgets(
      'a runaway projection keeps the ceiling at 90% and still shows the red '
      'projection pill', (tester) async {
    final container = containerWith(
      budgets: [budget(id: 'food', categoryId: 'cat-food', amount: 5000)],
      expenses: [expense('cat-food', 3763, DateTime(2026, 3, 2))],
      today: DateTime(2026, 3, 2),
    );
    addTearDown(container.dispose);

    await pumpChart(tester, container);

    final series = container.read(homeProgressProvider).valueOrNull!;
    expect(series.budgetLimit, 5000);
    expect(series.projectedTotal, closeTo(58326.5, 1e-6));

    final maxValue =
        ProgressChartPainter.computeMaxValue(series: series, goalAmount: 0);
    expect(5000 / maxValue, closeTo(0.90, 1e-6));

    // The exact projected total is still readable above the chart, in red.
    expect(
      find.byKey(const ValueKey('home-progress-projection-pill')),
      findsOneWidget,
    );
    expect(
      find.text(r'Projected $58,327 · $1,882/day'),
      findsOneWidget,
    );
    expect(pillIcon(tester).color, AppTheme.light.colorScheme.error);
  });

  testWidgets(
      'a long category name does not overflow at 320px and 200% text scale', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final longName = Category(
      id: 'cat-food',
      name: 'Groceries, household supplies and everything else for the family',
      colorValue: 0xFF2A6E47,
      createdAt: timestamp,
      updatedAt: timestamp,
      icon: 'groceries',
    );
    final container = containerWith(
      budgets: [budget(id: 'food', categoryId: 'cat-food', amount: 1000)],
      expenses: [expense('cat-food', 400, DateTime(2026, 3, 10))],
      today: now,
      categoryList: [longName],
    );
    addTearDown(container.dispose);
    // Select the long category so the control itself shows the worst case.
    container.read(homeCategoryFilterProvider.notifier).state = longName.id;

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.light,
          home: Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(2)),
              child: const Scaffold(
                body: SingleChildScrollView(child: HomeProgressChart()),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // The selector drops below the title at this width instead of overflowing.
    final titleBottom = tester.getBottomLeft(find.text('Budget progress')).dy;
    final selectorTop =
        tester.getTopLeft(find.byType(DropdownButton<String?>)).dy;
    expect(selectorTop, greaterThanOrEqualTo(titleBottom));
    expect(find.text(longName.name), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
