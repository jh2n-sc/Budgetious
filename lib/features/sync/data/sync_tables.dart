import 'dart:io';

import 'package:budgetious/core/csv/csv_schema.dart';
import 'package:budgetious/core/storage/storage_paths.dart';

/// One local CSV file that participates in cloud sync and whole-app backups.
///
/// [headers] is the canonical column order and [resolve] maps the file name to
/// its on-disk location through [StoragePaths].
class SyncTable {
  const SyncTable({
    required this.fileName,
    required this.headers,
    required this.resolve,
  });

  final String fileName;
  final List<String> headers;
  final Future<File> Function(StoragePaths paths) resolve;
}

Future<File> _budgetsFile(StoragePaths paths) => paths.budgetsFile();
Future<File> _expensesFile(StoragePaths paths) => paths.expensesFile();
Future<File> _categoriesFile(StoragePaths paths) => paths.categoriesFile();
Future<File> _savingsFile(StoragePaths paths) => paths.savingsFile();
Future<File> _savingsTransactionsFile(StoragePaths paths) =>
    paths.savingsTransactionsFile();
Future<File> _goalsFile(StoragePaths paths) => paths.goalsFile();
Future<File> _leftoversFile(StoragePaths paths) => paths.leftoversFile();
Future<File> _budgetCreditsFile(StoragePaths paths) =>
    paths.budgetCreditsFile();
Future<File> _deletedRecordsFile(StoragePaths paths) =>
    paths.deletedRecordsFile();

/// Tombstones for deleted rows. Always merged before the other tables so a
/// delete in one device wins over a stale row in the other.
const String deletedRecordsFileName = 'deleted_records.csv';

/// The nine CSV tables synced via `budgetious_sync.zip` and bundled by the
/// whole-app import/export card.
///
/// `deleted_records.csv` is first in spirit: sync and import merge it before
/// every other table so tombstones suppress re-inserted rows.
const List<SyncTable> syncedTables = [
  SyncTable(
    fileName: 'budgets.csv',
    headers: CsvSchema.budgetColumns,
    resolve: _budgetsFile,
  ),
  SyncTable(
    fileName: 'expenses.csv',
    headers: CsvSchema.expenseColumns,
    resolve: _expensesFile,
  ),
  SyncTable(
    fileName: 'categories.csv',
    headers: CsvSchema.categoryColumns,
    resolve: _categoriesFile,
  ),
  SyncTable(
    fileName: 'savings.csv',
    headers: CsvSchema.savingsColumns,
    resolve: _savingsFile,
  ),
  SyncTable(
    fileName: 'savings_transactions.csv',
    headers: CsvSchema.savingsTransactionColumns,
    resolve: _savingsTransactionsFile,
  ),
  SyncTable(
    fileName: 'goals.csv',
    headers: CsvSchema.goalColumns,
    resolve: _goalsFile,
  ),
  SyncTable(
    fileName: 'leftovers.csv',
    headers: CsvSchema.leftoverColumns,
    resolve: _leftoversFile,
  ),
  SyncTable(
    fileName: 'budget_credits.csv',
    headers: CsvSchema.budgetCreditColumns,
    resolve: _budgetCreditsFile,
  ),
  SyncTable(
    fileName: deletedRecordsFileName,
    headers: CsvSchema.deletedRecordColumns,
    resolve: _deletedRecordsFile,
  ),
];
