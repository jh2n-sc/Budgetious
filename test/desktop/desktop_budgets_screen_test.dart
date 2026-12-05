import 'package:budgetious/app/theme.dart';
import 'package:budgetious/core/csv/csv_store.dart';
import 'package:budgetious/core/domain/category.dart';
import 'package:budgetious/core/platform/app_layout_mode.dart';
import 'package:budgetious/core/storage/storage_paths.dart';
import 'package:budgetious/core/widgets/amount_prompt_form.dart';
import 'package:budgetious/core/widgets/desktop/desktop_empty_state.dart';
import 'package:budgetious/core/widgets/desktop/desktop_page_header.dart';
import 'package:budgetious/features/budgets/data/budget_repository.dart';
import 'package:budgetious/features/budgets/domain/budget.dart';
import 'package:budgetious/features/budgets/domain/budget_math.dart';
import 'package:budgetious/features/budgets/presentation/budgets_screen.dart';
import 'package:budgetious/features/budgets/presentation/desktop_budgets_screen.dart';
import 'package:budgetious/features/budgets/presentation/providers.dart';
import 'package:budgetious/features/budgets/presentation/widgets/budget_form.dart';
import 'package:budgetious/features/budgets/presentation/widgets/budget_summary_card.dart';
import 'package:budgetious/features/goals/data/goal_repository.dart';
import 'package:budgetious/features/goals/domain/monthly_goal.dart';
import 'package:budgetious/features/goals/presentation/providers.dart';
import 'package:budgetious/features/home/presentation/providers.dart';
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

/// Records budget mutations instead of writing CSV files.
class _FakeBudgetRepository extends BudgetRepository {
  _FakeBudgetRepository() : super(store: CsvStore(), paths: StoragePaths());

  final Map<String, double> addedMoney = <String, double>{};
  final List<String> deleted = <String>[];
  final List<Budget> saved = <Budget>[];

  @override
  Future<void> addMoney(String id, double delta) async {
    addedMoney[id] = delta;
  }

  @override
  Future<void> deleteBudget(String id) async {
    deleted.add(id);
  }

  @override
  Future<void> saveBudget(Budget budget) async {
    saved.add(budget);
  }
}

