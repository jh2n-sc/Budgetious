import 'package:budgetious/app/theme.dart';
import 'package:budgetious/core/csv/csv_store.dart';
import 'package:budgetious/core/domain/category.dart';
import 'package:budgetious/core/platform/app_layout_mode.dart';
import 'package:budgetious/core/storage/storage_paths.dart';
import 'package:budgetious/core/widgets/desktop/desktop_page_header.dart';
import 'package:budgetious/features/budgets/domain/budget.dart';
import 'package:budgetious/features/budgets/presentation/providers.dart';
import 'package:budgetious/features/expenses/domain/expense.dart';
import 'package:budgetious/features/expenses/presentation/providers.dart';
import 'package:budgetious/features/goals/data/goal_repository.dart';
import 'package:budgetious/features/goals/domain/monthly_goal.dart';
import 'package:budgetious/features/goals/presentation/providers.dart';
import 'package:budgetious/features/home/presentation/desktop_home_screen.dart';
import 'package:budgetious/features/home/presentation/home_dashboard_screen.dart';
import 'package:budgetious/features/home/presentation/providers.dart';
import 'package:budgetious/features/home/presentation/widgets/category_pie_chart.dart';
import 'package:budgetious/features/home/presentation/widgets/category_ranking.dart';
import 'package:budgetious/features/home/presentation/widgets/desktop_kpi_card.dart';
import 'package:budgetious/features/home/presentation/widgets/home_progress_chart.dart';
import 'package:budgetious/features/sync/presentation/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// In-memory goal store so the screen never touches `path_provider`.
class _FakeGoalRepository extends GoalRepository {
  _FakeGoalRepository() : super(store: CsvStore(), paths: StoragePaths());

  MonthlyGoal? stored;

  @override
  Future<MonthlyGoal?> fetchForMonth(DateTime month) async => stored;

  @override
  Future<void> save(MonthlyGoal goal) async {
    stored = goal;
  }

  @override
  Future<void> delete(DateTime month) async {
    stored = null;
  }
}

/// A sync controller that never touches the network or secure storage.
class _FakeSyncController extends SyncController {
  @override
  SyncState build() => const SyncState();

  @override
  Future<void> syncNow() async {}

