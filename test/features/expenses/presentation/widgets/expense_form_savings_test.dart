import 'package:budgetious/core/domain/category.dart';
import 'package:budgetious/features/expenses/domain/expense.dart';
import 'package:budgetious/features/expenses/presentation/widgets/expense_form.dart';
import 'package:budgetious/features/savings/domain/savings_pot.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final timestamp = DateTime.utc(2026, 1, 1);
  final category = Category(
    id: 'cat-food',
    name: 'Food',
    colorValue: 0xFF2A6E47,
    createdAt: timestamp,
    updatedAt: timestamp,
  );
  final pot = SavingsPot(
    id: 'pot-holiday',
    name: 'Holiday',
    amount: 300,
    createdAt: timestamp,
    updatedAt: timestamp,
  );

  Widget wrap({
    required void Function(Expense expense, String? savingsPotId) onSubmit,
  }) {
    return MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: ExpenseForm(
            categories: [category],
            budgets: const {'budget-food': 'Food budget'},
            savingsPots: [pot],
            onSubmit: (_) {},
            onSubmitWithSavings: onSubmit,
          ),
        ),
      ),
    );
  }

  testWidgets('budget dropdown shows until "Use savings" is checked',
      (tester) async {
    await tester.pumpWidget(wrap(onSubmit: (_, __) {}));

    expect(find.text('Use savings'), findsOneWidget);
    expect(find.text('Budget (optional)'), findsOneWidget);
    expect(find.text('Savings pot'), findsNothing);

    await tester.tap(find.text('Use savings'));
    await tester.pumpAndSettle();

    expect(find.text('Budget (optional)'), findsNothing);
    expect(find.text('Savings pot'), findsOneWidget);
    expect(find.text('Holiday (300.00)'), findsOneWidget);

    await tester.tap(find.text('Use savings'));
    await tester.pumpAndSettle();

    expect(find.text('Budget (optional)'), findsOneWidget);
    expect(find.text('Savings pot'), findsNothing);
  });

  testWidgets('submits the defaulted savings pot when checked', (tester) async {
    String? submittedPotId;
    var submitCount = 0;
    await tester.pumpWidget(
      wrap(
        onSubmit: (expense, savingsPotId) {
          submitCount++;
          submittedPotId = savingsPotId;
        },
      ),
    );

    await tester.enterText(find.byType(TextField).first, '120');
    await tester.tap(find.text('Use savings'));
    await tester.pumpAndSettle();
    final saveButton = find.widgetWithText(FilledButton, 'Save');
    await tester.ensureVisible(saveButton);
    await tester.pumpAndSettle();
    await tester.tap(saveButton);
    await tester.pumpAndSettle();

    expect(submitCount, 1);
    expect(submittedPotId, pot.id);
  });

  testWidgets('rejects an amount above the savings balance', (tester) async {
    var submitCount = 0;
    await tester.pumpWidget(
      wrap(
        onSubmit: (expense, savingsPotId) {
          submitCount++;
        },
      ),
    );

    await tester.enterText(find.byType(TextField).first, '500');
    await tester.tap(find.text('Use savings'));
    await tester.pumpAndSettle();
    final saveButton = find.widgetWithText(FilledButton, 'Save');
    await tester.ensureVisible(saveButton);
    await tester.pumpAndSettle();
    await tester.tap(saveButton);
    await tester.pumpAndSettle();

    expect(submitCount, 0);
    expect(find.text('Exceeds "Holiday" savings balance'), findsOneWidget);
  });

  testWidgets('sends no pot id when the checkbox stays unchecked',
      (tester) async {
    String? submittedPotId = 'unset';
    await tester.pumpWidget(
      wrap(
        onSubmit: (expense, savingsPotId) {
          submittedPotId = savingsPotId;
        },
      ),
    );

    await tester.enterText(find.byType(TextField).first, '50');
    final saveButton = find.widgetWithText(FilledButton, 'Save');
    await tester.ensureVisible(saveButton);
    await tester.pumpAndSettle();
    await tester.tap(saveButton);
    await tester.pumpAndSettle();

    expect(submittedPotId, isNull);
  });
}
