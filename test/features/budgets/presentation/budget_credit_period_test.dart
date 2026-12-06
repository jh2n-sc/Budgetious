import 'package:budgetious/features/budgets/domain/budget.dart';
import 'package:budgetious/features/budgets/domain/budget_credit.dart';
import 'package:budgetious/features/budgets/presentation/providers.dart';
import 'package:budgetious/features/expenses/domain/expense.dart';
import 'package:budgetious/features/expenses/presentation/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'B2: budgetSummariesProvider includes a credit created mid-period when monthStartDay is 25',
    () async {
      final periodStart = DateTime(2026, 2, 25);
      final periodEnd = DateTime(2026, 3, 24);
      final budget = Budget(
        id: 'food',
        name: 'Food',
        categoryId: 'cat-food',
        amount: 1000,
        periodStart: periodStart,
        periodEnd: periodEnd,
        createdAt: periodStart,
        updatedAt: periodStart,
        type: BudgetType.monthly,
      );
      final expense = Expense(
        id: 'exp-1',
        budgetId: 'food',
        categoryId: 'cat-food',
        amount: 900,
        spentAt: DateTime(2026, 3, 5),
        createdAt: DateTime(2026, 3, 5),
        updatedAt: DateTime(2026, 3, 5),
      );
      // Created on Mar 1, which falls inside the Feb 25..Mar 24 budget period.
      final credit = BudgetCredit(
        id: 'cred-1',
        budgetId: 'food',
        month: DateTime(2026, 3, 1),
        amount: 200,
        createdAt: DateTime(2026, 3, 1),
      );

      final container = ProviderContainer(
        overrides: [
          budgetListProvider.overrideWith((ref) async => [budget]),
          expenseListProvider.overrideWith((ref) async => [expense]),
          budgetCreditsProvider.overrideWith((ref) async => [credit]),
        ],
      );
      addTearDown(container.dispose);

      final summaries = await container.read(budgetSummariesProvider.future);
      expect(summaries, hasLength(1));
      expect(summaries.single.credit, 200);
      expect(summaries.single.remaining, 300);
    },
  );
}
