import 'package:budgetious/app/theme.dart';
import 'package:budgetious/core/domain/category.dart';
import 'package:budgetious/core/domain/month_bounds.dart';
import 'package:budgetious/core/platform/app_layout_mode.dart';
import 'package:budgetious/core/widgets/desktop/desktop_page_header.dart';
import 'package:budgetious/features/expenses/data/expense_repository.dart';
import 'package:budgetious/features/expenses/domain/expense.dart';
import 'package:budgetious/features/expenses/domain/expense_filters.dart';
import 'package:budgetious/features/expenses/presentation/desktop_expenses_screen.dart';
import 'package:budgetious/features/expenses/presentation/expenses_screen.dart';
import 'package:budgetious/features/expenses/presentation/desktop_expense_column_widths.dart';
import 'package:budgetious/features/expenses/presentation/providers.dart';
import 'package:budgetious/features/expenses/presentation/widgets/desktop_expense_table.dart';
import 'package:budgetious/features/expenses/presentation/widgets/expense_form.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A repository fake so delete/save never touch the real CSV files.
class _MockExpenseRepository extends Mock implements ExpenseRepository {}

void main() {
  setUp(() {
    // Column widths persist through shared_preferences.
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  final now = DateTime.now();
  // Stay inside the current budget month so the default filters keep every
  // fixture row visible.
  final monthStart = MonthBounds.monthStart(now, 1);

  final categories = [
    Category(
      id: 'cat-food',
      name: 'Groceries',
      icon: 'shopping_cart',
      colorValue: 0xFF4CAF50,
      createdAt: now,
      updatedAt: now,
    ),
    Category(
      id: 'cat-transit',
      name: 'Transit',
      icon: 'directions_bus',
      colorValue: 0xFF2196F3,
      createdAt: now,
      updatedAt: now,
    ),
  ];

  const budgetLabels = <String, String>{'budget-1': 'Monthly'};

  Expense expense({
    required String id,
    required String categoryId,
    required double amount,
    required String title,
    required DateTime spentAt,
    String? budgetId,
  }) {
    return Expense(
      id: id,
      categoryId: categoryId,
      budgetId: budgetId,
      amount: amount,
      title: title,
      note: 'Note $id',
      spentAt: spentAt,
      createdAt: spentAt,
      updatedAt: spentAt,
    );
  }

  final rent = expense(
    id: 'exp-rent',
    categoryId: 'cat-food',
    amount: 1200,
    title: 'Rent',
    spentAt: monthStart.add(const Duration(days: 3)),
    budgetId: 'budget-1',
  );
  final coffee = expense(
    id: 'exp-coffee',
    categoryId: 'cat-food',
    amount: 12.5,
    title: 'Coffee',
    spentAt: monthStart.add(const Duration(days: 2)),
  );
  final bus = expense(
    id: 'exp-bus',
    categoryId: 'cat-transit',
    amount: 45,
    title: 'Bus pass',
    spentAt: monthStart.add(const Duration(days: 1)),
    budgetId: 'budget-1',
  );
  final book = expense(
    id: 'exp-book',
    categoryId: 'cat-transit',
    amount: 8,
    title: 'Book',
    spentAt: monthStart,
  );

  final expenses = [coffee, bus, rent, book];

  Future<_MockExpenseRepository> pumpDesktop(
    WidgetTester tester, {
    List<Expense>? items,
    ExpenseFilters? filters,
    Size size = const Size(1280, 800),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final repository = _MockExpenseRepository();
    when(() => repository.deleteExpense(any())).thenAnswer((_) async {});

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appLayoutModeProvider.overrideWithValue(AppLayoutMode.desktop),
          expenseListProvider.overrideWith((ref) async => items ?? expenses),
          expenseCategoriesProvider.overrideWith((ref) async => categories),
          expenseBudgetLabelsProvider.overrideWith(
            (ref) async => budgetLabels,
          ),
          expenseFiltersProvider.overrideWith(
            (ref) => filters ?? ExpenseFilters(fromDate: monthStart),
          ),
          expenseControllerProvider.overrideWith(
            (ref) => ExpenseController(
              repository: repository,
              onChanged: () {},
            ),
          ),
        ],
        child: MaterialApp(theme: AppTheme.light, home: const ExpensesScreen()),
      ),
    );
    await tester.pumpAndSettle();
    return repository;
  }

  ProviderContainer containerOf(WidgetTester tester) {
    return ProviderScope.containerOf(
      tester.element(find.byType(DesktopExpensesScreen)),
    );
  }

  /// The expense row ids, ordered top to bottom as rendered.
  List<String> renderedOrder(WidgetTester tester) {
    final ids = [for (final item in expenses) item.id];
    final entries = <MapEntry<String, double>>[
      for (final id in ids)
        MapEntry(
          id,
          tester.getTopLeft(find.byKey(ValueKey('expense-row-$id'))).dy,
        ),
    ]..sort((a, b) => a.value.compareTo(b.value));
    return [for (final entry in entries) entry.key];
  }

  /// The sort arrow shown on [column], or null when it is not the sort target.
  IconData? sortIcon(WidgetTester tester, String column) {
    final icons = find.descendant(
      of: find.byKey(ValueKey('expense-column-$column')),
      matching: find.byType(Icon),
    );
    if (icons.evaluate().isEmpty) {
      return null;
    }
    return tester.widget<Icon>(icons.first).icon;
  }

  /// The rendered width of [column]: its resize handle sits on the column's
  /// right border, so the gap between two handles is the column width.
  double columnWidth(WidgetTester tester, DesktopExpenseColumn column) {
    final index = DesktopExpenseColumn.values.indexOf(column);
    final right = tester
        .getTopRight(
          find.byKey(ValueKey('expense-column-resize-${column.name}')),
        )
        .dx;
    if (index == 0) {
      return right - tester.getTopLeft(find.byType(DesktopExpenseTable)).dx;
    }
    final previous = DesktopExpenseColumn.values[index - 1];
    final left = tester
        .getTopRight(
          find.byKey(ValueKey('expense-column-resize-${previous.name}')),
        )
        .dx;
    return right - left;
  }

  Future<void> tapColumn(WidgetTester tester, String column) async {
    await tester.tap(find.byKey(ValueKey('expense-column-$column')));
    await tester.pumpAndSettle();
  }

  testWidgets('renders the desktop web toolbar and data table', (tester) async {
    await pumpDesktop(tester);

    // The gate routes desktop to the web-app workspace, not the mobile screen.
    expect(find.byType(DesktopExpensesScreen), findsOneWidget);
    expect(find.byType(DesktopPageHeader), findsOneWidget);
    expect(find.text('Expenses'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('desktop-expenses-search')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('desktop-expenses-category-filter')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('desktop-expenses-budget-filter')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('desktop-expenses-from-date')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('desktop-expenses-to-date')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('desktop-expenses-summary-pill')),
      findsOneWidget,
    );
    expect(find.text('4 expenses'), findsOneWidget);
    expect(find.byType(DesktopExpenseTable), findsOneWidget);
    expect(find.byType(DataTable), findsNothing);

    // No mobile chrome: no AppBar, FAB or swipe-to-dismiss rows.
    expect(find.byType(AppBar), findsNothing);
    expect(find.byType(FloatingActionButton), findsNothing);
    expect(find.byType(Dismissible), findsNothing);

    // The sticky header stays above the scrollable body.
    expect(find.byKey(const ValueKey('expense-column-amount')), findsOneWidget);
    expect(find.byKey(const ValueKey('expense-row-exp-rent')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('expense-column-resize-title')),
      findsOneWidget,
    );
  });

  testWidgets('sorts by amount ascending then descending', (tester) async {
    await pumpDesktop(tester);

    await tapColumn(tester, 'amount');
    expect(
      renderedOrder(tester),
      ['exp-book', 'exp-coffee', 'exp-bus', 'exp-rent'],
    );
    expect(sortIcon(tester, 'amount'), Icons.arrow_upward);
    expect(sortIcon(tester, 'title'), isNull);

    await tapColumn(tester, 'amount');
    expect(
      renderedOrder(tester),
      ['exp-rent', 'exp-bus', 'exp-coffee', 'exp-book'],
    );
    expect(sortIcon(tester, 'amount'), Icons.arrow_downward);
  });

  testWidgets('sorts by title ascending then descending', (tester) async {
    await pumpDesktop(tester);

    await tapColumn(tester, 'title');
    expect(
      renderedOrder(tester),
      ['exp-book', 'exp-bus', 'exp-coffee', 'exp-rent'],
    );

    await tapColumn(tester, 'title');
    expect(
      renderedOrder(tester),
      ['exp-rent', 'exp-coffee', 'exp-bus', 'exp-book'],
    );
  });

  testWidgets('sorts by date newest first by default and toggles', (
    tester,
  ) async {
    await pumpDesktop(tester);

    expect(
      renderedOrder(tester),
      ['exp-rent', 'exp-coffee', 'exp-bus', 'exp-book'],
    );
    expect(sortIcon(tester, 'date'), Icons.arrow_downward);

    await tapColumn(tester, 'date');
    expect(
      renderedOrder(tester),
      ['exp-book', 'exp-bus', 'exp-coffee', 'exp-rent'],
    );

    await tapColumn(tester, 'date');
    expect(
      renderedOrder(tester),
      ['exp-rent', 'exp-coffee', 'exp-bus', 'exp-book'],
    );
  });

  testWidgets('inline search filters rows and updates the filters provider', (
    tester,
  ) async {
    await pumpDesktop(tester);

    await tester.enterText(
      find.byKey(const ValueKey('desktop-expenses-search')),
      'coffee',
    );
    await tester.pumpAndSettle();

    expect(
        containerOf(tester).read(expenseFiltersProvider).searchQuery, 'coffee');
    expect(
        find.byKey(const ValueKey('expense-row-exp-coffee')), findsOneWidget);
    expect(find.byKey(const ValueKey('expense-row-exp-rent')), findsNothing);
    expect(find.text('1 expenses'), findsOneWidget);
  });

  testWidgets('category filter narrows rows and reset restores defaults', (
    tester,
  ) async {
    await pumpDesktop(tester);

    await tester.tap(
      find.byKey(const ValueKey('desktop-expenses-category-filter')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Groceries').last);
    await tester.pumpAndSettle();

    expect(containerOf(tester).read(expenseFiltersProvider).categoryId,
        'cat-food');
    expect(find.byKey(const ValueKey('expense-row-exp-rent')), findsOneWidget);
    expect(
        find.byKey(const ValueKey('expense-row-exp-coffee')), findsOneWidget);
    expect(find.byKey(const ValueKey('expense-row-exp-bus')), findsNothing);
    expect(find.byKey(const ValueKey('expense-row-exp-book')), findsNothing);

    expect(
      find.byKey(const ValueKey('desktop-expenses-reset-filters')),
      findsOneWidget,
    );
    await tester.tap(
      find.byKey(const ValueKey('desktop-expenses-reset-filters')),
    );
    await tester.pumpAndSettle();

    final filters = containerOf(tester).read(expenseFiltersProvider);
    expect(filters.categoryId, isNull);
    expect(filters.searchQuery, isEmpty);
    expect(find.byKey(const ValueKey('expense-row-exp-bus')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('desktop-expenses-reset-filters')),
      findsNothing,
    );
  });

  testWidgets('Ctrl+F focuses the inline search input', (tester) async {
    await pumpDesktop(tester);

    final searchField = tester.widget<TextField>(
      find.byKey(const ValueKey('desktop-expenses-search')),
    );
    expect(searchField.focusNode?.hasFocus, isFalse);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.control);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.control);
    await tester.pumpAndSettle();

    expect(searchField.focusNode?.hasFocus, isTrue);
  });

  testWidgets('row edit opens the expense form in a centered dialog', (
    tester,
  ) async {
    await pumpDesktop(tester);

    await tester.tap(find.byTooltip('Edit expense').first);
    await tester.pumpAndSettle();

    expect(find.byType(Dialog), findsOneWidget);
    expect(find.byType(ExpenseForm), findsOneWidget);
  });

  testWidgets('row delete confirms and deletes the expense', (tester) async {
    final repository = await pumpDesktop(tester);

    await tester.tap(find.byTooltip('Delete expense').first);
    await tester.pumpAndSettle();
    expect(find.text('Delete expense?'), findsOneWidget);

    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    verify(() => repository.deleteExpense('exp-rent')).called(1);
  });

  testWidgets('renders the desktop empty state with no expenses', (
    tester,
  ) async {
    await pumpDesktop(tester, items: const []);

    expect(find.text('No expenses yet'), findsOneWidget);
    expect(
      find.textContaining('Ctrl+N'),
      findsOneWidget,
    );
  });

  testWidgets('renders the no-matching empty state when filters hide all', (
    tester,
  ) async {
    await pumpDesktop(tester);

    await tester.enterText(
      find.byKey(const ValueKey('desktop-expenses-search')),
      'zzzz',
    );
    await tester.pumpAndSettle();

    expect(find.text('No matching expenses'), findsOneWidget);
  });

  testWidgets('lays the toolbar out without overflow at the 840px minimum', (
    tester,
  ) async {
    await pumpDesktop(tester, size: const Size(840, 560));

    expect(tester.takeException(), isNull);
    expect(find.byType(DesktopPageHeader), findsOneWidget);
    expect(find.byType(DesktopExpenseTable), findsOneWidget);
  });

  testWidgets('keeps the toolbar and table intact at the 584px side panel', (
    tester,
  ) async {
    await pumpDesktop(tester, size: const Size(584, 600));

    expect(tester.takeException(), isNull);
    expect(containerOf(tester), isNotNull);
    expect(find.byType(DesktopExpenseTable), findsOneWidget);
    expect(
      find.byKey(const ValueKey('desktop-expenses-reset-columns')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('desktop-expenses-summary-pill')),
      findsOneWidget,
    );

    // The Title column starts at the card's left edge instead of being
    // scrolled away by a fixed minimum table width.
    final tableLeft = tester.getTopLeft(find.byType(DesktopExpenseTable)).dx;
    final titleLeft = tester
        .getTopLeft(find.byKey(const ValueKey('expense-column-title')))
        .dx;
    expect(titleLeft - tableLeft, lessThan(1));
  });

  testWidgets('Reset columns restores every resized column width', (
    tester,
  ) async {
    await pumpDesktop(tester, size: const Size(584, 600));

    final widths = containerOf(tester).read(desktopExpenseColumnWidthsProvider);
    expect(widths[DesktopExpenseColumn.title], 220);

    await tester.drag(
      find.byKey(const ValueKey('expense-column-resize-title')),
      const Offset(60, 0),
    );
    await tester.pumpAndSettle();
    final resized = containerOf(tester).read(
      desktopExpenseColumnWidthsProvider,
    );
    expect(resized[DesktopExpenseColumn.title], greaterThan(220));
    expect(
      columnWidth(tester, DesktopExpenseColumn.title),
      closeTo(resized[DesktopExpenseColumn.title]!, 0.5),
    );

    await tester.tap(
      find.byKey(const ValueKey('desktop-expenses-reset-columns')),
    );
    await tester.pumpAndSettle();

    final restored = containerOf(tester).read(
      desktopExpenseColumnWidthsProvider,
    );
    expect(restored, defaultDesktopExpenseColumnWidths());
  });
}
