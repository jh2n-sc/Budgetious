import 'package:budgetious/core/csv/csv_schema.dart';
import 'package:budgetious/core/csv/csv_store.dart';
import 'package:budgetious/core/csv/deletion_tracker.dart';
import 'package:budgetious/core/domain/category.dart';
import 'package:budgetious/core/storage/storage_paths.dart';

/// File name used for this table's tombstones in `deleted_records.csv`.
const String _categoriesTable = 'categories.csv';

class CategoryRepository {
  CategoryRepository({
    required CsvStore csvStore,
    required StoragePaths storagePaths,
  })  : _csvStore = csvStore,
        _storagePaths = storagePaths;

  final CsvStore _csvStore;
  final StoragePaths _storagePaths;

  DeletionTracker get _tracker =>
      DeletionTracker(store: _csvStore, paths: _storagePaths);

  Future<List<Category>> fetchCategories() async {
    final file = await _storagePaths.categoriesFile();
    final rows = await _csvStore.readAll(file);
    return rows.map((row) => _categoryFromRow(row)).toList(growable: false);
  }

  /// Upserts a category by id. New ids are appended, existing ids replaced.
  Future<void> saveCategory(Category category) async {
    final categories = await fetchCategories();
    final updated = <Category>[];
    var replaced = false;

    for (final existing in categories) {
      if (existing.id == category.id) {
        updated.add(category);
        replaced = true;
      } else {
        updated.add(existing);
      }
    }

    if (!replaced) {
      updated.add(category);
    }

    await _writeAll(updated);
    // Re-saving a category clears any tombstone from an earlier delete.
    await _tracker.clearDeletion(
      tableName: _categoriesTable,
      recordId: category.id,
    );
  }

  Future<void> deleteCategory(String id) async {
    final categories = await fetchCategories();
    final remaining = categories
        .where((category) => category.id != id)
        .toList(growable: false);
    await _writeAll(remaining);
    // Tombstone the delete so a sync cannot re-insert the remote copy.
    await _tracker.recordDeletion(tableName: _categoriesTable, recordId: id);
  }

  Future<void> _writeAll(List<Category> categories) async {
    final file = await _storagePaths.categoriesFile();
    final rows = categories.map(_categoryToRow).toList(growable: false);
    await _csvStore.writeAll(file, CsvSchema.categoryColumns, rows);
  }

  Category _categoryFromRow(Map<String, String> row) {
    final values = CsvSchema.categoryColumns
        .map((column) => row[column] ?? '')
        .toList(growable: false);
    return Category.fromCsvRow(values);
  }

  Map<String, String> _categoryToRow(Category category) {
    final values = category.toCsvRow();
    return {
      for (var i = 0; i < CsvSchema.categoryColumns.length; i++)
        CsvSchema.categoryColumns[i]: values[i],
    };
  }
}
