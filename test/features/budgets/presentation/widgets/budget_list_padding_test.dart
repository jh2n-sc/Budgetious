import 'package:budgetious/app/theme.dart';
import 'package:budgetious/features/budgets/domain/budget.dart';
import 'package:budgetious/features/budgets/domain/budget_math.dart';
import 'package:budgetious/features/budgets/presentation/widgets/budget_list.dart';
import 'package:budgetious/features/budgets/presentation/widgets/budget_progress_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final createdAt = DateTime.utc(2026, 1, 1);

  Budget buildBudget(String id) => Budget(
        id: id,
        name: 'Budget $id',
        categoryId: 'cat-$id',
        amount: 500,
        periodStart: DateTime.utc(2026, 1, 1),
        periodEnd: DateTime.utc(2026, 1, 31),
        createdAt: createdAt,
        updatedAt: createdAt,
      );

  ListView listView(WidgetTester tester) {
    return tester.widget<ListView>(find.byType(ListView));
  }

  LinearProgressIndicator progressIndicator(WidgetTester tester) {
    return tester.widget<LinearProgressIndicator>(
      find.byType(LinearProgressIndicator),
    );
  }

  Widget wrapProgress(double remainingRatio, {bool overBudget = false}) {
    return MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: BudgetProgressBar(
            remainingRatio: remainingRatio,
            overBudget: overBudget,
          ),
        ),
      ),
    );
  }

  testWidgets('BudgetList uses 16px horizontal padding', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: BudgetList(
              summaries: [
                BudgetSummary(budget: buildBudget('1'), totalSpent: 100),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    final padding = listView(tester).padding as EdgeInsets;
    expect(padding.left, 16);
    expect(padding.right, 16);
    expect(padding.top, 12);
    expect(padding.bottom, 88);
  });

  testWidgets('BudgetProgressBar is full emerald when nothing is spent',
      (tester) async {
    await tester.pumpWidget(wrapProgress(1.0));
    final indicator = progressIndicator(tester);
    expect(indicator.value, 1.0);
    expect(indicator.color, AppTheme.light.colorScheme.primary);
    expect(
      indicator.backgroundColor,
      AppTheme.light.colorScheme.surfaceContainerHighest,
    );
  });

  testWidgets('BudgetProgressBar stays emerald above 25% remaining',
      (tester) async {
    await tester.pumpWidget(wrapProgress(0.6));
    final indicator = progressIndicator(tester);
    expect(indicator.value, 0.6);
    expect(indicator.color, AppTheme.light.colorScheme.primary);
  });

  testWidgets('BudgetProgressBar is warm amber at or below 25% remaining',
      (tester) async {
    await tester.pumpWidget(wrapProgress(0.2));
    final indicator = progressIndicator(tester);
    expect(indicator.value, 0.2);
    expect(indicator.color, AppTheme.light.colorScheme.secondary);
  });

  testWidgets('BudgetProgressBar is empty error track when depleted',
      (tester) async {
    await tester.pumpWidget(wrapProgress(0.0));
    final indicator = progressIndicator(tester);
    expect(indicator.value, 0.0);
    expect(indicator.color, AppTheme.light.colorScheme.error);
    expect(
        indicator.backgroundColor, AppTheme.light.colorScheme.errorContainer);
  });

  testWidgets('BudgetProgressBar is empty error track when over budget',
      (tester) async {
    await tester.pumpWidget(wrapProgress(0.5, overBudget: true));
    final indicator = progressIndicator(tester);
    expect(indicator.value, 0.0);
    expect(indicator.color, AppTheme.light.colorScheme.error);
    expect(
        indicator.backgroundColor, AppTheme.light.colorScheme.errorContainer);
  });

  testWidgets('BudgetProgressBar is at least 8px tall', (tester) async {
    await tester.pumpWidget(wrapProgress(0.6));
    final indicator = progressIndicator(tester);
    expect(indicator.minHeight, 8);
  });
}