void main() {
  final now = DateTime(2026, 3, 15);
  final timestamp = DateTime.utc(2026, 1, 1);

  final categories = [
    Category(
      id: 'cat-food',
      name: 'Groceries',
      icon: 'shopping_cart',
      colorValue: 0xFF4CAF50,
      createdAt: timestamp,
      updatedAt: timestamp,
    ),
  ];

  Budget monthlyBudget() => Budget(
        id: 'monthly',
        name: 'Monthly',
        categoryId: 'cat-food',
        amount: 1200,
        periodStart: DateTime(2026, 3, 1),
        periodEnd: DateTime(2026, 3, 31),
        createdAt: timestamp,
        updatedAt: timestamp,
      );

  Budget offBudgetBudget() => Budget(
        id: 'off-budget',
        name: 'Off-budget',
        categoryId: 'cat-food',
        amount: 300,
        periodStart: DateTime(2026, 3, 1),
        periodEnd: DateTime(2026, 3, 31),
        createdAt: timestamp,
        updatedAt: timestamp,
        type: BudgetType.offBudget,
      );

  Budget travelBudget() => Budget(
        id: 'travel',
        name: 'Travel',
        categoryId: 'cat-food',
        amount: 500,
        periodStart: DateTime(2026, 3, 1),
        periodEnd: DateTime(2026, 3, 31),
        createdAt: timestamp,
        updatedAt: timestamp,
      );

  List<BudgetSummary> summaries() => [
        BudgetSummary(budget: monthlyBudget(), totalSpent: 400),
        BudgetSummary(budget: offBudgetBudget(), totalSpent: 100),
        BudgetSummary(budget: travelBudget(), totalSpent: 50),
      ];

  Widget wrap(
    List<BudgetSummary> items, {
    _FakeGoalRepository? goalRepository,
    _FakeBudgetRepository? budgetRepository,
    Widget home = const DesktopBudgetsScreen(),
    AppLayoutMode layoutMode = AppLayoutMode.desktop,
  }) {
    return ProviderScope(
      overrides: [
        appLayoutModeProvider.overrideWithValue(layoutMode),
        budgetSummariesProvider.overrideWith((ref) => items),
        categoryListProvider.overrideWith((ref) => categories),
        homeNowProvider.overrideWithValue(now),
        goalRepositoryProvider.overrideWithValue(
          goalRepository ?? _FakeGoalRepository(),
        ),
        budgetRepositoryProvider.overrideWithValue(
          budgetRepository ?? _FakeBudgetRepository(),
        ),
      ],
      child: MaterialApp(theme: AppTheme.light, home: home),
    );
  }

  void sizeDesktopView(WidgetTester tester) {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
  }

  testWidgets('routes BudgetsScreen to the desktop budgets workspace', (
    tester,
  ) async {
    sizeDesktopView(tester);

    await tester.pumpWidget(
      wrap(const <BudgetSummary>[], home: const BudgetsScreen()),
    );
    await tester.pumpAndSettle();

    expect(find.byType(DesktopBudgetsScreen), findsOneWidget);
    expect(find.byType(DesktopPageHeader), findsOneWidget);
    expect(find.byType(AppBar), findsNothing);
    expect(find.byType(FloatingActionButton), findsNothing);
  });

  testWidgets('shows the desktop empty state when there are no budgets', (
    tester,
  ) async {
    sizeDesktopView(tester);

    await tester.pumpWidget(wrap(const <BudgetSummary>[]));
    await tester.pumpAndSettle();

    expect(find.byType(DesktopEmptyState), findsOneWidget);
    expect(find.text('No budgets yet'), findsOneWidget);
    expect(
      find.text('Create a budget to start tracking your spending.'),
      findsOneWidget,
    );
    // The header action and the empty-state call to action.
    expect(find.text('Add budget'), findsNWidgets(2));
    expect(find.text('Set monthly goal'), findsOneWidget);
  });

  testWidgets('lays budget cards out in a multi-column grid', (tester) async {
    sizeDesktopView(tester);

    await tester.pumpWidget(wrap(summaries()));
    await tester.pumpAndSettle();

    expect(find.byType(BudgetSummaryCard), findsNWidgets(3));

    final monthly = find.text('Monthly');
    final offBudget = find.text('Off-budget').first;
    final travel = find.text('Travel');
    expect(monthly, findsOneWidget);
    expect(travel, findsOneWidget);

    final monthlyTop = tester.getTopLeft(monthly);
    final offBudgetTop = tester.getTopLeft(offBudget);
    final travelTop = tester.getTopLeft(travel);

    // Three cards share one row and grow left-to-right at 1280px.
    expect(offBudgetTop.dy, monthlyTop.dy);
    expect(travelTop.dy, monthlyTop.dy);
    expect(offBudgetTop.dx, greaterThan(monthlyTop.dx));
    expect(travelTop.dx, greaterThan(offBudgetTop.dx));
    expect(tester.takeException(), isNull);
  });

  testWidgets('"Add budget" opens the budget form in a dialog, not a sheet', (
    tester,
  ) async {
    sizeDesktopView(tester);

    await tester.pumpWidget(wrap(summaries()));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('desktop-add-budget')));
    await tester.pumpAndSettle();

    expect(find.byType(Dialog), findsOneWidget);
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.byType(BudgetForm), findsOneWidget);
    expect(find.text('New budget'), findsOneWidget);
  });

  testWidgets('card tap opens the editing form in a dialog', (tester) async {
    sizeDesktopView(tester);

    await tester.pumpWidget(wrap(summaries()));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Edit budget').first);
    await tester.pumpAndSettle();

    expect(find.byType(Dialog), findsOneWidget);
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.byType(BudgetForm), findsOneWidget);
  });

  testWidgets('add money prompt is a centered modal dialog', (tester) async {
    sizeDesktopView(tester);
    final repository = _FakeBudgetRepository();

    await tester.pumpWidget(wrap(summaries(), budgetRepository: repository));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Add money').first);
    await tester.pumpAndSettle();

    expect(find.byType(Dialog), findsOneWidget);
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('Add money to "Monthly"'), findsOneWidget);
    // Both shells share the same amount form behind the adaptive modal.
    expect(find.byType(AmountPromptForm), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextField, 'Amount to add'),
      '125',
    );
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();

    expect(repository.addedMoney['monthly'], 125);
    expect(find.byType(Dialog), findsNothing);
  });

  testWidgets('goal pill edits the monthly goal in a modal dialog', (
    tester,
  ) async {
    sizeDesktopView(tester);
    final goalRepository = _FakeGoalRepository();

    await tester.pumpWidget(
      wrap(
        summaries(),
        goalRepository: goalRepository,
        budgetRepository: _FakeBudgetRepository(),
      ),
    );
    await tester.pumpAndSettle();

    final goalButton = find.byKey(
      const ValueKey('desktop-budgets-goal-button'),
    );
    expect(goalButton, findsOneWidget);
    expect(find.text('Set monthly goal'), findsOneWidget);

    await tester.tap(goalButton);
    await tester.pumpAndSettle();

    expect(find.byType(Dialog), findsOneWidget);
    expect(find.byType(BottomSheet), findsNothing);

    await tester.enterText(
      find.widgetWithText(TextField, 'Goal amount'),
      '450',
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(goalRepository.stored, isNotNull);
    expect(goalRepository.stored!.amount, 450);
    expect(find.text('Set monthly goal'), findsNothing);
    expect(
      find.descendant(of: goalButton, matching: find.text('Goal: ')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: goalButton, matching: find.text(r'$450.00')),
      findsOneWidget,
    );
  });

  testWidgets('delete asks for confirmation and removes the budget', (
    tester,
  ) async {
    sizeDesktopView(tester);
    final repository = _FakeBudgetRepository();

    await tester.pumpWidget(wrap(summaries(), budgetRepository: repository));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Delete budget').first);
    await tester.pumpAndSettle();

    expect(find.text('Delete budget?'), findsOneWidget);
    expect(repository.deleted, isEmpty);

    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    expect(repository.deleted, ['monthly']);
    expect(find.text('Delete budget?'), findsNothing);
  });

  testWidgets('header exposes refresh and add-expense actions', (tester) async {
    sizeDesktopView(tester);

    await tester.pumpWidget(wrap(summaries()));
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

    expect(find.byType(BudgetSummaryCard), findsNWidgets(3));
    expect(tester.takeException(), isNull);
  });

  testWidgets('fits the header at the 584px workspace with icon actions', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(584, 560);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(wrap(summaries()));
    await tester.pumpAndSettle();

    // Nothing overflows and the title never collapses to zero width.
    expect(tester.takeException(), isNull);
    expect(find.text('Budgets'), findsOneWidget);
    expect(tester.getSize(find.text('Budgets')).width, greaterThan(0));

    // Compact header: the goal pill and Add budget collapse to icon buttons
    // with the same keys, and Add expense drops its label.
    final goalButton = find.byKey(
      const ValueKey('desktop-budgets-goal-button'),
    );
    final addBudget = find.byKey(const ValueKey('desktop-add-budget'));
    expect(goalButton, findsOneWidget);
    expect(addBudget, findsOneWidget);
    expect(find.text('Set monthly goal'), findsNothing);
    expect(find.text('Add budget'), findsNothing);
    expect(find.byTooltip('Set monthly goal'), findsOneWidget);
    expect(find.byTooltip('Add budget'), findsOneWidget);
    expect(find.text('Add expense'), findsNothing);
    expect(find.byTooltip('Add expense'), findsOneWidget);

    // The icon-only goal button still opens the goal editor.
    await tester.tap(goalButton);
    await tester.pumpAndSettle();
    expect(find.text('Monthly goal'), findsOneWidget);
    expect(find.byType(Dialog), findsOneWidget);
  });

  testWidgets('starts the card grid directly under the header', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(wrap(summaries()));
    await tester.pumpAndSettle();

    final headerBottom =
        tester.getBottomLeft(find.byType(DesktopPageHeader)).dy;
    final firstCardTop =
        tester.getTopLeft(find.byType(BudgetSummaryCard).first).dy;

    // Top aligned instead of vertically centred: only the 24px grid padding
    // (plus the card's own border) separates the header from the first card.
    expect(firstCardTop, greaterThan(headerBottom));
    expect(firstCardTop - headerBottom, lessThan(120));
    expect(tester.takeException(), isNull);
  });

  testWidgets('reflows to two columns at the minimum window width', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(840, 600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(wrap(summaries()));
    await tester.pumpAndSettle();

    expect(find.byType(BudgetSummaryCard), findsNWidgets(3));

    final monthly = tester.getTopLeft(find.text('Monthly'));
    final offBudget = tester.getTopLeft(find.text('Off-budget').first);
    final travel = tester.getTopLeft(find.text('Travel'));

    // Two cards per row at 840px, with the third wrapping below.
    expect(offBudget.dy, monthly.dy);
    expect(offBudget.dx, greaterThan(monthly.dx));
    expect(travel.dy, greaterThan(monthly.dy));
    expect(tester.takeException(), isNull);
  });
}
