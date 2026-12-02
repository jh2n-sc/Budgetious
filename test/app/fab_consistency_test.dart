import 'package:budgetious/app/theme.dart';
import 'package:budgetious/core/domain/category.dart';
import 'package:budgetious/features/budgets/presentation/budgets_screen.dart';
import 'package:budgetious/features/budgets/presentation/providers.dart';
import 'package:budgetious/features/expenses/domain/expense.dart';
import 'package:budgetious/features/expenses/presentation/expenses_screen.dart';
import 'package:budgetious/features/expenses/presentation/providers.dart';
import 'package:budgetious/features/home/presentation/home_dashboard_screen.dart';
import 'package:budgetious/features/home/presentation/providers.dart';
import 'package:budgetious/features/savings/domain/savings_pot.dart';
import 'package:budgetious/features/savings/presentation/providers.dart';
import 'package:budgetious/features/savings/presentation/savings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget wrap(Widget child, List<Override> overrides) {
    return ProviderScope(
      overrides: overrides,
      child: MaterialApp(theme: AppTheme.light, home: child),
    );
  }

  testWidgets('budgets has no FAB and an inline "Add budget" button', (
    tester,
  ) async {
    await tester.pumpWidget(
      wrap(const BudgetsScreen(), [
        budgetSummariesProvider.overrideWith((ref) => const []),
        categoryListProvider.overrideWith((ref) => const <Category>[]),
      ]),
    );
    await tester.pumpAndSettle();

    expect(find.byType(FloatingActionButton), findsNothing);
    expect(find.text('Add budget'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.text('Add budget'),
      ),
      findsNothing,
    );
  });

  testWidgets('savings has no FAB and an inline "Add pot" button', (
    tester,
  ) async {
    await tester.pumpWidget(
      wrap(const SavingsScreen(), [
        savingsPotsProvider.overrideWith((ref) => const <SavingsPot>[]),
        availableLeftoverProvider.overrideWith((ref) async => 0),
        budgetListProvider.overrideWith((ref) => const []),
      ]),
    );
    await tester.pumpAndSettle();

    expect(find.byType(FloatingActionButton), findsNothing);
    expect(find.text('Add pot'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.text('Add pot'),
      ),
      findsNothing,
    );
  });

  testWidgets('expenses uses a circular, icon-only + FAB', (tester) async {
    await tester.pumpWidget(
      wrap(const ExpensesScreen(), [
        filteredExpensesProvider.overrideWithValue(
          const AsyncData<List<Expense>>([]),
        ),
        filteredTotalProvider.overrideWithValue(const AsyncData<double>(0)),
        expenseCategoriesProvider.overrideWith((ref) => const <Category>[]),
        expenseBudgetLabelsProvider.overrideWith(
          (ref) => const <String, String>{},
        ),
      ]),
    );
    await tester.pumpAndSettle();

    final fab = tester.widget<FloatingActionButton>(
      find.byType(FloatingActionButton),
    );
    expect(fab.tooltip, 'Add expense');
    expect(fab.shape, const CircleBorder());
    expect(find.byIcon(Icons.add), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(FloatingActionButton),
        matching: find.text('Add expense'),
      ),
      findsNothing,
    );
  });

  testWidgets('home uses a circular, icon-only + FAB', (tester) async {
    await tester.pumpWidget(
      wrap(const HomeDashboardScreen(), [
        budgetListProvider.overrideWith((ref) => const []),
        expenseListProvider.overrideWith((ref) => const <Expense>[]),
        categoryListProvider.overrideWith((ref) => const <Category>[]),
        homeNowProvider.overrideWithValue(DateTime(2026, 3, 15)),
      ]),
    );
    await tester.pumpAndSettle();

    final fab = tester.widget<FloatingActionButton>(
      find.byType(FloatingActionButton),
    );
    expect(fab.tooltip, 'Add expense');
    expect(fab.shape, const CircleBorder());
    expect(
      find.descendant(
        of: find.byType(FloatingActionButton),
        matching: find.byIcon(Icons.add),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byType(FloatingActionButton),
        matching: find.text('Add expense'),
      ),
      findsNothing,
    );
  });
}
