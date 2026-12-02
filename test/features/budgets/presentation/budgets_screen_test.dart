import 'package:budgetious/app/theme.dart';
import 'package:budgetious/core/domain/category.dart';
import 'package:budgetious/features/budgets/presentation/budgets_screen.dart';
import 'package:budgetious/features/budgets/presentation/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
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

  Widget wrap() {
    return ProviderScope(
      overrides: [
        budgetSummariesProvider.overrideWith((ref) => const []),
        categoryListProvider.overrideWith((ref) => categories),
      ],
      child: MaterialApp(theme: AppTheme.light, home: const BudgetsScreen()),
    );
  }

  testWidgets('top-of-page "Add budget" button opens the budget form', (
    tester,
  ) async {
    await tester.pumpWidget(wrap());
    await tester.pumpAndSettle();

    expect(find.byType(FloatingActionButton), findsNothing);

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
}
