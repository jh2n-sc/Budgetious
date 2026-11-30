import 'package:budgetious/app/theme.dart';
import 'package:budgetious/core/domain/category.dart';
import 'package:budgetious/features/budgets/presentation/budgets_screen.dart';
import 'package:budgetious/features/budgets/presentation/providers.dart';
import 'package:budgetious/features/expenses/domain/expense.dart';
import 'package:budgetious/features/expenses/presentation/expenses_screen.dart';
import 'package:budgetious/features/expenses/presentation/providers.dart';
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

  testWidgets('budgets uses an extended FAB labelled "Add budget"', (
    tester,
  ) async {
    await tester.pumpWidget(
      wrap(
        const BudgetsScreen(),
        [
          budgetSummariesProvider.overrideWith((ref) => const []),
          categoryListProvider.overrideWith((ref) => const <Category>[]),
        ],
      ),
    );
    await tester.pumpAndSettle();

    final fab = tester.widget<FloatingActionButton>(
      find.byType(FloatingActionButton),
    );
    expect(fab.tooltip, 'Add budget');
    expect(
      find.descendant(
        of: find.byType(FloatingActionButton),
        matching: find.text('Add budget'),
      ),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.add), findsWidgets);
  });

  testWidgets('expenses uses an extended FAB labelled "Add expense"', (
    tester,
  ) async {
    await tester.pumpWidget(
      wrap(
        const ExpensesScreen(),
        [
          filteredExpensesProvider.overrideWithValue(
            const AsyncData<List<Expense>>([]),
          ),
          filteredTotalProvider.overrideWithValue(const AsyncData<double>(0)),
          expenseCategoriesProvider.overrideWith((ref) => const <Category>[]),
          expenseBudgetLabelsProvider.overrideWith(
            (ref) => const <String, String>{},
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    final fab = tester.widget<FloatingActionButton>(
      find.byType(FloatingActionButton),
    );
    expect(fab.tooltip, 'Add expense');
    expect(find.text('Add expense'), findsOneWidget);
    expect(find.byIcon(Icons.add), findsOneWidget);
  });
}
