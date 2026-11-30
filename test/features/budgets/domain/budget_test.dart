import 'package:budgetious/core/csv/csv_schema.dart';
import 'package:budgetious/features/budgets/domain/budget.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final createdAt = DateTime.utc(2026, 1, 1, 8);
  final updatedAt = DateTime.utc(2026, 1, 2, 8);

  Budget buildBudget() => Budget(
        id: 'budget-1',
        name: 'Groceries',
        categoryId: 'cat-1',
        amount: 450.5,
        periodStart: DateTime.utc(2026, 1, 1),
        periodEnd: DateTime.utc(2026, 1, 31),
        createdAt: createdAt,
        updatedAt: updatedAt,
      );

  test('copyWith updates only the provided fields', () {
    final original = buildBudget();
    final updated = original.copyWith(name: 'Food', amount: 600);

    expect(updated.id, original.id);
    expect(updated.name, 'Food');
    expect(updated.categoryId, original.categoryId);
    expect(updated.amount, 600);
    expect(updated.periodStart, original.periodStart);
    expect(updated.periodEnd, original.periodEnd);
    expect(updated.createdAt, createdAt);
    expect(updated.updatedAt, updatedAt);
  });

  test('toMap and fromMap round-trip', () {
    final original = buildBudget();
    final restored = Budget.fromMap(original.toMap());

    expect(restored.id, original.id);
    expect(restored.name, original.name);
    expect(restored.categoryId, original.categoryId);
    expect(restored.amount, original.amount);
    expect(restored.periodStart, original.periodStart);
    expect(restored.periodEnd, original.periodEnd);
    expect(restored.createdAt, original.createdAt);
    expect(restored.updatedAt, original.updatedAt);
  });

  test('toCsvRow follows CsvSchema.budgetColumns order', () {
    final budget = buildBudget();

    expect(budget.toCsvRow(), [
      'budget-1',
      'Groceries',
      'cat-1',
      '450.5',
      DateTime.utc(2026, 1, 1).toIso8601String(),
      DateTime.utc(2026, 1, 31).toIso8601String(),
      createdAt.toIso8601String(),
      updatedAt.toIso8601String(),
      'monthly',
    ]);
    expect(CsvSchema.budgetColumns.length, budget.toCsvRow().length);
  });

  test('fromCsvRow round-trips toCsvRow', () {
    final original = buildBudget();
    final restored = Budget.fromCsvRow(original.toCsvRow());

    expect(restored.id, original.id);
    expect(restored.name, original.name);
    expect(restored.categoryId, original.categoryId);
    expect(restored.amount, original.amount);
    expect(restored.periodStart, original.periodStart);
    expect(restored.periodEnd, original.periodEnd);
    expect(restored.createdAt, original.createdAt);
    expect(restored.updatedAt, original.updatedAt);
  });

  test('fromCsvRow rejects short rows', () {
    expect(
      () => Budget.fromCsvRow(['budget-1', 'Groceries']),
      throwsArgumentError,
    );
  });

  test('fromCsvRow defaults legacy 8-column rows to monthly', () {
    final legacy = buildBudget().toCsvRow().sublist(0, 8);
    final budget = Budget.fromCsvRow(legacy);

    expect(budget.type, BudgetType.monthly);
  });

  test('type round-trips through CSV for off-budget budgets', () {
    final offBudget = buildBudget().copyWith(type: BudgetType.offBudget);

    expect(offBudget.toCsvRow().last, 'offBudget');
    expect(Budget.fromCsvRow(offBudget.toCsvRow()).type, BudgetType.offBudget);
  });
}