  @override
  Future<void> syncOnStartup() async {}
}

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
    DateTime spentAt,
  ) {
    return Expense(
      id: '${categoryId}_${spentAt.day}_$amount',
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

  List<Expense> expenses() => [
        expense('cat-food', 400, DateTime(2026, 3, 10)),
        expense('cat-transport', 200, DateTime(2026, 3, 20)),
        expense('cat-food', 300, DateTime(2026, 2, 5)),
      ];

  ProviderContainer containerWith({
    List<Expense>? monthExpenses,
    _FakeGoalRepository? goalRepository,
  }) {
    return ProviderContainer(
      overrides: [
        appLayoutModeProvider.overrideWithValue(AppLayoutMode.desktop),
        budgetListProvider.overrideWith((ref) => budgets()),
        expenseListProvider.overrideWith((ref) => monthExpenses ?? expenses()),
        categoryListProvider.overrideWith((ref) => categories),
        homeNowProvider.overrideWithValue(now),
        goalRepositoryProvider.overrideWithValue(
          goalRepository ?? _FakeGoalRepository(),
        ),
        syncControllerProvider.overrideWith(_FakeSyncController.new),
      ],
    );
  }

  Widget wrap(ProviderContainer container, {Widget? home}) {
    return UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: AppTheme.light,
        home: home ?? const DesktopHomeScreen(),
      ),
    );
  }

  void sizeDesktopView(WidgetTester tester) {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
  }

  /// The shared KPI card that renders [label].
  Finder kpiCard(String label) => find.ancestor(
        of: find.text(label),
        matching: find.byType(DesktopKpiCard),
      );

  testWidgets('routes HomeDashboardScreen to the desktop bento workspace', (
    tester,
  ) async {
    sizeDesktopView(tester);
    final container = containerWith();
    addTearDown(container.dispose);

    await tester.pumpWidget(
      wrap(container, home: const HomeDashboardScreen()),
    );
    await tester.pumpAndSettle();

    expect(find.byType(DesktopHomeScreen), findsOneWidget);
    expect(find.byType(DesktopPageHeader), findsOneWidget);
  });

  testWidgets('renders the desktop header, KPI cards and analytics split', (
    tester,
  ) async {
    sizeDesktopView(tester);
    final container = containerWith();
    addTearDown(container.dispose);

    await tester.pumpWidget(wrap(container));
    await tester.pumpAndSettle();

    // Workspace header instead of mobile app-bar + FAB chrome.
    expect(find.byType(DesktopPageHeader), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsNothing);
    expect(find.byType(AppBar), findsNothing);

    // Top KPI row.
    expect(find.text('Monthly budget'), findsOneWidget);
    expect(find.text('Spent this month'), findsOneWidget);
    // "Monthly goal" also labels the progress chart's series control.
    expect(find.text('Monthly goal'), findsWidgets);
    expect(find.byType(DesktopKpiCard), findsNWidgets(3));
    expect(find.text('Fixed ceiling for this month'), findsOneWidget);
    expect(find.text('Goal for this month'), findsOneWidget);

    // Analytics split.
    expect(find.byType(HomeProgressChart), findsOneWidget);
    expect(find.byType(CategoryPieChart), findsOneWidget);
    expect(find.byType(CategoryRanking), findsOneWidget);
    expect(find.text('Category ranking'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('lays the three KPI cards out side by side in one row', (
    tester,
  ) async {
    sizeDesktopView(tester);
    final container = containerWith();
    addTearDown(container.dispose);

    await tester.pumpWidget(wrap(container));
    await tester.pumpAndSettle();

    final limitCard = tester.getTopLeft(kpiCard('Monthly budget'));
    final trendCard = tester.getTopLeft(kpiCard('Spent this month'));
    final goalCard = tester.getTopLeft(kpiCard('Monthly goal'));

    expect(trendCard.dy, limitCard.dy);
    expect(goalCard.dy, limitCard.dy);
    expect(trendCard.dx, greaterThan(limitCard.dx));
    expect(goalCard.dx, greaterThan(trendCard.dx));
  });

  testWidgets('gives all three KPI cards the same height and top edge', (
    tester,
  ) async {
    sizeDesktopView(tester);
    final container = containerWith();
    addTearDown(container.dispose);

    await tester.pumpWidget(wrap(container));
    await tester.pumpAndSettle();

    final limit = kpiCard('Monthly budget');
    final trend = kpiCard('Spent this month');
    final goal = kpiCard('Monthly goal');

    final limitSize = tester.getSize(limit);
    final trendSize = tester.getSize(trend);
    final goalSize = tester.getSize(goal);

    // One shared card layout inside an equal-height row.
    expect(trendSize.height, limitSize.height);
    expect(goalSize.height, limitSize.height);
    expect(limitSize.width, trendSize.width);
    expect(goalSize.width, limitSize.width);

    final limitTop = tester.getTopLeft(limit).dy;
    expect(tester.getTopLeft(trend).dy, limitTop);
    expect(tester.getTopLeft(goal).dy, limitTop);
    expect(tester.takeException(), isNull);
  });

  testWidgets('renders the KPI and analytics cards top-aligned, not centred', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final container = containerWith();
    addTearDown(container.dispose);

    await tester.pumpWidget(wrap(container));
    await tester.pumpAndSettle();

    final headerBottom =
        tester.getBottomLeft(find.byType(DesktopPageHeader)).dy;
    // The scroll view starts right under the header (24px canvas padding).
    expect(
      tester.getTopLeft(kpiCard('Monthly budget')).dy,
      lessThan(headerBottom + 60),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('uses the larger desktop legend type in the category pie', (
    tester,
  ) async {
    sizeDesktopView(tester);
    final container = containerWith();
    addTearDown(container.dispose);

    await tester.pumpWidget(wrap(container));
    await tester.pumpAndSettle();

    final legendLabel = tester.widget<Text>(
      find.descendant(
        of: find.byType(CategoryPieChart),
        matching: find.text('Food'),
      ),
    );
    final fontSize = legendLabel.style!.fontSize!;
    expect(fontSize, greaterThanOrEqualTo(14));

    // The chart itself is drawn larger than the mobile 140px default.
    final chart = tester.getSize(
      find.byKey(const ValueKey('home-category-pie')),
    );
    expect(chart.width, 180);
    expect(tester.takeException(), isNull);
  });

  testWidgets('month stepper steps months and "Today" returns to now', (
    tester,
  ) async {
    sizeDesktopView(tester);
    final container = containerWith();
    addTearDown(container.dispose);

    await tester.pumpWidget(wrap(container));
    await tester.pumpAndSettle();

    expect(find.text('March 2026'), findsOneWidget);
    // Already on the current month, so the jump-back action is not offered.
    expect(
      find.byKey(const ValueKey('desktop-home-today-button')),
      findsNothing,
    );

    await tester.tap(find.byTooltip('Previous month'));
    await tester.pumpAndSettle();

    expect(find.text('February 2026'), findsOneWidget);
    final todayButton = find.byKey(
      const ValueKey('desktop-home-today-button'),
    );
    expect(todayButton, findsOneWidget);

    await tester.tap(todayButton);
    await tester.pumpAndSettle();

    expect(find.text('March 2026'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('desktop-home-today-button')),
      findsNothing,
    );
  });

  testWidgets('quick-edits the monthly goal in a centered dialog', (
    tester,
  ) async {
    sizeDesktopView(tester);
    final repository = _FakeGoalRepository();
    final container = containerWith(goalRepository: repository);
    addTearDown(container.dispose);

    await tester.pumpWidget(wrap(container));
    await tester.pumpAndSettle();

    expect(find.text('No goal set'), findsOneWidget);

    await tester.tap(find.byTooltip('Set goal'));
    await tester.pumpAndSettle();

    // A centered desktop Dialog, not a mobile bottom sheet.
    expect(find.byType(Dialog), findsOneWidget);
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('Monthly goal'), findsWidgets);

    await tester.enterText(
      find.widgetWithText(TextField, 'Goal amount'),
      '450',
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(repository.stored, isNotNull);
    expect(repository.stored!.amount, 450);
    expect(find.text(r'$450.00'), findsWidgets);
    expect(find.text('No goal set'), findsNothing);
    expect(find.byTooltip('Edit goal'), findsOneWidget);
  });

  testWidgets('header refresh and add-expense actions are wired', (
    tester,
  ) async {
    sizeDesktopView(tester);
    final container = containerWith();
    addTearDown(container.dispose);

    await tester.pumpWidget(wrap(container));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('desktop-header-refresh')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('desktop-header-add-expense')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('desktop-header-refresh')));
    await tester.pumpAndSettle();

    expect(find.text('Monthly budget'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('keeps the month stepper reachable at a compact width', (
    tester,
  ) async {
    // 680px is below DesktopPageHeader's 720px compact breakpoint, so the
    // header drops its center slot.
    tester.view.physicalSize = const Size(680, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final container = containerWith();
    addTearDown(container.dispose);

    await tester.pumpWidget(wrap(container));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('desktop-home-compact-stepper')),
      findsOneWidget,
    );
    expect(find.byTooltip('Previous month'), findsOneWidget);
    expect(find.byTooltip('Next month'), findsOneWidget);
    expect(find.text('March 2026'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // ...and it sits directly under the header rather than inside it.
    final headerBottom =
        tester.getBottomLeft(find.byType(DesktopPageHeader)).dy;
    final barTop = tester
        .getTopLeft(find.byKey(const ValueKey('desktop-home-compact-stepper')))
        .dy;
    expect(barTop, closeTo(headerBottom, 0.01));
    expect(
      tester.getTopLeft(find.byTooltip('Previous month')).dy,
      greaterThanOrEqualTo(headerBottom),
    );

    await tester.tap(find.byTooltip('Previous month'));
    await tester.pumpAndSettle();

    expect(find.text('February 2026'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('desktop-home-today-button')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('stacks the KPI cards and analytics on a narrow workspace', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(584, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final container = containerWith();
    addTearDown(container.dispose);

    await tester.pumpWidget(wrap(container));
    await tester.pumpAndSettle();

    final limitCard = tester.getTopLeft(kpiCard('Monthly budget'));
    final trendCard = tester.getTopLeft(kpiCard('Spent this month'));
    final goalCard = tester.getTopLeft(kpiCard('Monthly goal'));

    // Below the wide breakpoints the bento rows stack vertically.
    expect(trendCard.dx, limitCard.dx);
    expect(goalCard.dx, limitCard.dx);
    expect(trendCard.dy, greaterThan(limitCard.dy));
    expect(goalCard.dy, greaterThan(trendCard.dy));
    expect(tester.takeException(), isNull);
  });
}
