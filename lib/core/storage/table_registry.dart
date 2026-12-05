import 'dart:io';

import 'package:budgetious/core/csv/csv_schema.dart';
import 'package:budgetious/core/storage/storage_paths.dart';

/// One local CSV file that the app reads, writes, backs up and syncs.
///
/// [headers] is the canonical column order taken from [CsvSchema]; [resolve]
/// maps the file name to its on-disk location through [StoragePaths].
class DataTableSpec {
  const DataTableSpec({
    required this.fileName,
    required this.displayLabel,
    required this.headers,
    this.isTombstone = false,
  });

  final String fileName;
  final String displayLabel;
  final List<String> headers;

  /// `true` for `deleted_records.csv`: it holds delete markers rather than
  /// user-visible rows and is always merged before the other tables.
  final bool isTombstone;

  Future<File> resolve(StoragePaths paths) => paths.fileFor(fileName);
}

/// Tombstones for deleted rows; synced so deletes propagate between devices.
const String deletedRecordsFileName = 'deleted_records.csv';

/// Every local CSV table the app owns, in the order they are synced, backed up
/// and listed in the ZIP import preview.
const List<DataTableSpec> appDataTables = [
  DataTableSpec(
    fileName: 'budgets.csv',
    displayLabel: 'Budgets',
    headers: CsvSchema.budgetColumns,
  ),
  DataTableSpec(
    fileName: 'expenses.csv',
    displayLabel: 'Expenses',
    headers: CsvSchema.expenseColumns,
  ),
  DataTableSpec(
    fileName: 'categories.csv',
    displayLabel: 'Categories',
    headers: CsvSchema.categoryColumns,
  ),
  DataTableSpec(
    fileName: 'savings.csv',
    displayLabel: 'Savings pots',
    headers: CsvSchema.savingsColumns,
  ),
  DataTableSpec(
    fileName: 'savings_transactions.csv',
    displayLabel: 'Savings history',
    headers: CsvSchema.savingsTransactionColumns,
  ),
  DataTableSpec(
    fileName: 'goals.csv',
    displayLabel: 'Goals',
    headers: CsvSchema.goalColumns,
  ),
  DataTableSpec(
    fileName: 'leftovers.csv',
    displayLabel: 'Leftover pool',
    headers: CsvSchema.leftoverColumns,
  ),
  DataTableSpec(
    fileName: 'budget_credits.csv',
    displayLabel: 'Budget credits',
    headers: CsvSchema.budgetCreditColumns,
  ),
  DataTableSpec(
    fileName: deletedRecordsFileName,
    displayLabel: 'Deleted records',
    headers: CsvSchema.deletedRecordColumns,
    isTombstone: true,
  ),
];

/// The human-readable name for [fileName], falling back to the file name itself
/// so an unknown table never renders as an empty label.
String tableDisplayLabel(String fileName) {
  for (final table in appDataTables) {
    if (table.fileName == fileName) {
      return table.displayLabel;
    }
  }
  return fileName;
}
