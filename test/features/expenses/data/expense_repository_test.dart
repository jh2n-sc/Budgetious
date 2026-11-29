import 'dart:io';

import 'package:budgetious/core/csv/csv_schema.dart';
import 'package:budgetious/core/csv/csv_store.dart';
import 'package:budgetious/core/storage/storage_paths.dart';
import 'package:budgetious/features/expenses/data/expense_repository.dart';
import 'package:budgetious/features/expenses/domain/expense.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockCsvStore extends Mock implements CsvStore {}

class MockStoragePaths extends Mock implements StoragePaths {}

void main() {
  late MockCsvStore csvStore;
  late MockStoragePaths storagePaths;
  late ExpenseRepository repository;
  late File file;

  final createdAt = DateTime.utc(2026, 1, 1);
  final updatedAt = DateTime.utc(2026, 1, 2);
  final spentAt = DateTime.utc(2026, 1, 1, 9);

  setUpAll(() {
    registerFallbackValue(File('fallback.csv'));
    registerFallbackValue(const <Map<String, String>>[]);
  });

  setUp(() {
    csvStore = MockCsvStore();
    storagePaths = MockStoragePaths();
    repository = ExpenseRepository(
      csvStore: csvStore,
      storagePaths: storagePaths,
    );
    file = File('/tmp/expenses.csv');
    when(() => storagePaths.expensesFile()).thenAnswer((_) async => file);
  });

  Expense buildExpense({
    String id = 'exp-1',
    double amount = 10,
    String? note = 'Lunch',
  }) {
    return Expense(
      id: id,
      budgetId: 'budget-1',
      categoryId: 'cat-1',
      amount: amount,
      note: note,
      spentAt: spentAt,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }

  Map<String, String> rowFor(Expense expense) {
    final values = expense.toCsvRow();
    return {
      for (var i = 0; i < CsvSchema.expenseColumns.length; i++)
        CsvSchema.expenseColumns[i]: values[i],
    };
  }

  test('fetchExpenses maps CSV rows to expenses', () async {
    final expense = buildExpense();
    when(() => csvStore.readAll(file))
        .thenAnswer((_) async => [rowFor(expense)]);

    final result = await repository.fetchExpenses();

    expect(result, hasLength(1));
    expect(result.single.id, expense.id);
    expect(result.single.amount, expense.amount);
    expect(result.single.note, expense.note);
    verify(() => csvStore.readAll(file)).called(1);
  });

  test('fetchExpenses returns empty list when store is empty', () async {
    when(() => csvStore.readAll(file)).thenAnswer((_) async => const []);

    expect(await repository.fetchExpenses(), isEmpty);
  });

  test('saveExpense appends a new expense', () async {
    final existing = buildExpense(id: 'exp-1', amount: 10);
    final added = buildExpense(id: 'exp-2', amount: 20);
    when(() => csvStore.readAll(file))
        .thenAnswer((_) async => [rowFor(existing)]);
    when(
      () => csvStore.writeAll(
        file,
        CsvSchema.expenseColumns,
        any(),
      ),
    ).thenAnswer((_) async {});

    await repository.saveExpense(added);

    final captured = verify(
      () => csvStore.writeAll(
        file,
        CsvSchema.expenseColumns,
        captureAny(),
      ),
    ).captured.single as List<Map<String, String>>;

    expect(captured, hasLength(2));
    expect(captured.map((row) => row['id']), ['exp-1', 'exp-2']);
    expect(captured.last['amount'], '20.0');
  });

  test('saveExpense upserts an existing expense by id', () async {
    final existing = buildExpense(id: 'exp-1', amount: 10);
    final updated = buildExpense(id: 'exp-1', amount: 99, note: 'Updated');
    when(() => csvStore.readAll(file))
        .thenAnswer((_) async => [rowFor(existing)]);
    when(
      () => csvStore.writeAll(
        file,
        CsvSchema.expenseColumns,
        any(),
      ),
    ).thenAnswer((_) async {});

    await repository.saveExpense(updated);

    final captured = verify(
      () => csvStore.writeAll(
        file,
        CsvSchema.expenseColumns,
        captureAny(),
      ),
    ).captured.single as List<Map<String, String>>;

    expect(captured, hasLength(1));
    expect(captured.single['id'], 'exp-1');
    expect(captured.single['amount'], '99.0');
    expect(captured.single['note'], 'Updated');
  });

  test('deleteExpense removes the matching row', () async {
    final keep = buildExpense(id: 'exp-1');
    final remove = buildExpense(id: 'exp-2');
    when(() => csvStore.readAll(file))
        .thenAnswer((_) async => [rowFor(keep), rowFor(remove)]);
    when(
      () => csvStore.writeAll(
        file,
        CsvSchema.expenseColumns,
        any(),
      ),
    ).thenAnswer((_) async {});

    await repository.deleteExpense('exp-2');

    final captured = verify(
      () => csvStore.writeAll(
        file,
        CsvSchema.expenseColumns,
        captureAny(),
      ),
    ).captured.single as List<Map<String, String>>;

    expect(captured, hasLength(1));
    expect(captured.single['id'], 'exp-1');
  });

  test('deleteExpense on an unknown id writes unchanged data', () async {
    final keep = buildExpense(id: 'exp-1');
    when(() => csvStore.readAll(file))
        .thenAnswer((_) async => [rowFor(keep)]);
    when(
      () => csvStore.writeAll(
        file,
        CsvSchema.expenseColumns,
        any(),
      ),
    ).thenAnswer((_) async {});

    await repository.deleteExpense('missing');

    final captured = verify(
      () => csvStore.writeAll(
        file,
        CsvSchema.expenseColumns,
        captureAny(),
      ),
    ).captured.single as List<Map<String, String>>;

    expect(captured, hasLength(1));
    expect(captured.single['id'], 'exp-1');
  });
}
