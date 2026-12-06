import 'package:budgetious/app/theme.dart';
import 'package:budgetious/core/domain/category.dart';
import 'package:budgetious/features/budgets/domain/budget.dart';
import 'package:budgetious/features/budgets/presentation/widgets/budget_form.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime.utc(2026, 3, 15);

  final categories = [
    Category(
      id: 'cat-food',
      name: 'Groceries',
      icon: 'groceries',
      colorValue: 0xFF4CAF50,
      createdAt: now,
      updatedAt: now,
    ),
  ];

  Future<void> pumpForm(
    WidgetTester tester, {
    required double width,
    required double textScale,
  }) async {
    tester.view.physicalSize = Size(width, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: Scaffold(
          body: BudgetForm(
            categories: categories,
            onSubmit: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  SegmentedButton<BudgetType> segmentedButton(WidgetTester tester) {
    return tester.widget<SegmentedButton<BudgetType>>(
      find.byType(SegmentedButton<BudgetType>),
    );
  }

  testWidgets('renders without overflow at 320px and 200% text scale', (
    tester,
  ) async {
    await pumpForm(tester, width: 320, textScale: 2);

    expect(tester.takeException(), isNull);
    expect(find.text('Monthly'), findsOneWidget);
    expect(find.text('Off-budget'), findsOneWidget);

    // The segment icons would clip at this width, so they are dropped.
    final button = segmentedButton(tester);
    expect(button.segments.every((segment) => segment.icon == null), isTrue);
    expect(button.showSelectedIcon, isFalse);
  });

  testWidgets('keeps the segment icons when there is room for them', (
    tester,
  ) async {
    await pumpForm(tester, width: 420, textScale: 1);

    expect(tester.takeException(), isNull);
    final button = segmentedButton(tester);
    expect(button.segments.every((segment) => segment.icon != null), isTrue);
    expect(button.showSelectedIcon, isTrue);
  });
}
