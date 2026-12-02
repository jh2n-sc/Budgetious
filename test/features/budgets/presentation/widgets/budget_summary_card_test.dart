import 'package:budgetious/core/domain/category.dart';
import 'package:budgetious/features/budgets/domain/budget.dart';
import 'package:budgetious/features/budgets/domain/budget_math.dart';
import 'package:budgetious/features/budgets/presentation/providers.dart';
import 'package:budgetious/features/budgets/presentation/widgets/budget_summary_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final createdAt = DateTime.utc(2026, 1, 1);
  final category = Category(
    id: 'cat-1',
    name: 'Groceries',
    colorValue: 0xFF2A6E47,
    createdAt: createdAt,
    updatedAt: createdAt,
    icon: 'groceries',
  );

  Budget buildBudget() => Budget(
        id: 'budget-1',
        name: 'Food',
        categoryId: category.id,
        amount: 500,
        periodStart: DateTime.utc(2026, 1, 1),
        periodEnd: DateTime.utc(2026, 1, 31),
        createdAt: DateTime.utc(2026, 1, 1),
        updatedAt: DateTime.utc(2026, 1, 1),
      );

  Widget wrap(Widget child) => ProviderScope(
        overrides: [
          categoryListProvider.overrideWith((ref) => [category])
        ],
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: child,
            ),
          ),
        ),
      );

  testWidgets('renders the empty state when no summary is provided', (
    tester,
  ) async {
    await tester.pumpWidget(wrap(const BudgetSummaryCard()));

    expect(find.text('No budget selected'), findsOneWidget);
  });

  testWidgets('renders remaining and starting budget for a loaded budget',
      (tester) async {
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
    expect(find.text('Budget'), findsOneWidget);
    expect(find.textContaining('300.00'), findsOneWidget);
    expect(find.textContaining('500.00'), findsOneWidget);
    expect(find.text('Over budget'), findsNothing);
  });

  testWidgets('renders the category icon in the chip', (tester) async {
    await tester.pumpWidget(
      wrap(
        BudgetSummaryCard(
          summary: BudgetSummary(budget: buildBudget(), totalSpent: 200),
          categoryName: 'Groceries',
        ),
      ),
    );

    expect(find.byIcon(Icons.local_grocery_store_outlined), findsOneWidget);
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
    final indicator = tester.widget<LinearProgressIndicator>(
      find.byType(LinearProgressIndicator),
    );
    expect(indicator.value, 0.0);
  });

  testWidgets('progress bar is full when nothing is spent and drains on spend',
      (tester) async {
    await tester.pumpWidget(
      wrap(
        BudgetSummaryCard(
          summary: BudgetSummary(budget: buildBudget(), totalSpent: 0),
        ),
      ),
    );
    expect(
      tester
          .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
          .value,
      1.0,
    );

    await tester.pumpWidget(
      wrap(
        BudgetSummaryCard(
          summary: BudgetSummary(budget: buildBudget(), totalSpent: 200),
        ),
      ),
    );
    expect(
      tester
          .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
          .value,
      0.6,
    );
  });
}
