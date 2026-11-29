abstract final class CsvSchema {
  static const int schemaVersion = 1;

  static const List<String> budgetColumns = [
    'id',
    'name',
    'categoryId',
    'amount',
    'periodStart',
    'periodEnd',
    'createdAt',
    'updatedAt',
  ];

  static const List<String> expenseColumns = [
    'id',
    'budgetId',
    'categoryId',
    'amount',
    'note',
    'spentAt',
    'createdAt',
    'updatedAt',
  ];

  static const List<String> categoryColumns = [
    'id',
    'name',
    'colorValue',
    'createdAt',
    'updatedAt',
  ];
}
