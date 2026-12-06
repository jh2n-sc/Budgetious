import 'package:budgetious/app/theme.dart';
import 'package:budgetious/core/csv/csv_store.dart';
import 'package:budgetious/core/domain/category.dart';
import 'package:budgetious/core/storage/storage_paths.dart';
import 'package:budgetious/features/expenses/data/expense_repository.dart';
import 'package:budgetious/features/expenses/domain/expense.dart';
import 'package:budgetious/features/expenses/domain/expense_filters.dart';
import 'package:budgetious/features/expenses/presentation/expenses_screen.dart';
import 'package:budgetious/features/expenses/presentation/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _InMemoryExpenseRepository extends ExpenseRepository {
  _InMemoryExpenseRepository(this._expenses)
      : super(csvStore: CsvStore(), storagePaths: StoragePaths());

  final List<Expense> _expenses;
  final List<String> deletedIds = [];

  @override
  Future<List<Expense>> fetchExpenses() async => [..._expenses];

  @override
  Future<void> deleteExpense(String id) async {
    deletedIds.add(id);
    _expenses.removeWhere((expense) => expense.id == id);
  }
}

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

  late _InMemoryExpenseRepository repository;

  setUp(() {
    repository = _InMemoryExpenseRepository([
      Expense(
        id: 'exp-1',
        categoryId: category.id,
        amount: 10,
        title: 'Coffee',
        spentAt: now,
        createdAt: now,
        updatedAt: now,
      ),
      Expense(
        id: 'exp-2',
        categoryId: category.id,
        amount: 2.5,
        title: 'Bagel',
        spentAt: now,
        createdAt: now,
        updatedAt: now,
      ),
    ]);
  });

  Future<void> pumpScreen(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          expenseRepositoryProvider.overrideWith((ref) => repository),
          expenseCategoriesProvider.overrideWith((ref) async => [category]),
          expenseBudgetLabelsProvider.overrideWith((ref) async => const {}),
          expenseFiltersProvider.overrideWith((ref) => const ExpenseFilters()),
        ],
        child: MaterialApp(theme: AppTheme.light, home: const ExpensesScreen()),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> swipe(WidgetTester tester, String expenseId) async {
    await tester.drag(
      find.byKey(ValueKey('expense-$expenseId')),
      const Offset(-600, 0),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('swiping asks for confirmation once and deletes on confirm', (
    tester,
  ) async {
    await pumpScreen(tester);

    await swipe(tester, 'exp-1');
    expect(find.text('Delete expense?'), findsOneWidget);

    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    // A second prompt would still be open here.
    expect(find.text('Delete expense?'), findsNothing);
    expect(find.text('Coffee'), findsNothing);
    expect(find.text('Bagel'), findsOneWidget);
    expect(repository.deletedIds, ['exp-1']);
  });

  testWidgets('swiping and cancelling keeps the expense', (tester) async {
    await pumpScreen(tester);

    await swipe(tester, 'exp-1');
    expect(find.text('Delete expense?'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(find.text('Delete expense?'), findsNothing);
    expect(find.text('Coffee'), findsOneWidget);
    expect(repository.deletedIds, isEmpty);
  });

  testWidgets('the row trash icon asks for confirmation once and deletes', (
    tester,
  ) async {
    await pumpScreen(tester);

    await tester.tap(find.byTooltip('Delete expense').first);
    await tester.pumpAndSettle();

    expect(find.text('Delete expense?'), findsOneWidget);

    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    expect(find.text('Delete expense?'), findsNothing);
    expect(find.text('Coffee'), findsNothing);
    expect(repository.deletedIds, ['exp-1']);
  });
}
