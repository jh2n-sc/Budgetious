import 'dart:convert';

import 'package:budgetious/app/theme.dart';
import 'package:budgetious/core/domain/category.dart';
import 'package:budgetious/features/expenses/domain/expense.dart';
import 'package:budgetious/features/expenses/presentation/desktop_expense_column_widths.dart';
import 'package:budgetious/features/expenses/presentation/providers.dart';
import 'package:budgetious/features/expenses/presentation/widgets/desktop_expense_table.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final now = DateTime(2026, 12, 15);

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

  final categoryLabels = <String, String>{
    'cat-food': 'Groceries',
    'cat-transit': 'Transit',
  };
  const budgetLabels = <String, String>{'budget-1': 'Monthly'};

  Expense expense({
    required String id,
    required String title,
    required double amount,
    required DateTime spentAt,
    String categoryId = 'cat-food',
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
    title: 'Rent',
    amount: 1200,
    spentAt: DateTime(2026, 12, 3),
    budgetId: 'budget-1',
  );
  final coffee = expense(
    id: 'exp-coffee',
    title: 'Coffee',
    amount: 12.5,
    spentAt: DateTime(2026, 12, 2),
  );
  final bus = expense(
    id: 'exp-bus',
    title: 'Bus pass',
    amount: 45,
    spentAt: DateTime(2026, 12, 1),
    categoryId: 'cat-transit',
    budgetId: 'budget-1',
  );
  final book = expense(
    id: 'exp-book',
    title: 'Book',
    amount: 8,
    spentAt: DateTime(2026, 11, 30),
    categoryId: 'cat-transit',
  );

  final expenses = [coffee, bus, rent, book];
  final defaultDateOrder = ['exp-rent', 'exp-coffee', 'exp-bus', 'exp-book'];

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  /// Pumps the table inside a card-sized box of [width] x [height].
  Future<void> pumpTable(
    WidgetTester tester, {
    List<Expense>? items,
    double width = 1280,
    double height = 420,
    bool hasSearchQuery = false,
    bool hasActiveFilters = false,
    ValueChanged<Expense>? onRowTap,
    ValueChanged<Expense>? onRowEdit,
    ValueChanged<Expense>? onRowDelete,
  }) async {
    tester.view.physicalSize = Size(width + 48, height + 48);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          expenseCategoriesProvider.overrideWith((ref) async => categories),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(24),
              child: DesktopExpenseTable(
                expenses: items ?? expenses,
                categoryLabels: categoryLabels,
                budgetLabels: budgetLabels,
                hasSearchQuery: hasSearchQuery,
                hasActiveFilters: hasActiveFilters,
                onRowTap: onRowTap,
                onRowEdit: onRowEdit ?? (_) {},
                onRowDelete: onRowDelete ?? (_) {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder handleOf(DesktopExpenseColumn column) =>
      find.byKey(ValueKey('expense-column-resize-${column.name}'));

  /// The rendered width of [column]: its resize handle sits on the right
  /// border of the column, so the gap between two handles is its width.
  double columnWidth(
    WidgetTester tester,
    DesktopExpenseColumn column, {
    Finder? table,
  }) {
    final index = DesktopExpenseColumn.values.indexOf(column);
    final right = tester.getTopRight(handleOf(column)).dx;
    if (index == 0) {
      return right -
          tester.getTopLeft(table ?? find.byType(DesktopExpenseTable)).dx;
    }
    final previous = DesktopExpenseColumn.values[index - 1];
    return right - tester.getTopRight(handleOf(previous)).dx;
  }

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

  List<String> renderedOrder(WidgetTester tester) {
    final entries = <MapEntry<String, double>>[
      for (final item in expenses)
        MapEntry(
          item.id,
          tester.getTopLeft(find.byKey(ValueKey('expense-row-${item.id}'))).dy,
        ),
    ]..sort((a, b) => a.value.compareTo(b.value));
    return [for (final entry in entries) entry.key];
  }

  Future<void> tapColumn(WidgetTester tester, String column) async {
    await tester.tap(find.byKey(ValueKey('expense-column-$column')));
    await tester.pumpAndSettle();
  }

  Future<Map<String, Object?>> storedWidths() async {
    final preferences = await SharedPreferences.getInstance();
    final raw = preferences.getString(desktopExpenseColumnWidthsStorageKey);
    expect(raw, isNotNull);
    return jsonDecode(raw!) as Map<String, Object?>;
  }

  SingleChildScrollView horizontalScroller(WidgetTester tester) {
    return tester.widget<SingleChildScrollView>(
      find.byType(SingleChildScrollView),
    );
  }

  testWidgets('renders the header, rows and the actions column', (
    tester,
  ) async {
    await pumpTable(tester, onRowEdit: (_) {}, onRowDelete: (_) {});

    expect(find.byType(DataTable), findsNothing);
    for (final column in DesktopExpenseColumn.values) {
      expect(handleOf(column), findsOneWidget);
    }

    // Sortable headers keep their keys; Note stays unsortable.
    expect(find.byKey(const ValueKey('expense-column-title')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('expense-column-category')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('expense-column-budget')), findsOneWidget);
    expect(find.byKey(const ValueKey('expense-column-date')), findsOneWidget);
    expect(find.byKey(const ValueKey('expense-column-amount')), findsOneWidget);
    expect(find.byKey(const ValueKey('expense-column-note')), findsNothing);

    // The six data columns, in order, then the actions column.
    final titleLeft = tester
        .getTopLeft(find.byKey(const ValueKey('expense-column-title')))
        .dx;
    final categoryLeft = tester
        .getTopLeft(find.byKey(const ValueKey('expense-column-category')))
        .dx;
    final amountRight =
        tester.getTopRight(handleOf(DesktopExpenseColumn.amount)).dx;
    expect(categoryLeft, greaterThan(titleLeft));
    expect(find.text('Coffee'), findsOneWidget);
    expect(find.text('Groceries'), findsNWidgets(2));
    expect(find.text('Monthly'), findsNWidgets(2));
    expect(find.text('Note exp-coffee'), findsOneWidget);
    expect(find.byTooltip('Edit expense'), findsNWidgets(expenses.length));
    expect(find.byTooltip('Delete expense'), findsNWidgets(expenses.length));

    // Actions stay to the right of the last data column.
    final editLeft = tester.getTopLeft(find.byTooltip('Edit expense').first).dx;
    expect(editLeft, greaterThan(amountRight));
  });

  testWidgets('sorts by amount ascending then descending', (tester) async {
    await pumpTable(tester);

    await tapColumn(tester, 'amount');
    expect(renderedOrder(tester), [
      'exp-book',
      'exp-coffee',
      'exp-bus',
      'exp-rent',
    ]);
    expect(sortIcon(tester, 'amount'), Icons.arrow_upward);

    await tapColumn(tester, 'amount');
    expect(renderedOrder(tester), [
      'exp-rent',
      'exp-bus',
      'exp-coffee',
      'exp-book',
    ]);
    expect(sortIcon(tester, 'amount'), Icons.arrow_downward);
  });

  testWidgets('sorts by title ascending then descending', (tester) async {
    await pumpTable(tester);

    await tapColumn(tester, 'title');
    expect(renderedOrder(tester), [
      'exp-book',
      'exp-bus',
      'exp-coffee',
      'exp-rent',
    ]);

    await tapColumn(tester, 'title');
    expect(renderedOrder(tester), [
      'exp-rent',
      'exp-coffee',
      'exp-bus',
      'exp-book',
    ]);
  });

  testWidgets('defaults to newest-first dates and toggles', (tester) async {
    await pumpTable(tester);

    expect(renderedOrder(tester), defaultDateOrder);
    expect(sortIcon(tester, 'date'), Icons.arrow_downward);

    await tapColumn(tester, 'date');
    expect(renderedOrder(tester), [
      'exp-book',
      'exp-bus',
      'exp-coffee',
      'exp-rent',
    ]);
    expect(sortIcon(tester, 'date'), Icons.arrow_upward);
  });

  testWidgets('forwards row tap, edit and delete to the callbacks', (
    tester,
  ) async {
    final tapped = <String>[];
    final edited = <String>[];
    final deleted = <String>[];

    await pumpTable(
      tester,
      onRowTap: (expense) => tapped.add(expense.id),
      onRowEdit: (expense) => edited.add(expense.id),
      onRowDelete: (expense) => deleted.add(expense.id),
    );

    await tester.tap(find.byKey(const ValueKey('expense-row-exp-rent')));
    await tester.pumpAndSettle();
    expect(tapped, ['exp-rent']);

    await tester.tap(find.byTooltip('Edit expense').first);
    await tester.pumpAndSettle();
    expect(edited, ['exp-rent']);

    await tester.tap(find.byTooltip('Delete expense').first);
    await tester.pumpAndSettle();
    expect(deleted, ['exp-rent']);
  });

  testWidgets('renders the no-expenses empty state', (tester) async {
    await pumpTable(tester, items: const []);

    expect(find.text('No expenses yet'), findsOneWidget);
    expect(find.textContaining('Ctrl+N'), findsOneWidget);
    expect(find.byType(DesktopExpenseTable), findsOneWidget);
  });

  testWidgets('renders the no-matching empty state for active filters', (
    tester,
  ) async {
    await pumpTable(tester, items: const [], hasActiveFilters: true);

    expect(find.text('No matching expenses'), findsOneWidget);
  });

  testWidgets('dragging a resize handle grows the column and persists it', (
    tester,
  ) async {
    await pumpTable(tester, width: 584);

    final before = columnWidth(tester, DesktopExpenseColumn.title);
    expect(before, 220);

    await tester.drag(
        handleOf(DesktopExpenseColumn.title), const Offset(60, 0));
    await tester.pumpAndSettle();

    final after = columnWidth(tester, DesktopExpenseColumn.title);
    expect(after, greaterThan(before));
    expect(after, closeTo(before + 60, 1));

    final stored = await storedWidths();
    expect(stored['title'], closeTo(after, 0.01));
    // Untouched columns keep their defaults.
    expect(stored['category'], 160);

    // A fresh scope restores the persisted width.
    await pumpTable(tester, width: 584);
    expect(
        columnWidth(tester, DesktopExpenseColumn.title), closeTo(after, 0.01));
  });

  testWidgets('never shrinks a column below its minimum width', (
    tester,
  ) async {
    await pumpTable(tester, width: 584);

    await tester.drag(
      handleOf(DesktopExpenseColumn.title),
      const Offset(-400, 0),
    );
    await tester.pumpAndSettle();

    expect(
      columnWidth(tester, DesktopExpenseColumn.title),
      DesktopExpenseColumn.title.minWidth,
    );
    final stored = await storedWidths();
    expect(stored['title'], DesktopExpenseColumn.title.minWidth);
  });

  testWidgets('clamps a column to the maximum width', (tester) async {
    await pumpTable(tester, width: 584);

    await tester.drag(
        handleOf(DesktopExpenseColumn.title), const Offset(900, 0));
    await tester.pumpAndSettle();

    expect(
      columnWidth(tester, DesktopExpenseColumn.title),
      DesktopExpenseColumn.maxWidth,
    );
  });

  testWidgets('double-clicking a resize handle restores the default width', (
    tester,
  ) async {
    await pumpTable(tester, width: 584);

    await tester.drag(
      handleOf(DesktopExpenseColumn.title),
      const Offset(40, 0),
    );
    await tester.pumpAndSettle();
    expect(
      columnWidth(tester, DesktopExpenseColumn.title),
      greaterThan(DesktopExpenseColumn.title.defaultWidth),
    );

    await tester.tap(handleOf(DesktopExpenseColumn.title));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(handleOf(DesktopExpenseColumn.title));
    await tester.pumpAndSettle();

    expect(
      columnWidth(tester, DesktopExpenseColumn.title),
      DesktopExpenseColumn.title.defaultWidth,
    );
    expect(
      (await storedWidths())['title'],
      DesktopExpenseColumn.title.defaultWidth,
    );
  });

  testWidgets(
      'at 584px Title starts at the left edge and Date stays on one line', (
    tester,
  ) async {
    await pumpTable(tester, width: 584);

    final tableRect = tester.getRect(find.byType(DesktopExpenseTable));
    final titleLeft = tester
        .getTopLeft(find.byKey(const ValueKey('expense-column-title')))
        .dx;

    // No fixed minimum table width: the first column is not scrolled away.
    expect(titleLeft - tableRect.left, lessThan(1));

    // Date is rendered on a single line instead of wrapping.
    final dateFinder = find.text('Dec 2, 2026');
    expect(dateFinder, findsOneWidget);
    expect(tester.widget<Text>(dateFinder).softWrap, isFalse);
    final richText = tester.widget<RichText>(
      find.descendant(of: dateFinder, matching: find.byType(RichText)),
    );
    final painter = TextPainter(
      text: richText.text,
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout(maxWidth: double.infinity);
    expect(
      tester.getSize(dateFinder).height,
      lessThanOrEqualTo(painter.height + 1),
    );
  });

  testWidgets(
      'at 584px the body scrolls horizontally and the actions scroll with it', (
    tester,
  ) async {
    await pumpTable(tester, width: 584);

    final tableRect = tester.getRect(find.byType(DesktopExpenseTable));
    final scroller = horizontalScroller(tester);
    expect(scroller.scrollDirection, Axis.horizontal);
    expect(find.byType(Scrollbar), findsNWidgets(2));

    final controller = scroller.controller!;
    expect(controller.position.maxScrollExtent, greaterThan(0));

    // The actions cell is the last column of the scrolled table, so at rest it
    // sits past the card's right edge.
    final editFinder = find.byTooltip('Edit expense').first;
    expect(tester.getTopLeft(editFinder).dx, greaterThan(tableRect.right));

    controller.jumpTo(controller.position.maxScrollExtent);
    await tester.pumpAndSettle();

    final titleLeft = tester
        .getTopLeft(find.byKey(const ValueKey('expense-column-title')))
        .dx;
    expect(titleLeft, lessThan(tableRect.left));
    expect(
        tester.getTopRight(editFinder).dx, lessThanOrEqualTo(tableRect.right));
    expect(tester.getTopLeft(editFinder).dx, greaterThan(tableRect.left));
    expect(tester.takeException(), isNull);
  });

  testWidgets('at 1280px the table fills the card without overflowing', (
    tester,
  ) async {
    await pumpTable(tester, width: 1280);

    expect(tester.takeException(), isNull);

    final tableRect = tester.getRect(find.byType(DesktopExpenseTable));
    const actionsWidth = 104.0;

    // No horizontal overflow: the surplus went into Title and Note.
    expect(horizontalScroller(tester).controller!.position.maxScrollExtent, 0);
    expect(
      columnWidth(tester, DesktopExpenseColumn.title),
      greaterThan(DesktopExpenseColumn.title.defaultWidth),
    );
    expect(
      columnWidth(tester, DesktopExpenseColumn.note),
      greaterThan(DesktopExpenseColumn.note.defaultWidth),
    );
    expect(
      columnWidth(tester, DesktopExpenseColumn.category),
      DesktopExpenseColumn.category.defaultWidth,
    );

    // The last data column and the actions column end at the card's edges.
    expect(
      tester.getTopRight(handleOf(DesktopExpenseColumn.amount)).dx,
      closeTo(tableRect.right - actionsWidth, 0.5),
    );
    final deleteRight =
        tester.getTopRight(find.byTooltip('Delete expense').first).dx;
    expect(deleteRight, lessThanOrEqualTo(tableRect.right));
    expect(deleteRight, greaterThan(tableRect.right - 60));
  });

  test('clamps and defaults stay in sync with the documented widths', () {
    expect(
      defaultDesktopExpenseColumnWidths(),
      <DesktopExpenseColumn, double>{
        DesktopExpenseColumn.title: 220,
        DesktopExpenseColumn.category: 160,
        DesktopExpenseColumn.budget: 160,
        DesktopExpenseColumn.date: 130,
        DesktopExpenseColumn.note: 180,
        DesktopExpenseColumn.amount: 120,
      },
    );
    expect(
      clampDesktopExpenseColumnWidth(DesktopExpenseColumn.amount, 10),
      100,
    );
    expect(
      clampDesktopExpenseColumnWidth(DesktopExpenseColumn.title, 5000),
      DesktopExpenseColumn.maxWidth,
    );
    expect(
      clampDesktopExpenseColumnWidth(DesktopExpenseColumn.title, double.nan),
      DesktopExpenseColumn.title.defaultWidth,
    );
  });
}
