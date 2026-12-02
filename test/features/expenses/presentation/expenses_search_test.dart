import 'package:budgetious/core/domain/category.dart';
import 'package:budgetious/features/expenses/domain/expense.dart';
import 'package:budgetious/features/expenses/domain/expense_filters.dart';
import 'package:budgetious/features/expenses/presentation/expenses_screen.dart';
import 'package:budgetious/features/expenses/presentation/providers.dart';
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

  final expenses = [
    Expense(
      id: 'exp-1',
      categoryId: 'cat-food',
      amount: 12.5,
      note: 'Morning coffee',
      spentAt: now,
      createdAt: now,
      updatedAt: now,
    ),
    Expense(
      id: 'exp-2',
      categoryId: 'cat-transit',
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
        expenseBudgetLabelsProvider.overrideWith((ref) async => const {}),
        expenseFiltersProvider.overrideWith((ref) => const ExpenseFilters()),
      ],
      child: const MaterialApp(home: ExpensesScreen()),
    );
  }

  testWidgets(
    'search filters expenses by note and category and clears cleanly',
    (tester) async {
      await tester.pumpWidget(buildSubject());
      await tester.pumpAndSettle();

      expect(find.text('Morning coffee'), findsOneWidget);
      expect(find.text('Subway pass'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'coffee');
      await tester.pumpAndSettle();

      expect(find.text('Morning coffee'), findsOneWidget);
      expect(find.text('Subway pass'), findsNothing);

      await tester.enterText(find.byType(TextField), 'transit');
      await tester.pumpAndSettle();

      expect(find.text('Morning coffee'), findsNothing);
      expect(find.text('Subway pass'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'nonexistent');
      await tester.pumpAndSettle();

      expect(find.text('No matching expenses'), findsOneWidget);

      await tester.tap(find.byTooltip('Clear search'));
      await tester.pumpAndSettle();

      expect(find.text('Morning coffee'), findsOneWidget);
      expect(find.text('Subway pass'), findsOneWidget);
    },
  );

  testWidgets('active filters show a removable chip that clears them', (
    tester,
  ) async {
    await tester.pumpWidget(buildSubject());
    await tester.pumpAndSettle();

    // No chips before filtering.
    expect(find.byType(InputChip), findsNothing);

    await tester.tap(find.byTooltip('Filter expenses'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('All categories'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Groceries').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();

    expect(find.text('Subway pass'), findsNothing);
    expect(find.widgetWithText(InputChip, 'Groceries'), findsOneWidget);

    // Remove the chip by tapping its delete icon.
    await tester.tap(
      find.descendant(
        of: find.widgetWithText(InputChip, 'Groceries'),
        matching: find.byIcon(Icons.close),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(InputChip), findsNothing);
    expect(find.text('Subway pass'), findsOneWidget);
  });

  testWidgets('search field uses a rounded filled outline', (tester) async {
    await tester.pumpWidget(buildSubject());
    await tester.pumpAndSettle();

    final searchField = tester.widget<TextField>(find.byType(TextField));
    final decoration = searchField.decoration;

    expect(decoration, isNotNull);
    expect(decoration!.filled, isTrue);

    final border = decoration.border;
    expect(border, isA<OutlineInputBorder>());
    expect(
      (border! as OutlineInputBorder).borderRadius,
      BorderRadius.circular(16),
    );
  });
}
