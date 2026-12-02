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

  Color progressColor(WidgetTester tester) {
    final indicator = tester.widget<LinearProgressIndicator>(
      find.byType(LinearProgressIndicator),
    );
    return indicator.color!;
  }

  Widget wrapProgress(double ratio, {bool overBudget = false}) {
    return MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: BudgetProgressBar(ratio: ratio, overBudget: overBudget),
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

  testWidgets('BudgetProgressBar is emerald below 75%', (tester) async {
    await tester.pumpWidget(wrapProgress(0.4));
    expect(progressColor(tester), AppTheme.light.colorScheme.primary);
  });

  testWidgets('BudgetProgressBar is warm amber from 75%', (tester) async {
    await tester.pumpWidget(wrapProgress(0.8));
    expect(progressColor(tester), AppTheme.light.colorScheme.secondary);
  });

  testWidgets('BudgetProgressBar is error at or above 100%', (tester) async {
    await tester.pumpWidget(wrapProgress(1.0));
    expect(progressColor(tester), AppTheme.light.colorScheme.error);
  });

  testWidgets('BudgetProgressBar is error when over budget', (tester) async {
    await tester.pumpWidget(wrapProgress(0.5, overBudget: true));
    expect(progressColor(tester), AppTheme.light.colorScheme.error);
  });

  testWidgets('BudgetProgressBar is at least 8px tall', (tester) async {
    await tester.pumpWidget(wrapProgress(0.4));
    final indicator = tester.widget<LinearProgressIndicator>(
      find.byType(LinearProgressIndicator),
    );
    expect(indicator.minHeight, 8);
  });
}
