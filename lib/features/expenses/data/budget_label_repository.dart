import 'package:budgetious/core/csv/csv_store.dart';
import 'package:budgetious/core/storage/storage_paths.dart';

class BudgetLabelRepository {
  BudgetLabelRepository({
    required CsvStore csvStore,
    required StoragePaths storagePaths,
  }) : _csvStore = csvStore,
       _storagePaths = storagePaths;

  final CsvStore _csvStore;
  final StoragePaths _storagePaths;

  Future<Map<String, String>> fetchBudgetLabels() async {
    final file = await _storagePaths.budgetsFile();
    final rows = await _csvStore.readAll(file);

    return {
      for (final row in rows)
        if ((row['id'] ?? '').isNotEmpty)
          row['id']!: row['name'] ?? '',
    };
  }
}
