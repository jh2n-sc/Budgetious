import 'package:budgetious/core/csv/csv_schema.dart';
import 'package:budgetious/core/domain/category.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final createdAt = DateTime.utc(2026, 1, 1, 12);
  final updatedAt = DateTime.utc(2026, 1, 2, 12);

  Category buildCategory() => Category(
    id: 'cat-1',
    name: 'Groceries',
    colorValue: 0xFF2A6E47,
    createdAt: createdAt,
    updatedAt: updatedAt,
  );

  test('copyWith updates only the provided fields', () {
    final original = buildCategory();
    final updated = original.copyWith(name: 'Food');

    expect(updated.id, original.id);
    expect(updated.name, 'Food');
    expect(updated.colorValue, original.colorValue);
    expect(updated.createdAt, original.createdAt);
    expect(updated.updatedAt, original.updatedAt);
  });

  test('toMap and fromMap round-trip', () {
    final original = buildCategory();
    final restored = Category.fromMap(original.toMap());

    expect(restored.id, original.id);
    expect(restored.name, original.name);
    expect(restored.colorValue, original.colorValue);
    expect(restored.createdAt, original.createdAt);
    expect(restored.updatedAt, original.updatedAt);
  });

  test('toCsvRow follows CsvSchema.categoryColumns order', () {
    final category = buildCategory();

    expect(category.toCsvRow(), [
      'cat-1',
      'Groceries',
      '${0xFF2A6E47}',
      createdAt.toIso8601String(),
      updatedAt.toIso8601String(),
    ]);
    expect(
      CsvSchema.categoryColumns.length,
      category.toCsvRow().length,
    );
  });

  test('fromCsvRow round-trips toCsvRow', () {
    final original = buildCategory();
    final restored = Category.fromCsvRow(original.toCsvRow());

    expect(restored.id, original.id);
    expect(restored.name, original.name);
    expect(restored.colorValue, original.colorValue);
    expect(restored.createdAt, original.createdAt);
    expect(restored.updatedAt, original.updatedAt);
  });

  test('fromCsvRow rejects short rows', () {
    expect(
      () => Category.fromCsvRow(['cat-1', 'Groceries']),
      throwsArgumentError,
    );
  });
}
