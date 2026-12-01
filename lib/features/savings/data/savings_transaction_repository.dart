import 'dart:io';

import 'package:budgetious/core/csv/csv_schema.dart';
import 'package:budgetious/core/csv/csv_store.dart';
import 'package:budgetious/core/storage/storage_paths.dart';

import '../domain/savings_transaction.dart';

/// Appends and reads timestamped savings transactions
/// (`savings_transactions.csv`), analogous to `budget_credits.csv`.
class SavingsTransactionRepository {
  SavingsTransactionRepository(
      {required CsvStore store, required StoragePaths paths})
      : _store = store,
        _paths = paths;

  final CsvStore _store;
  final StoragePaths _paths;

  Future<File> _file() async {
    final dir = await _paths.dataDir();
    return File(
      '${dir.path}${Platform.pathSeparator}savings_transactions.csv',
    );
  }

  /// Appends [transaction] as a new row. Existing rows are never rewritten.
  Future<void> append(SavingsTransaction transaction) async {
    final file = await _file();
    final rows = await _store.readAll(file);
    rows.add(_rowFromTransaction(transaction));
    await _store.writeAll(
      file,
      CsvSchema.savingsTransactionColumns,
      rows,
    );
  }

  /// All transactions, newest first.
  Future<List<SavingsTransaction>> fetchTransactions() async {
    final file = await _file();
    final rows = await _store.readAll(file);
    final transactions = [
      for (final row in rows)
        SavingsTransaction.fromCsvRow(
          CsvSchema.savingsTransactionColumns
              .map((column) => row[column] ?? '')
              .toList(),
        ),
    ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return transactions;
  }

  Map<String, String> _rowFromTransaction(SavingsTransaction transaction) {
    final values = transaction.toCsvRow();
    return {
      for (var i = 0; i < CsvSchema.savingsTransactionColumns.length; i++)
        CsvSchema.savingsTransactionColumns[i]: values[i],
    };
  }
}
