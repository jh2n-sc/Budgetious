import 'package:budgetious/core/widgets/currency_text.dart';
import 'package:budgetious/features/expenses/domain/expense.dart';
import 'package:budgetious/features/expenses/presentation/widgets/expense_list_item.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final spentAt = DateTime.utc(2026, 3, 15);

  Expense buildExpense({String? note, String? budgetId}) {
    return Expense(
      id: 'exp-1',
      budgetId: budgetId,
      categoryId: 'cat-1',
      amount: 24.5,
      note: note,
      spentAt: spentAt,
      createdAt: spentAt,
      updatedAt: spentAt,
    );
  }

  Future<void> pumpItem(
    WidgetTester tester, {
    String? note,
    String? budgetLabel,
    VoidCallback? onTap,
    VoidCallback? onDelete,
  }) {
    return tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ExpenseListItem(
            expense: buildExpense(note: note),
            categoryLabel: 'Groceries',
            budgetLabel: budgetLabel,
            onTap: onTap,
            onDelete: onDelete,
          ),
        ),
      ),
    );
  }

  testWidgets('renders category, amount and date', (tester) async {
    await pumpItem(tester);

    expect(find.text('Groceries'), findsWidgets);
    expect(find.byType(CurrencyText), findsOneWidget);
    expect(find.text(r'$24.50'), findsOneWidget);
    expect(find.textContaining('Mar 15, 2026'), findsOneWidget);
  });

  testWidgets('shows note and budget in the subtitle', (tester) async {
    await pumpItem(tester, note: 'Weekly shop', budgetLabel: 'Food budget');

    expect(find.textContaining('Weekly shop'), findsOneWidget);
    expect(find.textContaining('Food budget'), findsOneWidget);
  });

  testWidgets('hides delete action when onDelete is null', (tester) async {
    await pumpItem(tester);

    expect(find.byIcon(Icons.delete_outline), findsNothing);
  });

  testWidgets('calls onDelete when the delete action is tapped', (
    tester,
  ) async {
    var deleted = false;
    await pumpItem(tester, onDelete: () => deleted = true);

    await tester.tap(find.byIcon(Icons.delete_outline));
    await tester.pump();

    expect(deleted, isTrue);
  });

  testWidgets('calls onTap when the row is tapped', (tester) async {
    var tapped = false;
    await pumpItem(tester, onTap: () => tapped = true);

    await tester.tap(find.byType(ExpenseListItem));
    await tester.pump();

    expect(tapped, isTrue);
  });
}
