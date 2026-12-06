import 'package:budgetious/core/domain/category.dart';
import 'package:budgetious/core/widgets/currency_text.dart';
import 'package:budgetious/features/expenses/domain/expense.dart';
import 'package:budgetious/features/expenses/presentation/providers.dart';
import 'package:budgetious/features/expenses/presentation/widgets/expense_list_item.dart';
import 'package:flutter/foundation.dart'
    show FlutterMemoryAllocations, ObjectCreated, ObjectDisposed, ObjectEvent;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final spentAt = DateTime.utc(2026, 3, 15);
  final category = Category(
    id: 'cat-1',
    name: 'Groceries',
    colorValue: 0xFF2A6E47,
    createdAt: spentAt,
    updatedAt: spentAt,
    icon: 'groceries',
  );

  Expense buildExpense({String? title, String? note, String? budgetId}) {
    return Expense(
      id: 'exp-1',
      budgetId: budgetId,
      categoryId: category.id,
      amount: 24.5,
      title: title,
      note: note,
      spentAt: spentAt,
      createdAt: spentAt,
      updatedAt: spentAt,
    );
  }

  Widget wrap(Widget child) {
    return ProviderScope(
      overrides: [
        expenseCategoriesProvider.overrideWith((ref) => [category]),
      ],
      child: MaterialApp(home: Scaffold(body: child)),
    );
  }

  Future<void> pumpItem(
    WidgetTester tester, {
    String? title,
    String? note,
    String? budgetLabel,
    VoidCallback? onTap,
    VoidCallback? onDelete,
  }) {
    return tester.pumpWidget(
      wrap(
        ExpenseListItem(
          expense: buildExpense(title: title, note: note),
          categoryLabel: 'Groceries',
          budgetLabel: budgetLabel,
          onTap: onTap,
          onDelete: onDelete,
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

  testWidgets('renders the category icon and color', (tester) async {
    await pumpItem(tester);

    expect(find.byIcon(Icons.local_grocery_store_outlined), findsOneWidget);
    final avatar = tester.widget<CircleAvatar>(find.byType(CircleAvatar));
    expect(avatar.backgroundColor, const Color(0xFF2A6E47));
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

  testWidgets('uses expense title as row title and shows note below meta row', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await pumpItem(
      tester,
      title: 'Beef steak muah',
      note: 'Dinner with friends at the steakhouse',
      budgetLabel: 'Food budget',
      onDelete: () {},
    );

    final titleRect = tester.getRect(find.text('Beef steak muah'));
    final amountRect = tester.getRect(find.text(r'$24.50'));
    final metaRect = tester.getRect(
      find.text('Groceries • Mar 15, 2026 • Food budget'),
    );
    final noteRect = tester.getRect(
      find.text('Dinner with friends at the steakhouse'),
    );

    expect(metaRect.top, greaterThan(amountRect.bottom));
    expect(noteRect.top, greaterThan(metaRect.bottom));
    expect(metaRect.left, closeTo(titleRect.left, 0.5));
    expect(noteRect.left, closeTo(titleRect.left, 0.5));
  });

  testWidgets('truncates long notes to two lines with ellipsis', (
    tester,
  ) async {
    const longNote = 'Line one of a very long expense note that keeps going '
        'onto a second line and then well past a third line so it must clamp.';
    await pumpItem(tester, note: longNote);

    final noteText = tester.widget<Text>(find.text(longNote));
    expect(noteText.maxLines, 2);
    expect(noteText.overflow, TextOverflow.ellipsis);
  });

  testWidgets('appends ellipsis when a multiline note has more than two lines',
      (tester) async {
    await pumpItem(tester, note: 'Milk\nEggs\nBread');

    expect(find.text('Milk\nEggs…'), findsOneWidget);
    final noteText = tester.widget<Text>(find.text('Milk\nEggs…'));
    expect(noteText.maxLines, 2);
    expect(noteText.overflow, TextOverflow.ellipsis);
  });

  testWidgets('keeps two short lines without adding an ellipsis', (
    tester,
  ) async {
    await pumpItem(tester, note: 'Milk\nEggs');

    expect(find.text('Milk\nEggs'), findsOneWidget);
  });

  testWidgets(
    'appends ellipsis when first line wraps to two lines before a second line',
    (tester) async {
      tester.view.physicalSize = const Size(320 * 3, 640 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);

      const firstLine = 'Bought weekend groceries';
      await pumpItem(tester, note: '$firstLine\nAlso picked up charcoal');

      expect(find.text('$firstLine…'), findsOneWidget);
    },
  );

  testWidgets(
    'B6: multiline note preview disposes every TextPainter it allocates',
    (tester) async {
      final livePainters = <TextPainter>{};
      void listener(ObjectEvent event) {
        final object = event.object;
        if (object is! TextPainter) {
          return;
        }
        if (event is ObjectCreated) {
          livePainters.add(object);
        } else if (event is ObjectDisposed) {
          livePainters.remove(object);
        }
      }

      FlutterMemoryAllocations.instance.addListener(listener);
      addTearDown(
        () => FlutterMemoryAllocations.instance.removeListener(listener),
      );

      await pumpItem(tester, note: 'Milk\nEggs\nBread');
      await tester.pumpWidget(const SizedBox.shrink());

      expect(
        livePainters,
        isEmpty,
        reason:
            'Every TextPainter created for note preview must be disposed when '
            'the widget unmounts',
      );
    },
  );
}
