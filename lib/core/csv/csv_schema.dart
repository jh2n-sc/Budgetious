abstract final class CsvSchema {
  static const int schemaVersion = 7;

  /// Tombstones for deleted records, so a delete survives a sync instead of
  /// being resurrected by the remote copy of the row.
  ///
  /// `id` is the composite `'$tableName:$recordId'`; `updatedAt` is the
  /// deletion time and is compared against a row's own `updatedAt` when
  /// merging (`deleted_records.csv` itself is merged on `id`).
  static const List<String> deletedRecordColumns = [
    'id',
    'tableName',
    'recordId',
    'updatedAt',
  ];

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
