import 'package:budgetious/core/csv/csv_schema.dart';
import 'package:budgetious/core/csv/csv_store.dart';
import 'package:budgetious/core/domain/category.dart';
import 'package:budgetious/core/storage/storage_paths.dart';

class CategoryRepository {
  CategoryRepository({
    required CsvStore csvStore,
    required StoragePaths storagePaths,
  }) : _csvStore = csvStore,
       _storagePaths = storagePaths;

  final CsvStore _csvStore;
  final StoragePaths _storagePaths;

  Future<List<Category>> fetchCategories() async {
    final file = await _storagePaths.categoriesFile();
    final rows = await _csvStore.readAll(file);
    return rows.map((row) {
      final values = CsvSchema.categoryColumns
          .map((column) => row[column] ?? '')
          .toList(growable: false);
      return Category.fromCsvRow(values);
    }).toList(growable: false);
  }
}
