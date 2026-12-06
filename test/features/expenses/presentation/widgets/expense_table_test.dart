import 'package:budgetious/app/theme.dart';
import 'package:budgetious/core/domain/category.dart';
import 'package:budgetious/features/expenses/domain/expense.dart';
import 'package:budgetious/features/expenses/presentation/providers.dart';
import 'package:budgetious/features/expenses/presentation/widgets/expense_table.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final spentAt = DateTime.utc(2026, 3, 15);

  final category = Category(
    id: 'cat-food',
    name: 'Groceries',
    icon: 'groceries',
    colorValue: 0xFF4CAF50,
    createdAt: spentAt,
    updatedAt: spentAt,
  );

  Expense buildExpense(String id, double amount) => Expense(
        id: id,
        categoryId: category.id,
        amount: amount,
        title: 'Expense $id',
        spentAt: spentAt,
        createdAt: spentAt,
        updatedAt: spentAt,
      );

  final expenses = [buildExpense('1', 10), buildExpense('2', 20)];

  Future<void> pumpTable(WidgetTester tester, {required double width}) async {
    tester.view.physicalSize = Size(width, 420);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          expenseCategoriesProvider.overrideWith((ref) async => [category]),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: ExpenseTable(
              expenses: expenses,
              categoryLabels: {category.id: category.name},
              onRowDelete: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  SingleChildScrollView horizontalScroller(WidgetTester tester) {
    return tester
        .widgetList<SingleChildScrollView>(find.byType(SingleChildScrollView))
        .firstWhere(
          (scrollView) => scrollView.scrollDirection == Axis.horizontal,
        );
  }

  Scrollbar horizontalScrollbar(WidgetTester tester) {
    final controller = horizontalScroller(tester).controller;
    return tester
        .widgetList<Scrollbar>(find.byType(Scrollbar))
        .firstWhere((scrollbar) => scrollbar.controller == controller);
  }

  testWidgets('shows the horizontal scrollbar thumb when the table overflows', (
    tester,
  ) async {
    // 760px is narrower than the table's 840px minimum, so it must cue the
    // horizontal scroll instead of hiding the extra columns.
    await pumpTable(tester, width: 760);

    expect(
      horizontalScroller(tester).controller!.position.maxScrollExtent,
      greaterThan(0),
    );
    expect(horizontalScrollbar(tester).thumbVisibility, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('hides the horizontal scrollbar thumb when nothing is clipped', (
    tester,
  ) async {
    await pumpTable(tester, width: 1000);

    expect(horizontalScroller(tester).controller!.position.maxScrollExtent, 0);
    expect(horizontalScrollbar(tester).thumbVisibility, isFalse);
    expect(tester.takeException(), isNull);
  });
}
