import 'package:budgetious/app/theme.dart';
import 'package:budgetious/core/domain/category.dart';
import 'package:budgetious/core/domain/category_icons.dart';
import 'package:budgetious/features/budgets/domain/budget.dart';
import 'package:budgetious/features/budgets/presentation/providers.dart';
import 'package:budgetious/features/expenses/domain/expense.dart';
import 'package:budgetious/features/expenses/presentation/providers.dart';
import 'package:budgetious/features/home/domain/home_dashboard.dart';
import 'package:budgetious/features/home/presentation/home_dashboard_screen.dart';
import 'package:budgetious/features/home/presentation/providers.dart';
import 'package:budgetious/features/home/presentation/widgets/category_pie_chart.dart';
import 'package:budgetious/features/home/presentation/widgets/category_ranking.dart';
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

  Expense expense(
    String categoryId,
    double amount,
    DateTime spentAt, {
    String? budgetId,
  }) {
    return Expense(
      id: '${categoryId}_${spentAt.day}_$amount',
      budgetId: budgetId,
      categoryId: categoryId,
      amount: amount,
      spentAt: spentAt,
      createdAt: spentAt,
      updatedAt: spentAt,
    );
  }

  List<Budget> budgets() => [
        budget(id: 'food', categoryId: 'cat-food', amount: 1000),
        budget(id: 'transport', categoryId: 'cat-transport', amount: 400),
      ];

  List<Expense> currentExpenses() => [
        expense('cat-food', 400, DateTime(2026, 3, 10)),
        expense('cat-transport', 200, DateTime(2026, 3, 20)),
      ];

  List<Expense> previousExpenses() => [
        expense('cat-food', 300, DateTime(2026, 2, 5)),
      ];

  ProviderContainer containerWith(
    List<Expense> expenses, {
    List<Budget>? monthBudgets,
  }) {
    return ProviderContainer(
      overrides: [
        budgetListProvider.overrideWith((ref) => monthBudgets ?? budgets()),
        expenseListProvider.overrideWith((ref) => expenses),
        categoryListProvider.overrideWith((ref) => categories),
        homeNowProvider.overrideWithValue(now),
      ],
    );
  }

  Widget wrap(ProviderContainer container) {
    return UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: AppTheme.light,
        home: const HomeDashboardScreen(),
      ),
    );
  }

  testWidgets('shows the monthly budget and current spend', (tester) async {
    final container =
        containerWith([...currentExpenses(), ...previousExpenses()]);
    addTearDown(container.dispose);

    await tester.pumpWidget(wrap(container));
    await tester.pumpAndSettle();

    expect(find.text('Monthly budget'), findsOneWidget);
    expect(find.text(r'$1,400.00'), findsOneWidget);
    expect(find.text('Spent this month'), findsOneWidget);
    expect(find.text(r'$600.00'), findsOneWidget);
  });

  testWidgets('steps through months with the arrow buttons', (tester) async {
    final container = containerWith([
      expense('cat-food', 300, DateTime(2026, 2, 5)),
      expense('cat-food', 50, DateTime(2026, 4, 5)),
    ]);
    addTearDown(container.dispose);

    await tester.pumpWidget(wrap(container));
    await tester.pumpAndSettle();

    expect(find.text('March 2026'), findsOneWidget);
    // Once in BudgetLimitCard and once as $1,400.00 leftover in SpendTrendCard.
    expect(find.text(r'$1,400.00'), findsNWidgets(2));

    await tester.tap(find.byTooltip('Previous month'));
    await tester.pumpAndSettle();
    expect(find.text('February 2026'), findsOneWidget);
    expect(find.text(r'$300.00'), findsOneWidget);

    await tester.tap(find.byTooltip('Next month'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Next month'));
    await tester.pumpAndSettle();
    expect(find.text('April 2026'), findsOneWidget);
  });

  testWidgets('disables arrows at the data bounds and shows the goal card', (
    tester,
  ) async {
    final container =
        containerWith([...currentExpenses(), ...previousExpenses()]);
    addTearDown(container.dispose);

    await tester.pumpWidget(wrap(container));
    await tester.pumpAndSettle();

    final next = tester.widget<IconButton>(
      find.widgetWithIcon(IconButton, Icons.chevron_right),
    );
    expect(next.onPressed, isNull);

    final prev = tester.widget<IconButton>(
      find.widgetWithIcon(IconButton, Icons.chevron_left),
    );
    expect(prev.onPressed, isNotNull);

    // Once in the goal card title and once in the progress chart legend.
    expect(find.text('Monthly goal'), findsNWidgets(2));
    expect(find.text('No goal set'), findsOneWidget);

    // The goal is read-only on Home; it is edited on the Budgets screen.
    expect(find.byTooltip('Edit goal'), findsNothing);
    expect(find.byTooltip('Set goal'), findsNothing);
    expect(find.byIcon(Icons.edit_outlined), findsNothing);
  });

  testWidgets('shows remaining leftover when spending is within budget', (
    tester,
  ) async {
    final container = containerWith([
      expense('cat-food', 250, DateTime(2026, 3, 10)),
    ]);
    addTearDown(container.dispose);

    await tester.pumpWidget(wrap(container));
    await tester.pumpAndSettle();

    expect(find.text('left'), findsOneWidget);
    expect(find.text(r'$1,150.00'), findsOneWidget);
    expect(find.byIcon(Icons.account_balance_wallet_outlined), findsOneWidget);
  });

  testWidgets('shows zero leftover warning when spending exceeds budget', (
    tester,
  ) async {
    final container = containerWith([
      expense('cat-food', 1600, DateTime(2026, 3, 10)),
    ]);
    addTearDown(container.dispose);

    await tester.pumpWidget(wrap(container));
    await tester.pumpAndSettle();

    expect(find.text('left'), findsOneWidget);
    expect(find.text(r'$0.00'), findsOneWidget);
    expect(find.byIcon(Icons.warning_amber_outlined), findsOneWidget);
  });

  testWidgets('renders the progress graph, pie chart and ranking', (
    tester,
  ) async {
    final container =
        containerWith([...currentExpenses(), ...previousExpenses()]);
    addTearDown(container.dispose);

    await tester.pumpWidget(wrap(container));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('home-progress-chart')),
      findsOneWidget,
    );

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('home-category-pie')),
      300,
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('home-category-pie')),
      findsOneWidget,
    );
    expect(find.byType(CategoryPieChart), findsOneWidget);

    await tester.scrollUntilVisible(find.byType(CategoryRanking), 300);
    await tester.pumpAndSettle();

    expect(find.byType(CategoryRanking), findsOneWidget);
    expect(find.text('Category ranking'), findsOneWidget);
    expect(find.text('Food'), findsWidgets);
    expect(find.text('Transport'), findsWidgets);
  });

  testWidgets('category dropdown filters the progress series', (
    tester,
  ) async {
    final container =
        containerWith([...currentExpenses(), ...previousExpenses()]);
    addTearDown(container.dispose);

    await tester.pumpWidget(wrap(container));
    await tester.pumpAndSettle();

    await tester.tap(find.text('All categories'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Transport').last);
    await tester.pumpAndSettle();

    expect(container.read(homeCategoryFilterProvider), 'cat-transport');
    final series = container.read(homeProgressProvider).valueOrNull;
    expect(series, isNotNull);
    expect(series!.budgetLimit, 400);
    expect(series.currentCumulative.last, 200);
  });

  testWidgets('shows an empty message when there is no spending', (
    tester,
  ) async {
    final container = containerWith(const [], monthBudgets: const []);
    addTearDown(container.dispose);

    await tester.pumpWidget(wrap(container));
    await tester.pumpAndSettle();

    expect(find.text('No spending to chart yet'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('No expenses recorded this month.'),
      300,
    );
    await tester.pumpAndSettle();
    expect(find.text('No expenses recorded this month.'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('No spending recorded this month.'),
      300,
    );
    await tester.pumpAndSettle();

    expect(find.text('No spending recorded this month.'), findsOneWidget);
  });

  testWidgets('places the month navigator below the AppBar border', (
    tester,
  ) async {
    final container = containerWith(currentExpenses());
    addTearDown(container.dispose);

    await tester.pumpWidget(wrap(container));
    await tester.pumpAndSettle();

    final appBar = tester.widget<AppBar>(find.byType(AppBar));
    expect(appBar.bottom, isNull);
    final appBarBottom = tester.getBottomLeft(find.byType(AppBar)).dy;
    final monthTop = tester.getTopLeft(find.text('March 2026')).dy;
    expect(monthTop, greaterThanOrEqualTo(appBarBottom));
  });

  testWidgets('off-budget spending is excluded from the monthly total', (
    tester,
  ) async {
    final offBudgetBudget = budget(
      id: 'off-budget',
      categoryId: 'cat-food',
      amount: 500,
    ).copyWith(type: BudgetType.offBudget);
    final container = containerWith(
      [
        expense('cat-food', 400, DateTime(2026, 3, 10)),
        expense('cat-food', 250, DateTime(2026, 3, 12), budgetId: 'off-budget'),
      ],
      monthBudgets: [...budgets(), offBudgetBudget],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(wrap(container));
    await tester.pumpAndSettle();

    // The ceiling stays at the monthly budgets and the off-budget expense does
    // not inflate 'Spent this month' or reduce the leftover.
    expect(find.text(r'$1,400.00'), findsOneWidget);
    expect(find.text(r'$400.00'), findsOneWidget);
    expect(find.text(r'$1,000.00'), findsOneWidget);

    // The off-budget amount is surfaced as its own summary caption.
    expect(find.text('Off-budget: '), findsOneWidget);
    expect(find.text(r'$250.00'), findsWidgets);

    await tester.scrollUntilVisible(find.byType(CategoryRanking), 300);
    await tester.pumpAndSettle();

    expect(find.text('Off-budget'), findsWidgets);
  });

  testWidgets('pie chart and ranking survive 320px at 200% text scale', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final container = containerWith(currentExpenses());
    addTearDown(container.dispose);

    // Eleven categories so the ranking shows a two-digit rank.
    final categoryList = [
      for (var i = 1; i <= 11; i++)
        Category(
          id: 'cat-$i',
          name: 'Category $i with a fairly long display name',
          colorValue: 0xFF223300 + i * 0x000A0A,
          createdAt: timestamp,
          updatedAt: timestamp,
          icon: 'groceries',
        ),
    ];
    final index = {for (final category in categoryList) category.id: category};
    final spending = [
      for (var i = 0; i < categoryList.length; i++)
        HomeCategorySpend(
          categoryId: categoryList[i].id,
          amount: 1000 - i * 40,
        ),
    ];

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.light,
          home: Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(2)),
              child: Scaffold(
                body: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      CategoryPieChart(
                        slices: [
                          for (final item in spending)
                            PieSlice(
                              label: index[item.categoryId]!.name,
                              value: item.amount,
                              color: CategoryIcons.colorFor(
                                index[item.categoryId]!.colorValue,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      CategoryRanking(spending: spending, categories: index),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // The donut stacks above its legend...
    expect(find.byKey(const ValueKey('home-category-pie')), findsOneWidget);
    expect(
      tester.getBottomLeft(find.byKey(const ValueKey('home-category-pie'))).dy,
      lessThanOrEqualTo(
        tester.getTopLeft(find.text(categoryList.first.name).first).dy,
      ),
    );

    // ...and the two-digit rank grows instead of clipping into its avatar.
    expect(find.text('11'), findsOneWidget);
    expect(
      tester.getTopRight(find.text('11')).dx,
      lessThanOrEqualTo(tester.getTopLeft(find.byType(CircleAvatar).last).dx),
    );
    expect(tester.takeException(), isNull);
  });
}
