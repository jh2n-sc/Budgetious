import 'dart:io';

import 'package:budgetious/core/storage/storage_paths.dart';
import 'package:budgetious/features/budgets/data/budget_credit_repository.dart';
import 'package:budgetious/features/budgets/data/budget_repository.dart';
import 'package:budgetious/features/budgets/data/budget_spend_source.dart';
import 'package:budgetious/features/budgets/domain/budget.dart';
import 'package:budgetious/features/budgets/presentation/providers.dart';
import 'package:budgetious/features/expenses/data/expense_repository.dart';
import 'package:budgetious/features/expenses/domain/expense.dart';
import 'package:budgetious/features/expenses/presentation/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _TempStoragePaths extends StoragePaths {
  _TempStoragePaths(this.root);

  final Directory root;

  @override
  Future<Directory> dataDir() async => root;
}

void main() {
  late Directory root;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('budgetious_deduct_test');
  });

  tearDown(() async {
    if (await root.exists()) {
      await root.delete(recursive: true);
    }
  });

  test('saving and deleting an expense updates budget remaining and ratio',
      () async {
    final paths = _TempStoragePaths(root);
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, 1);
    final end = DateTime(now.year, now.month + 1, 0);

    final container = ProviderContainer(
      overrides: [
        budgetRepositoryProvider.overrideWith(
          (ref) => BudgetRepository(
            store: ref.watch(csvStoreProvider),
            paths: paths,
          ),
        ),
        budgetSpendSourceProvider.overrideWith(
          (ref) => BudgetSpendSource(
            store: ref.watch(csvStoreProvider),
            paths: paths,
          ),
        ),
        budgetCreditRepositoryProvider.overrideWith(
          (ref) => BudgetCreditRepository(
            store: ref.watch(csvStoreProvider),
            paths: paths,
          ),
        ),
        expenseRepositoryProvider.overrideWith(
          (ref) => ExpenseRepository(
            csvStore: ref.watch(csvStoreProvider),
            storagePaths: paths,
          ),
        ),
      ],
    );
    addTearDown(container.dispose);

    await container.read(budgetRepositoryProvider).saveBudget(
          Budget(
            id: 'b-food',
            name: 'Groceries',
            categoryId: 'cat-food',
            amount: 500,
            periodStart: start,
            periodEnd: end,
            createdAt: now,
            updatedAt: now,
          ),
        );

    final initial = await container.read(budgetSummariesProvider.future);
    expect(initial.single.remaining, 500);
    expect(initial.single.remainingRatio, 1.0);

    final expense = Expense(
      id: 'exp-1',
      budgetId: 'b-food',
      categoryId: 'cat-food',
      amount: 120,
      spentAt: now,
      createdAt: now,
      updatedAt: now,
    );
    await container.read(expenseControllerProvider).save(expense);

    final afterSave = await container.read(budgetSummariesProvider.future);
    expect(afterSave.single.totalSpent, 120);
    expect(afterSave.single.remaining, 380);
    expect(afterSave.single.remainingRatio, 0.76);

    await container.read(expenseControllerProvider).delete('exp-1');

    final afterDelete = await container.read(budgetSummariesProvider.future);
    expect(afterDelete.single.totalSpent, 0);
    expect(afterDelete.single.remaining, 500);
    expect(afterDelete.single.remainingRatio, 1.0);
  });
}
