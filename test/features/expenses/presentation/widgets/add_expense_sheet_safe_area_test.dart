import 'package:budgetious/app/theme.dart';
import 'package:budgetious/core/domain/category.dart';
import 'package:budgetious/features/expenses/presentation/providers.dart';
import 'package:budgetious/features/expenses/presentation/widgets/add_expense_fab.dart';
import 'package:budgetious/features/savings/domain/savings_pot.dart';
import 'package:budgetious/features/savings/presentation/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Phone metrics modelled on an iPhone 14/15-class device: a 59pt top status
/// bar / Dynamic Island inset and a 34pt bottom home-indicator inset.
const _phoneSize = Size(390, 844);
const _topInset = 59.0;
const _bottomInset = 34.0;
const _phonePadding = EdgeInsets.only(top: _topInset, bottom: _bottomInset);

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
  final pots = [
    SavingsPot(
      id: 'pot-holiday',
      name: 'Holiday',
      amount: 300,
      createdAt: timestamp,
      updatedAt: timestamp,
    ),
  ];

  /// Pumps a phone-shaped screen with a top status bar inset, a bottom
  /// navigation bar, and the global add-expense FAB.
  Future<void> pumpPhone(
    WidgetTester tester, {
    Size size = _phoneSize,
  }) async {
    // Give the test surface real phone dimensions so the modal sheet is sized
    // exactly as it would be on device.
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    tester.view.padding = const FakeViewPadding(
      top: _topInset,
      bottom: _bottomInset,
    );
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          expenseCategoriesProvider.overrideWith((ref) => categories),
          expenseBudgetLabelsProvider.overrideWith(
            (ref) => const <String, String>{},
          ),
          savingsPotsProvider.overrideWith((ref) => pots),
        ],
        child: MediaQuery(
          data: MediaQueryData(
            size: size,
            padding: _phonePadding,
            viewPadding: _phonePadding,
          ),
          child: MaterialApp(
            theme: AppTheme.light,
            home: const Scaffold(
              bottomNavigationBar: SizedBox(height: 64),
              floatingActionButton: AddExpenseFab(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openSheet(WidgetTester tester) async {
    await tester.tap(find.byType(AddExpenseFab));
    await tester.pumpAndSettle();
  }

  testWidgets('add expense sheet stops below the status bar', (tester) async {
    await pumpPhone(tester);
    await openSheet(tester);

    final sheet = find.byType(BottomSheet);
    expect(sheet, findsOneWidget);

    // The sheet surface, rounded corners, and drag handle must never overlap
    // the phone's status bar / notch region (0..59).
    expect(
      tester.getTopLeft(sheet).dy,
      greaterThanOrEqualTo(_topInset),
      reason: 'the sheet must be pushed below the status bar safe area',
    );

    // It stays pinned to the bottom of the screen.
    expect(
      tester.getBottomLeft(sheet).dy,
      lessThanOrEqualTo(_phoneSize.height),
    );
  });

  testWidgets('a form that fills the viewport still respects the status bar',
      (tester) async {
    // Small phone viewport: the six-field form is taller than the space below
    // the status bar, which is the case that used to push the sheet (and its
    // drag handle) up behind the clock / battery indicators.
    const smallPhone = Size(390, 600);
    await pumpPhone(tester, size: smallPhone);
    await openSheet(tester);

    final sheet = find.byType(BottomSheet);
    final sheetTop = tester.getTopLeft(sheet).dy;

    expect(
      sheetTop,
      greaterThanOrEqualTo(_topInset),
      reason: 'the sheet must be clamped to the area below the status bar',
    );
    // The sheet may not grow taller than the safe viewport either.
    expect(
      tester.getSize(sheet).height,
      lessThanOrEqualTo(smallPhone.height - _topInset),
    );
  });

  testWidgets('add expense sheet scrolls and keeps Save / Cancel reachable',
      (tester) async {
    await pumpPhone(tester);
    await openSheet(tester);

    final sheet = find.byType(BottomSheet);
    expect(tester.getTopLeft(sheet).dy, greaterThanOrEqualTo(_topInset));

    // The form is taller than the sheet: scroll it and make sure both actions
    // can be brought into view and hit.
    final scrollable = find.byType(SingleChildScrollView).first;
    await tester.dragUntilVisible(
      find.text('Save'),
      scrollable,
      const Offset(0, -120),
    );
    await tester.pumpAndSettle();

    expect(find.text('Cancel'), findsOneWidget);
    expect(
      tester.getRect(find.text('Save')).bottom,
      lessThanOrEqualTo(_phoneSize.height),
    );
    expect(
      tester.getRect(find.text('Cancel')).bottom,
      lessThanOrEqualTo(_phoneSize.height),
    );

    // Still respecting the top inset after scrolling.
    expect(tester.getTopLeft(sheet).dy, greaterThanOrEqualTo(_topInset));

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
  });
}
