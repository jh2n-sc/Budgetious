import 'package:budgetious/app/theme.dart';
import 'package:budgetious/core/domain/category.dart';
import 'package:budgetious/core/widgets/app_card.dart';
import 'package:budgetious/features/budgets/domain/budget.dart';
import 'package:budgetious/features/budgets/presentation/widgets/budget_form.dart';
import 'package:budgetious/features/expenses/presentation/widgets/expense_form.dart';
import 'package:budgetious/features/savings/domain/savings_pot.dart';
import 'package:budgetious/features/savings/presentation/widgets/move_leftover_sheet.dart';
import 'package:budgetious/features/savings/presentation/widgets/savings_pot_form.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Modal-sheet forms must render borderless: the sheet already provides the
/// `SafeArea` + `Padding` + `SingleChildScrollView`, so a nested `AppCard`
/// would draw a second, ugly border inside the sheet.
void main() {
  final timestamp = DateTime(2026, 1, 1);
  final categories = [
    Category(
      id: 'cat-food',
      name: 'Food',
      colorValue: 0xFF2A6E47,
      createdAt: timestamp,
      updatedAt: timestamp,
      icon: 'groceries',
    ),
  ];
  final pots = [
    SavingsPot(
      id: 'savings-1',
      name: 'Vacation',
      amount: 100,
      createdAt: timestamp,
      updatedAt: timestamp,
    ),
  ];

  Future<void> pumpSheet(WidgetTester tester, Widget child) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: SingleChildScrollView(child: child),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('ExpenseForm renders without an AppCard wrapper', (tester) async {
    await pumpSheet(
      tester,
      ExpenseForm(
        categories: categories,
        onSubmit: (_, __) {},
        onCancel: () {},
      ),
    );

    expect(find.byType(ExpenseForm), findsOneWidget);
    expect(find.text('New expense'), findsOneWidget);
    expect(find.byType(AppCard), findsNothing);
  });

  testWidgets('BudgetForm renders without an AppCard wrapper', (tester) async {
    await pumpSheet(
      tester,
      BudgetForm(
        categories: categories,
        onSubmit: (_) {},
        onCancel: () {},
      ),
    );

    expect(find.byType(BudgetForm), findsOneWidget);
    expect(find.text('New budget'), findsOneWidget);
    expect(find.byType(AppCard), findsNothing);
  });

  testWidgets('SavingsPotForm renders without an AppCard wrapper', (
    tester,
  ) async {
    await pumpSheet(
      tester,
      SavingsPotForm(
        onSubmit: (_, __, ___, ____) {},
        onCancel: () {},
      ),
    );

    expect(find.byType(SavingsPotForm), findsOneWidget);
    expect(find.text('New savings pot'), findsOneWidget);
    expect(find.byType(AppCard), findsNothing);
  });

  testWidgets('MoveLeftoverSheet renders without an AppCard wrapper', (
    tester,
  ) async {
    await pumpSheet(
      tester,
      MoveLeftoverSheet(
        available: 100,
        pots: pots,
        budgets: const <Budget>[],
      ),
    );

    expect(find.byType(MoveLeftoverSheet), findsOneWidget);
    expect(find.text('Move leftover'), findsWidgets);
    expect(find.byType(AppCard), findsNothing);
  });
}
