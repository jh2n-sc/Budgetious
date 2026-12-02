abstract final class CsvSchema {
  static const int schemaVersion = 6;

  static const List<String> budgetColumns = [
    'id',
    'name',
    'categoryId',
    'amount',
    'periodStart',
    'periodEnd',
    'createdAt',
    'updatedAt',
    'type',
  ];

  static const List<String> savingsColumns = [
    'id',
    'name',
    'amount',
    'createdAt',
    'updatedAt',
    'colorValue',
    'icon',
  ];

  static const List<String> leftoverColumns = [
    'id',
    'month',
    'available',
    'createdAt',
    'updatedAt',
  ];

  static const List<String> budgetCreditColumns = [
    'id',
    'budgetId',
    'month',
    'amount',
    'createdAt',
  ];

  static const List<String> savingsTransactionColumns = [
    'id',
    'potId',
    'amount',
    'note',
    'createdAt',
  ];

  static const List<String> goalColumns = [
    'id',
    'month',
    'amount',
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
    'title',
  ];

  static const List<String> categoryColumnsV1 = [
    'id',
    'name',
    'colorValue',
    'createdAt',
    'updatedAt',
  ];

  static const List<String> categoryColumns = [
    ...categoryColumnsV1,
    'icon',
  ];
}
