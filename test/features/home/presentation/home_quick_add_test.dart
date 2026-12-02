import 'package:budgetious/app/theme.dart';
import 'package:budgetious/core/csv/csv_store.dart';
import 'package:budgetious/core/domain/category.dart';
import 'package:budgetious/core/storage/storage_paths.dart';
import 'package:budgetious/features/budgets/domain/budget.dart';
import 'package:budgetious/features/budgets/presentation/providers.dart';
import 'package:budgetious/features/expenses/data/expense_repository.dart';
import 'package:budgetious/features/expenses/domain/expense.dart';
import 'package:budgetious/features/expenses/presentation/providers.dart';
import 'package:budgetious/features/expenses/presentation/widgets/expense_form.dart';
import 'package:budgetious/features/home/presentation/home_dashboard_screen.dart';
import 'package:budgetious/features/home/presentation/providers.dart';
import 'package:budgetious/features/savings/domain/savings_pot.dart';
import 'package:budgetious/features/savings/presentation/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockSavingsController extends Mock implements SavingsController {}

class _FakeExpenseRepository extends ExpenseRepository {
  _FakeExpenseRepository()
      : super(csvStore: CsvStore(), storagePaths: StoragePaths());

  final List<Expense> saved = [];

  @override
  Future<List<Expense>> fetchExpenses() async => List.unmodifiable(saved);

  @override
  Future<void> saveExpense(Expense expense) async {
    saved.add(expense);
  }
}

void main() {
  final timestamp = DateTime.utc(2026, 1, 1);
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

  testWidgets('home FAB opens the expense form with sensible defaults', (
    tester,
  ) async {
    final repository = _FakeExpenseRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          budgetListProvider.overrideWith((ref) => const []),
          expenseListProvider.overrideWith((ref) => const <Expense>[]),
          categoryListProvider.overrideWith((ref) => categories),
          expenseCategoriesProvider.overrideWith((ref) => categories),
          expenseBudgetLabelsProvider.overrideWith(
            (ref) => const <String, String>{},
          ),
          savingsPotsProvider.overrideWith((ref) => const <SavingsPot>[]),
          expenseRepositoryProvider.overrideWithValue(repository),
          homeNowProvider.overrideWithValue(DateTime(2026, 3, 15)),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const HomeDashboardScreen(),
        ),
      ),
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
        matching: find.text('Add expense'),
      ),
      findsNothing,
    );

    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();

    expect(find.byType(ExpenseForm), findsOneWidget);
    expect(find.text('New expense'), findsOneWidget);
    expect(find.text('Food'), findsWidgets);

    await tester.enterText(find.widgetWithText(TextField, 'Amount'), '12.50');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(repository.saved, hasLength(1));
    expect(repository.saved.single.categoryId, 'cat-food');
    expect(repository.saved.single.amount, 12.5);
    expect(find.byType(ExpenseForm), findsNothing);
  });

  testWidgets(
      'home FAB swaps the budget dropdown for savings pots when "Use savings" is checked',
      (tester) async {
    final repository = _FakeExpenseRepository();
    final savingsController = _MockSavingsController();
    when(
      () => savingsController.withdraw(
        any(),
        any(),
        note: any(named: 'note'),
      ),
    ).thenAnswer((_) async {});

    final budgets = [
      Budget(
        id: 'budget-groceries',
        name: 'Monthly groceries',
        categoryId: 'cat-food',
        amount: 500,
        periodStart: DateTime(2026, 3, 1),
        periodEnd: DateTime(2026, 3, 31),
        createdAt: timestamp,
        updatedAt: timestamp,
      ),
    ];
    final pots = [
      SavingsPot(
        id: 'pot-1',
        name: 'Emergency',
        amount: 200,
        createdAt: timestamp,
        updatedAt: timestamp,
      ),
    ];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          budgetListProvider.overrideWith((ref) => budgets),
          expenseListProvider.overrideWith((ref) => const <Expense>[]),
          categoryListProvider.overrideWith((ref) => categories),
          expenseCategoriesProvider.overrideWith((ref) => categories),
          expenseBudgetLabelsProvider.overrideWith(
            (ref) => const {'budget-groceries': 'Monthly groceries'},
          ),
          savingsPotsProvider.overrideWith((ref) => pots),
          savingsControllerProvider.overrideWithValue(savingsController),
          expenseRepositoryProvider.overrideWithValue(repository),
          homeNowProvider.overrideWithValue(DateTime(2026, 3, 15)),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const HomeDashboardScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();

    expect(find.byType(ExpenseForm), findsOneWidget);
    expect(find.text('Category'), findsOneWidget);
    expect(find.text('Budget (optional)'), findsOneWidget);
    expect(find.text('Use savings'), findsOneWidget);

    // Pay from the savings pot instead of a budget.
    await tester.tap(find.text('Use savings'));
    await tester.pumpAndSettle();

    // The budget dropdown becomes the savings pot dropdown.
    expect(find.text('Budget (optional)'), findsNothing);
    expect(find.text('Savings pot'), findsOneWidget);
    expect(find.text('Emergency (200.00)'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, 'Amount'), '45.00');
    await tester.drag(
        find.byType(SingleChildScrollView), const Offset(0, -300));
    await tester.pumpAndSettle();
    final saveButton = find.widgetWithText(FilledButton, 'Save');
    await tester.ensureVisible(saveButton);
    await tester.pumpAndSettle();
    await tester.tap(saveButton);
    await tester.pumpAndSettle();

    expect(repository.saved, hasLength(1));
    expect(repository.saved.single.budgetId, isNull);
    expect(repository.saved.single.categoryId, 'cat-food');
    expect(repository.saved.single.amount, 45.0);
    verify(
      () => savingsController.withdraw('pot-1', 45.0, note: 'Expense'),
    ).called(1);
  });
}
