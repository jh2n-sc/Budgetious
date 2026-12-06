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

  testWidgets('lays out a long category and large amounts at 320px / 200%', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    // Widths below come from the 320px view, so the card has to cope with a
    // name and amounts that cannot fit on one line.
    final longCategory = Category(
      id: 'cat-long',
      name: 'Household groceries, cleaning supplies and toiletries',
      colorValue: 0xFF2A6E47,
      createdAt: createdAt,
      updatedAt: createdAt,
      icon: 'groceries',
    );
    final largeBudget = Budget(
      id: 'budget-large',
      name: 'Long running household budget',
      categoryId: longCategory.id,
      amount: 1234567.89,
      periodStart: DateTime.utc(2026, 1, 1),
      periodEnd: DateTime.utc(2026, 1, 31),
      createdAt: createdAt,
      updatedAt: createdAt,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          categoryListProvider.overrideWith((ref) => [longCategory]),
        ],
        child: MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(8),
              child: BudgetSummaryCard(
                summary: BudgetSummary(budget: largeBudget, totalSpent: 0),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Remaining'), findsOneWidget);
    expect(find.text('Budget'), findsOneWidget);

    // The category name is ellipsized inside the chip instead of overflowing,
    // and the full name stays available through the tooltip.
    final chipLabel = tester.widget<Text>(
      find.text('Household groceries, cleaning supplies and toiletries'),
    );
    expect(chipLabel.maxLines, 1);
    expect(chipLabel.overflow, TextOverflow.ellipsis);
    expect(
      find.ancestor(
        of: find.text('Household groceries, cleaning supplies and toiletries'),
        matching: find.byType(Tooltip),
      ),
      findsOneWidget,
    );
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
