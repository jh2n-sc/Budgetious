import 'dart:io';

import 'package:budgetious/core/csv/csv_store.dart';
import 'package:budgetious/core/storage/storage_paths.dart';
import 'package:budgetious/features/budgets/data/budget_spend_source.dart';
import 'package:budgetious/features/budgets/domain/budget.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockCsvStore extends Mock implements CsvStore {}

class MockStoragePaths extends Mock implements StoragePaths {}

void main() {
  late MockCsvStore store;
  late MockStoragePaths paths;
  late File file;
  late BudgetSpendSource source;

  final budget = Budget(
    id: 'budget-1',
    name: 'Food',
    categoryId: 'cat-1',
    amount: 500,
    periodStart: DateTime(2026, 5, 1),
    periodEnd: DateTime(2026, 5, 31),
    createdAt: DateTime(2026, 5, 1),
    updatedAt: DateTime(2026, 5, 1),
  );

  setUp(() {
    store = MockCsvStore();
    paths = MockStoragePaths();
    file = File('/tmp/budgetious/expenses.csv');
    source = BudgetSpendSource(store: store, paths: paths);
    when(() => paths.expensesFile()).thenAnswer((_) async => file);
  });

  Map<String, String> expense(
    String budgetId,
    String amount,
    String spentAt,
  ) {
    return {
      'id': 'expense-$spentAt',
      'budgetId': budgetId,
      'categoryId': 'cat-1',
      'amount': amount,
      'note': '',
      'spentAt': spentAt,
    };
  }

  test('counts only expenses inside the budget period', () async {
    when(() => store.readAll(file)).thenAnswer(
      (_) async => [
        expense('budget-1', '100', '2026-05-10T12:00:00.000'),
        expense('budget-1', '50', '2026-05-31T20:00:00.000'),
        expense('budget-1', '999', '2026-04-30T23:59:00.000'),
        expense('budget-1', '999', '2026-06-01T00:00:00.000'),
      ],
    );

    final totals = await source.fetchSpentByBudget([budget]);

    expect(totals['budget-1'], 150);
  });

  test('ignores expenses for unknown budgets or without a budget id', () async {
    when(() => store.readAll(file)).thenAnswer(
      (_) async => [
        expense('missing', '100', '2026-05-10T12:00:00.000'),
        expense('', '70', '2026-05-10T12:00:00.000'),
        expense('budget-1', '25', '2026-05-10T12:00:00.000'),
      ],
    );

    final totals = await source.fetchSpentByBudget([budget]);

    expect(totals.keys, ['budget-1']);
    expect(totals['budget-1'], 25);
  });

  test('ignores rows with an unparseable spent date', () async {
    when(() => store.readAll(file)).thenAnswer(
      (_) async => [
        expense('budget-1', '100', 'not-a-date'),
        expense('budget-1', '5', '2026-05-10T12:00:00.000'),
      ],
    );

    final totals = await source.fetchSpentByBudget([budget]);

    expect(totals['budget-1'], 5);
  });
}
