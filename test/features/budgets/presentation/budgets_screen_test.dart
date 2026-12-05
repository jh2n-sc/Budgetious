import 'package:budgetious/app/theme.dart';
import 'package:budgetious/core/csv/csv_store.dart';
import 'package:budgetious/core/domain/category.dart';
import 'package:budgetious/core/storage/storage_paths.dart';
import 'package:budgetious/core/widgets/amount_prompt_form.dart';
import 'package:budgetious/features/budgets/domain/budget_math.dart';
import 'package:budgetious/features/budgets/presentation/budgets_screen.dart';
import 'package:budgetious/features/budgets/presentation/providers.dart';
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

void main() {
  final now = DateTime(2026, 3, 15);
  final timestamp = DateTime(2026, 1, 1);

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

  Widget wrap({_FakeGoalRepository? repository}) {
    return ProviderScope(
      overrides: [
        budgetSummariesProvider.overrideWith(
          (ref) => const <BudgetSummary>[],
        ),
        categoryListProvider.overrideWith((ref) => categories),
        homeNowProvider.overrideWithValue(now),
        goalRepositoryProvider.overrideWithValue(
          repository ?? _FakeGoalRepository(),
        ),
      ],
      child: MaterialApp(theme: AppTheme.light, home: const BudgetsScreen()),
    );
  }

  testWidgets('top-of-page "Add budget" button opens the budget form', (
    tester,
  ) async {
    await tester.pumpWidget(wrap());
    await tester.pumpAndSettle();

    final addButton = find.text('Add budget');
    expect(addButton, findsOneWidget);
    expect(
      find.descendant(of: find.byType(AppBar), matching: addButton),
      findsNothing,
    );

    await tester.tap(addButton);
    await tester.pumpAndSettle();

    expect(find.text('New budget'), findsOneWidget);
    expect(find.text('Groceries'), findsWidgets);
  });

  testWidgets('shows the circular add-expense FAB next to Add budget', (
    tester,
  ) async {
    await tester.pumpWidget(wrap());
    await tester.pumpAndSettle();

    final fab = tester.widget<FloatingActionButton>(
      find.byType(FloatingActionButton),
    );
    expect(fab.tooltip, 'Add expense');
    expect(fab.shape, isA<CircleBorder>());

    expect(find.text('Add budget'), findsOneWidget);
  });

  testWidgets('shows the monthly goal card with no goal set', (tester) async {
    await tester.pumpWidget(wrap());
    await tester.pumpAndSettle();

    expect(find.text('Monthly goal'), findsOneWidget);
    expect(find.text('No goal set'), findsOneWidget);
    expect(find.byTooltip('Set goal'), findsOneWidget);
    expect(find.byTooltip('Edit goal'), findsNothing);
  });

  testWidgets('setting a goal updates it through the goal controller', (
    tester,
  ) async {
    final repository = _FakeGoalRepository();
    await tester.pumpWidget(wrap(repository: repository));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Set goal'));
    await tester.pumpAndSettle();

    // The shared amount form opens in the mobile bottom-sheet seam.
    expect(find.byType(AmountPromptForm), findsOneWidget);
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.byType(Dialog), findsNothing);

    await tester.enterText(
      find.widgetWithText(TextField, 'Goal amount'),
      '450',
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(repository.stored, isNotNull);
    expect(repository.stored!.amount, 450);
    expect(find.text(r'$450.00'), findsOneWidget);
    expect(find.text('No goal set'), findsNothing);
    expect(find.byTooltip('Edit goal'), findsOneWidget);
  });

  testWidgets('clearing the goal resets it to "No goal set"', (tester) async {
    final repository = _FakeGoalRepository();
    repository.stored = MonthlyGoal(
      id: 'goal-1',
      month: DateTime(2026, 3),
      amount: 250,
      createdAt: DateTime(2026, 3, 1),
      updatedAt: DateTime(2026, 3, 1),
    );

    await tester.pumpWidget(wrap(repository: repository));
    await tester.pumpAndSettle();

    expect(find.text(r'$250.00'), findsOneWidget);

    await tester.tap(find.byTooltip('Edit goal'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Clear'));
    await tester.pumpAndSettle();

    expect(repository.stored, isNull);
    expect(find.text('No goal set'), findsOneWidget);
    expect(find.byTooltip('Set goal'), findsOneWidget);
  });
}
