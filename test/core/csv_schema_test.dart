import 'package:budgetious/core/csv/csv_schema.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('schema version is 4', () {
    expect(CsvSchema.schemaVersion, 4);
  });

  test('budget columns match the canonical layout', () {
    expect(CsvSchema.budgetColumns, [
      'id',
      'name',
      'categoryId',
      'amount',
      'periodStart',
      'periodEnd',
      'createdAt',
      'updatedAt',
      'type',
    ]);
  });

  test('expense columns match the canonical layout', () {
    expect(CsvSchema.expenseColumns, [
      'id',
      'budgetId',
      'categoryId',
      'amount',
      'note',
      'spentAt',
      'createdAt',
      'updatedAt',
    ]);
  });

  test('category columns match the canonical layout', () {
    expect(CsvSchema.categoryColumns, [
      'id',
      'name',
      'colorValue',
      'createdAt',
      'updatedAt',
      'icon',
    ]);
  });

  test('v1 category columns remain available for migration', () {
    expect(CsvSchema.categoryColumnsV1, [
      'id',
      'name',
      'colorValue',
      'createdAt',
      'updatedAt',
    ]);
  });
}
