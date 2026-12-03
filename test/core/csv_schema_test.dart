import 'package:budgetious/core/csv/csv_schema.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('schema version is 7', () {
    expect(CsvSchema.schemaVersion, 7);
  });

  test('deleted record columns match the tombstone layout', () {
    expect(CsvSchema.deletedRecordColumns, [
      'id',
      'tableName',
      'recordId',
      'updatedAt',
    ]);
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
      'title',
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
