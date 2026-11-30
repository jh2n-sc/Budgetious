import 'package:budgetious/core/csv/csv_schema.dart';
import 'package:budgetious/core/csv/csv_store.dart';
import 'package:budgetious/core/storage/storage_paths.dart';

import '../domain/budget_credit.dart';

/// Reads and writes one-time budget credits (`budget_credits.csv`).
class BudgetCreditRepository {
  BudgetCreditRepository({required CsvStore store, required StoragePaths paths})
      : _store = store,
        _paths = paths;

  final CsvStore _store;
  final StoragePaths _paths;

  Future<List<BudgetCredit>> fetchCredits() async {
    final file = await _paths.budgetCreditsFile();
    final rows = await _store.readAll(file);
    return [
      for (final row in rows)
        BudgetCredit.fromCsvRow(
          CsvSchema.budgetCreditColumns
              .map((column) => row[column] ?? '')
              .toList(),
        ),
    ];
  }

  Future<void> saveCredit(BudgetCredit credit) async {
    final file = await _paths.budgetCreditsFile();
    final rows = await _store.readAll(file);
    final byId = <String, Map<String, String>>{
      for (final row in rows)
        if ((row['id'] ?? '').isNotEmpty) row['id']!: row,
    };
    byId[credit.id] = _rowFromCredit(credit);
    await _store.writeAll(
      file,
      CsvSchema.budgetCreditColumns,
      byId.values.toList(),
    );
  }

  Map<String, String> _rowFromCredit(BudgetCredit credit) {
    final values = credit.toCsvRow();
    return {
      for (var i = 0; i < CsvSchema.budgetCreditColumns.length; i++)
        CsvSchema.budgetCreditColumns[i]: values[i],
    };
  }
}
