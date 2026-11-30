import 'package:budgetious/core/csv/csv_schema.dart';
import 'package:budgetious/core/csv/csv_store.dart';
import 'package:budgetious/core/storage/storage_paths.dart';

import '../domain/savings_pot.dart';

/// Reads and writes savings pots (`savings.csv`).
class SavingsRepository {
  SavingsRepository({required CsvStore store, required StoragePaths paths})
      : _store = store,
        _paths = paths;

  final CsvStore _store;
  final StoragePaths _paths;

  Future<List<SavingsPot>> fetchPots() async {
    final file = await _paths.savingsFile();
    final rows = await _store.readAll(file);
    return [
      for (final row in rows)
        SavingsPot.fromCsvRow(
          CsvSchema.savingsColumns.map((column) => row[column] ?? '').toList(),
        ),
    ];
  }

  Future<void> savePot(SavingsPot pot) async {
    final file = await _paths.savingsFile();
    final rows = await _store.readAll(file);
    final byId = <String, Map<String, String>>{
      for (final row in rows)
        if ((row['id'] ?? '').isNotEmpty) row['id']!: row,
    };
    byId[pot.id] = _rowFromPot(pot);
    await _store.writeAll(file, CsvSchema.savingsColumns, byId.values.toList());
  }

  Future<void> deletePot(String id) async {
    final file = await _paths.savingsFile();
    final rows = await _store.readAll(file);
    final remaining = rows.where((row) => (row['id'] ?? '') != id).toList();
    await _store.writeAll(file, CsvSchema.savingsColumns, remaining);
  }

  /// Adds [delta] to a pot's balance. Ignored when no pot has [id].
  Future<void> addAmount(String id, double delta) async {
    final pots = await fetchPots();
    SavingsPot? target;
    for (final pot in pots) {
      if (pot.id == id) {
        target = pot;
        break;
      }
    }
    if (target == null) {
      return;
    }
    await savePot(
      target.copyWith(
        amount: target.amount + delta,
        updatedAt: DateTime.now(),
      ),
    );
  }

  Map<String, String> _rowFromPot(SavingsPot pot) {
    final values = pot.toCsvRow();
    return {
      for (var i = 0; i < CsvSchema.savingsColumns.length; i++)
        CsvSchema.savingsColumns[i]: values[i],
    };
  }
}
