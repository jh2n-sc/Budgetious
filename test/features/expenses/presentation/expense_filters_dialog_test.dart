import 'package:budgetious/app/theme.dart';
import 'package:budgetious/core/domain/category.dart';
import 'package:budgetious/features/expenses/domain/expense.dart';
import 'package:budgetious/features/expenses/domain/expense_filters.dart';
import 'package:budgetious/features/expenses/presentation/expenses_screen.dart';
import 'package:budgetious/features/expenses/presentation/providers.dart';
import 'package:budgetious/features/expenses/presentation/widgets/expense_filters.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime.now();

  final categories = [
    Category(
      id: 'cat-food',
      name: 'Groceries',
      icon: 'shopping_cart',
      colorValue: 0xFF4CAF50,
      createdAt: now,
      updatedAt: now,
    ),
    Category(
      id: 'cat-transit',
      name: 'Transit',
      icon: 'directions_bus',
      colorValue: 0xFF2196F3,
      createdAt: now,
      updatedAt: now,
    ),
  ];

  const budgets = {'budget-1': 'Monthly budget', 'budget-2': 'Travel'};

  final expenses = [
    Expense(
      id: 'exp-1',
      categoryId: 'cat-food',
      budgetId: 'budget-1',
      amount: 12.5,
      note: 'Morning coffee',
      spentAt: now,
      createdAt: now,
      updatedAt: now,
    ),
    Expense(
      id: 'exp-2',
      categoryId: 'cat-transit',
      budgetId: 'budget-2',
      amount: 45.0,
      note: 'Subway pass',
      spentAt: now,
      createdAt: now,
      updatedAt: now,
    ),
  ];

  Widget buildSubject() {
    return ProviderScope(
      overrides: [
        expenseListProvider.overrideWith((ref) async => expenses),
        expenseCategoriesProvider.overrideWith((ref) async => categories),
        expenseBudgetLabelsProvider.overrideWith((ref) async => budgets),
      ],
      child: MaterialApp(theme: AppTheme.light, home: const ExpensesScreen()),
    );
  }

  Future<void> openFilters(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Filter expenses'));
    await tester.pumpAndSettle();
  }

  testWidgets('opens the filter dialog from the filter button', (
    tester,
  ) async {
    await tester.pumpWidget(buildSubject());
    await tester.pumpAndSettle();

    expect(find.text('Morning coffee'), findsOneWidget);
    expect(find.text('Subway pass'), findsOneWidget);

    await openFilters(tester);
    expect(find.byType(ExpenseFiltersDialog), findsOneWidget);
    expect(find.text('Filter expenses'), findsOneWidget);
  });

  testWidgets('applying a category filter updates the list and badge', (
    tester,
  ) async {
    await tester.pumpWidget(buildSubject());
    await tester.pumpAndSettle();

    await openFilters(tester);

    await tester.tap(find.text('All categories'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Groceries').last);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();

    expect(find.byType(ExpenseFiltersDialog), findsNothing);
    expect(find.text('Morning coffee'), findsOneWidget);
    expect(find.text('Subway pass'), findsNothing);

    final badge = tester.widget<Badge>(find.byType(Badge));
    expect(badge.isLabelVisible, isTrue);
    expect(find.text('Groceries'), findsWidgets);
  });

  testWidgets('applying a budget filter narrows the expenses', (tester) async {
    await tester.pumpWidget(buildSubject());
    await tester.pumpAndSettle();

    await openFilters(tester);

    await tester.tap(find.text('All budgets'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Travel').last);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();

    expect(find.text('Subway pass'), findsOneWidget);
    expect(find.text('Morning coffee'), findsNothing);
  });

  testWidgets('reset restores the default filters and keeps the search', (
    tester,
  ) async {
    await tester.pumpWidget(buildSubject());
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, 'pass');
    await tester.pumpAndSettle();

    await openFilters(tester);
    await tester.tap(find.text('All categories'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Groceries').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();

    // Category + search: no expense matches both.
    expect(find.text('No matching expenses'), findsOneWidget);

    await openFilters(tester);
    await tester.tap(find.text('Reset'));
    await tester.pumpAndSettle();

    // Search is preserved while the category filter is cleared.
    expect(find.text('Subway pass'), findsOneWidget);
    expect(find.text('Morning coffee'), findsNothing);
  });

  test('counts active filters against the default month start', () {
    final defaultFilters = defaultExpenseFilters(1);

    expect(activeFilterCount(defaultFilters, 1), 0);
    expect(
      activeFilterCount(
        ExpenseFilters(
            categoryId: 'cat-food', fromDate: defaultFilters.fromDate),
        1,
      ),
      1,
    );
    expect(
      activeFilterCount(
        ExpenseFilters(
          categoryId: 'cat-food',
          budgetId: 'budget-1',
          fromDate: defaultFilters.fromDate,
          toDate: DateTime.now(),
        ),
        1,
      ),
      3,
    );
  });
}
