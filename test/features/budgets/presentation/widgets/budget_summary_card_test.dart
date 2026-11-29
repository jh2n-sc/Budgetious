import 'package:budgetious/features/budgets/domain/budget.dart';
import 'package:budgetious/features/budgets/domain/budget_math.dart';
import 'package:budgetious/features/budgets/presentation/widgets/budget_summary_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Budget buildBudget() => Budget(
    id: 'budget-1',
    name: 'Food',
    categoryId: 'cat-1',
    amount: 500,
    periodStart: DateTime.utc(2026, 1, 1),
    periodEnd: DateTime.utc(2026, 1, 31),
    createdAt: DateTime.utc(2026, 1, 1),
    updatedAt: DateTime.utc(2026, 1, 1),
  );

  Widget wrap(Widget child) => MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(padding: const EdgeInsets.all(16), child: child),
    ),
  );

  testWidgets('renders the empty state when no summary is provided', (
    tester,
  ) async {
    await tester.pumpWidget(wrap(const BudgetSummaryCard()));

    expect(find.text('No budget selected'), findsOneWidget);
  });

  testWidgets('renders remaining and spent for a loaded budget', (tester) async {
    await tester.pumpWidget(
      wrap(
        BudgetSummaryCard(
          summary: BudgetSummary(budget: buildBudget(), totalSpent: 200),
          categoryName: 'Groceries',
        ),
      ),
    );

    expect(find.text('Food'), findsOneWidget);
    expect(find.text('Groceries'), findsOneWidget);
    expect(find.text('Remaining'), findsOneWidget);
    expect(find.text('Spent'), findsOneWidget);
    expect(find.textContaining('300.00'), findsOneWidget);
    expect(find.textContaining('200.00'), findsOneWidget);
    expect(find.text('Over budget'), findsNothing);
  });

  testWidgets('shows the over-budget state', (tester) async {
    await tester.pumpWidget(
      wrap(
        BudgetSummaryCard(
          summary: BudgetSummary(budget: buildBudget(), totalSpent: 600),
        ),
      ),
    );

    expect(find.text('Over budget'), findsOneWidget);
    expect(find.textContaining('100.00'), findsOneWidget);
  });
}
