import 'package:budgetious/core/domain/category.dart';
import 'package:budgetious/features/expenses/domain/expense.dart';
import 'package:budgetious/features/expenses/presentation/providers.dart';
import 'package:budgetious/features/expenses/presentation/widgets/desktop_expense_table.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'B5: DesktopExpenseTable virtualizes action buttons instead of building every row',
    (tester) async {
      final now = DateTime.utc(2026, 3, 15);
      final category = Category(
        id: 'cat-1',
        name: 'Groceries',
        colorValue: 0xFF2A6E47,
        createdAt: now,
        updatedAt: now,
        icon: 'groceries',
      );
      final expenses = List.generate(
        200,
        (i) => Expense(
          id: 'exp-$i',
          categoryId: category.id,
          amount: 10.0 + i,
          title: 'Expense #$i',
          note: 'Note #$i',
          spentAt: now.subtract(Duration(hours: i)),
          createdAt: now,
          updatedAt: now,
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            expenseCategoriesProvider.overrideWith((ref) => [category]),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 1100,
                height: 500,
                child: DesktopExpenseTable(
                  expenses: expenses,
                  categoryLabels: {category.id: category.name},
                  onRowEdit: (_) {},
                  onRowDelete: (_) {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final editButtons = find.byIcon(Icons.edit_outlined).evaluate().length;
      final deleteButtons = find.byIcon(Icons.delete_outline).evaluate().length;

      expect(
        editButtons,
        lessThan(40),
        reason:
            '200 rows in a 500px viewport must be virtualized, not eagerly built',
      );
      expect(
        deleteButtons,
        lessThan(40),
        reason:
            '200 rows in a 500px viewport must be virtualized, not eagerly built',
      );
    },
  );
}
