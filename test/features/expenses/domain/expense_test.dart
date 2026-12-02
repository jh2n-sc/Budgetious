import 'package:budgetious/core/csv/csv_schema.dart';
import 'package:budgetious/features/expenses/domain/expense.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final createdAt = DateTime.utc(2026, 1, 1, 12);
  final updatedAt = DateTime.utc(2026, 1, 2, 12);
  final spentAt = DateTime.utc(2026, 1, 1, 9, 30);

  Expense buildExpense() => Expense(
        id: 'exp-1',
        budgetId: 'budget-1',
        categoryId: 'cat-1',
        amount: 42.5,
        note: 'Lunch',
        spentAt: spentAt,
        createdAt: createdAt,
        updatedAt: updatedAt,
      );

  test('copyWith updates only the provided fields', () {
    final original = buildExpense();
    final updated = original.copyWith(amount: 50, note: 'Dinner');

    expect(updated.id, original.id);
    expect(updated.budgetId, original.budgetId);
    expect(updated.categoryId, original.categoryId);
    expect(updated.amount, 50);
    expect(updated.note, 'Dinner');
    expect(updated.spentAt, original.spentAt);
    expect(updated.createdAt, original.createdAt);
    expect(updated.updatedAt, original.updatedAt);
  });

  test('toMap and fromMap round-trip', () {
    final original = buildExpense();
    final restored = Expense.fromMap(original.toMap());

    expect(restored.id, original.id);
    expect(restored.budgetId, original.budgetId);
    expect(restored.categoryId, original.categoryId);
    expect(restored.amount, original.amount);
    expect(restored.note, original.note);
    expect(restored.spentAt, original.spentAt);
    expect(restored.createdAt, original.createdAt);
    expect(restored.updatedAt, original.updatedAt);
  });

  test('fromMap handles null budgetId and note', () {
    final expense = Expense(
      id: 'exp-2',
      categoryId: 'cat-1',
      amount: 5,
      spentAt: spentAt,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
    final restored = Expense.fromMap(expense.toMap());

    expect(restored.budgetId, isNull);
    expect(restored.note, isNull);
  });

  test('toCsvRow follows CsvSchema.expenseColumns order', () {
    final expense = buildExpense();

    expect(expense.toCsvRow(), [
      'exp-1',
      'budget-1',
      'cat-1',
      '42.5',
      'Lunch',
      spentAt.toIso8601String(),
      createdAt.toIso8601String(),
      updatedAt.toIso8601String(),
      '',
    ]);
    expect(CsvSchema.expenseColumns.length, expense.toCsvRow().length);
  });

  test('fromCsvRow round-trips toCsvRow', () {
    final original = buildExpense();
    final restored = Expense.fromCsvRow(original.toCsvRow());

    expect(restored.id, original.id);
    expect(restored.budgetId, original.budgetId);
    expect(restored.categoryId, original.categoryId);
    expect(restored.amount, original.amount);
    expect(restored.note, original.note);
    expect(restored.spentAt, original.spentAt);
    expect(restored.createdAt, original.createdAt);
    expect(restored.updatedAt, original.updatedAt);
  });

  test('fromCsvRow treats empty optional columns as null', () {
    final expense = Expense(
      id: 'exp-3',
      categoryId: 'cat-1',
      amount: 1,
      spentAt: spentAt,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
    final restored = Expense.fromCsvRow(expense.toCsvRow());

    expect(restored.budgetId, isNull);
    expect(restored.note, isNull);
  });

  test('fromCsvRow rejects short rows', () {
    expect(
      () => Expense.fromCsvRow(['exp-1', '', 'cat-1']),
      throwsArgumentError,
    );
  });
}
