import 'dart:io';

import 'package:budgetious/core/csv/csv_schema.dart';
import 'package:budgetious/core/csv/csv_store.dart';
import 'package:budgetious/core/storage/storage_paths.dart';
import 'package:budgetious/features/budgets/data/budget_repository.dart';
import 'package:budgetious/features/budgets/domain/budget.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockCsvStore extends Mock implements CsvStore {}

class MockStoragePaths extends Mock implements StoragePaths {}

void main() {
  late MockCsvStore store;
  late MockStoragePaths paths;
  late File file;
  late BudgetRepository repository;

  setUpAll(() {
    registerFallbackValue(<String>[]);
    registerFallbackValue(<Map<String, String>>[]);
  });

  setUp(() {
    store = MockCsvStore();
    paths = MockStoragePaths();
    file = File('/tmp/budgetious/budgets.csv');
    repository = BudgetRepository(store: store, paths: paths);
    when(() => paths.budgetsFile()).thenAnswer((_) async => file);
  });

  Map<String, String> rowFor(Budget budget) {
    final values = budget.toCsvRow();
    return {
      for (var i = 0; i < CsvSchema.budgetColumns.length; i++)
        CsvSchema.budgetColumns[i]: values[i],
    };
  }

  Budget buildBudget({String id = 'budget-1', String name = 'Food'}) => Budget(
    id: id,
    name: name,
    categoryId: 'cat-1',
    amount: 450.5,
    periodStart: DateTime.utc(2026, 1, 1),
    periodEnd: DateTime.utc(2026, 1, 31),
    createdAt: DateTime.utc(2026, 1, 1, 8),
    updatedAt: DateTime.utc(2026, 1, 2, 8),
  );

  test('fetchBudgets parses rows using the schema column order', () async {
    final budget = buildBudget();
    when(() => store.readAll(file)).thenAnswer((_) async => [rowFor(budget)]);

    final result = await repository.fetchBudgets();

    expect(result, hasLength(1));
    expect(result.first.id, budget.id);
    expect(result.first.name, budget.name);
    expect(result.first.categoryId, budget.categoryId);
    expect(result.first.amount, budget.amount);
    expect(result.first.periodEnd, budget.periodEnd);
    verify(() => store.readAll(file)).called(1);
  });

  test('saveBudget appends a new budget', () async {
    final budget = buildBudget();
    when(() => store.readAll(file)).thenAnswer((_) async => []);
    when(() => store.writeAll(file, any(), any())).thenAnswer((_) async {});

    await repository.saveBudget(budget);

    final captured = verify(
      () => store.writeAll(file, captureAny(), captureAny()),
    ).captured;
    expect(captured[0], CsvSchema.budgetColumns);
    final rows = captured[1] as List<Map<String, String>>;
    expect(rows, hasLength(1));
    expect(rows.first['id'], 'budget-1');
    expect(rows.first['amount'], '450.5');
  });

  test('saveBudget upserts an existing budget by id', () async {
    final original = buildBudget(name: 'Food');
    final updated = buildBudget(name: 'Groceries');
    when(
      () => store.readAll(file),
    ).thenAnswer((_) async => [rowFor(original)]);
    when(() => store.writeAll(file, any(), any())).thenAnswer((_) async {});

    await repository.saveBudget(updated);

    final captured = verify(
      () => store.writeAll(file, captureAny(), captureAny()),
    ).captured;
    final rows = captured[1] as List<Map<String, String>>;
    expect(rows, hasLength(1));
    expect(rows.first['id'], 'budget-1');
    expect(rows.first['name'], 'Groceries');
  });

  test('deleteBudget removes the matching id', () async {
    final keep = buildBudget(id: 'keep', name: 'Keep');
    final remove = buildBudget(id: 'remove', name: 'Remove');
    when(
      () => store.readAll(file),
    ).thenAnswer((_) async => [rowFor(keep), rowFor(remove)]);
    when(() => store.writeAll(file, any(), any())).thenAnswer((_) async {});

    await repository.deleteBudget('remove');

    final captured = verify(
      () => store.writeAll(file, captureAny(), captureAny()),
    ).captured;
    final rows = captured[1] as List<Map<String, String>>;
    expect(rows, hasLength(1));
    expect(rows.first['id'], 'keep');
  });
}
