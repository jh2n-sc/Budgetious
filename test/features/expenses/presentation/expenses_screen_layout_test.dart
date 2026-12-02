import 'package:budgetious/app/theme.dart';
import 'package:budgetious/core/domain/category.dart';
import 'package:budgetious/core/widgets/app_card.dart';
import 'package:budgetious/features/expenses/domain/expense.dart';
import 'package:budgetious/features/expenses/domain/expense_filters.dart';
import 'package:budgetious/features/expenses/presentation/expenses_screen.dart';
import 'package:budgetious/features/expenses/presentation/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime.utc(2026, 3, 15);

  final category = Category(
    id: 'cat-food',
    name: 'Groceries',
    icon: 'shopping_cart',
    colorValue: 0xFF4CAF50,
    createdAt: now,
    updatedAt: now,
  );

  Expense buildExpense(String id, double amount) => Expense(
        id: id,
        categoryId: category.id,
        amount: amount,
        note: 'Note $id',
        spentAt: now,
        createdAt: now,
        updatedAt: now,
      );

  // Two expenses so the total ($12.50) differs from every row amount.
  final expenses = [buildExpense('exp-1', 10), buildExpense('exp-2', 2.5)];

  Future<void> pumpScreen(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          expenseListProvider.overrideWith((ref) async => expenses),
          expenseCategoriesProvider.overrideWith((ref) async => [category]),
          expenseBudgetLabelsProvider.overrideWith((ref) async => const {}),
          expenseFiltersProvider.overrideWith((ref) => const ExpenseFilters()),
        ],
        child: MaterialApp(theme: AppTheme.light, home: const ExpensesScreen()),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('total amount lines up with the row amount column', (
    tester,
  ) async {
    await pumpScreen(tester);

    final totalAmount = tester.getRect(find.text(r'$12.50'));
    final rowAmount = tester.getRect(find.text(r'$10.00'));

    expect(totalAmount.right, closeTo(rowAmount.right, 0.5));
  });

  testWidgets('total label lines up with the row titles', (tester) async {
    await pumpScreen(tester);

    final totalLabel = tester.getRect(find.text('Total'));
    final rowTitle = tester.getRect(find.text('Note exp-1').first);

    expect(totalLabel.left, closeTo(rowTitle.left, 0.5));
  });

  testWidgets('total badge shares the row avatar slot', (tester) async {
    await pumpScreen(tester);

    final totalIcon = tester.getRect(find.byIcon(Icons.receipt_long_outlined));
    final rowAvatar = tester.getRect(find.byType(CircleAvatar).first);

    expect(rowAvatar.width, 40);
    expect(rowAvatar.height, 40);
    expect(totalIcon.width, rowAvatar.width);
    expect(totalIcon.height, rowAvatar.height);
    expect(totalIcon.center.dx, closeTo(rowAvatar.center.dx, 0.5));
  });

  testWidgets('total card keeps an 8pt gap to the first row card', (
    tester,
  ) async {
    await pumpScreen(tester);

    final cards = find.byType(AppCard);
    final totalCard = tester.getRect(cards.at(0));
    final firstRowCard = tester.getRect(cards.at(1));

    expect(firstRowCard.top - totalCard.bottom, closeTo(8, 0.5));
    expect(totalCard.left, closeTo(firstRowCard.left, 0.5));
    expect(totalCard.right, closeTo(firstRowCard.right, 0.5));
  });
}
