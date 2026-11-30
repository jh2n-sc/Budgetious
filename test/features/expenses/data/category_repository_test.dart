import 'dart:io';

import 'package:budgetious/core/csv/csv_schema.dart';
import 'package:budgetious/core/csv/csv_store.dart';
import 'package:budgetious/core/domain/category.dart';
import 'package:budgetious/core/storage/storage_paths.dart';
import 'package:budgetious/features/expenses/data/category_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockCsvStore extends Mock implements CsvStore {}

class MockStoragePaths extends Mock implements StoragePaths {}

void main() {
  late MockCsvStore csvStore;
  late MockStoragePaths storagePaths;
  late CategoryRepository repository;
  late File file;

  final createdAt = DateTime.utc(2026, 1, 1);
  final updatedAt = DateTime.utc(2026, 1, 2);

  setUpAll(() {
    registerFallbackValue(File('fallback.csv'));
    registerFallbackValue(const <Map<String, String>>[]);
  });

  setUp(() {
    csvStore = MockCsvStore();
    storagePaths = MockStoragePaths();
    repository = CategoryRepository(
      csvStore: csvStore,
      storagePaths: storagePaths,
    );
    file = File('/tmp/categories.csv');
    when(() => storagePaths.categoriesFile()).thenAnswer((_) async => file);
  });

  Category buildCategory({
    String id = 'cat-1',
    String name = 'Groceries',
    String icon = 'groceries',
    int colorValue = 0xFF2A6E47,
  }) {
    return Category(
      id: id,
      name: name,
      icon: icon,
      colorValue: colorValue,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }

  Map<String, String> rowFor(Category category) {
    final values = category.toCsvRow();
    return {
      for (var i = 0; i < CsvSchema.categoryColumns.length; i++)
        CsvSchema.categoryColumns[i]: values[i],
    };
  }

  test('fetchCategories maps CSV rows to categories', () async {
    final category = buildCategory();
    when(() => csvStore.readAll(file))
        .thenAnswer((_) async => [rowFor(category)]);

    final result = await repository.fetchCategories();

    expect(result, hasLength(1));
    expect(result.single.id, category.id);
    expect(result.single.name, category.name);
    expect(result.single.icon, 'groceries');
    expect(result.single.colorValue, 0xFF2A6E47);
  });

  test('fetchCategories returns an empty list when store is empty', () async {
    when(() => csvStore.readAll(file)).thenAnswer((_) async => const []);

    expect(await repository.fetchCategories(), isEmpty);
  });

  test('saveCategory appends a new category', () async {
    final existing = buildCategory(id: 'cat-1');
    final added = buildCategory(
      id: 'cat-2',
      name: 'Transport',
      icon: 'transport',
      colorValue: 0xFF3B6FA8,
    );
    when(() => csvStore.readAll(file))
        .thenAnswer((_) async => [rowFor(existing)]);
    when(
      () => csvStore.writeAll(file, CsvSchema.categoryColumns, any()),
    ).thenAnswer((_) async {});

    await repository.saveCategory(added);

    final captured = verify(
      () => csvStore.writeAll(file, CsvSchema.categoryColumns, captureAny()),
    ).captured.single as List<Map<String, String>>;

    expect(captured, hasLength(2));
    expect(captured.map((row) => row['id']), ['cat-1', 'cat-2']);
    expect(captured.last['name'], 'Transport');
    expect(captured.last['icon'], 'transport');
    expect(captured.last['colorValue'], '${0xFF3B6FA8}');
  });

  test('saveCategory upserts an existing category by id', () async {
    final existing = buildCategory(id: 'cat-1');
    final updated = buildCategory(
      id: 'cat-1',
      name: 'Food',
      icon: 'dining',
      colorValue: 0xFFE0A400,
    );
    when(() => csvStore.readAll(file))
        .thenAnswer((_) async => [rowFor(existing)]);
    when(
      () => csvStore.writeAll(file, CsvSchema.categoryColumns, any()),
    ).thenAnswer((_) async {});

    await repository.saveCategory(updated);

    final captured = verify(
      () => csvStore.writeAll(file, CsvSchema.categoryColumns, captureAny()),
    ).captured.single as List<Map<String, String>>;

    expect(captured, hasLength(1));
    expect(captured.single['id'], 'cat-1');
    expect(captured.single['name'], 'Food');
    expect(captured.single['icon'], 'dining');
  });

  test('deleteCategory removes the matching row', () async {
    final keep = buildCategory(id: 'cat-1');
    final remove = buildCategory(id: 'cat-2');
    when(() => csvStore.readAll(file))
        .thenAnswer((_) async => [rowFor(keep), rowFor(remove)]);
    when(
      () => csvStore.writeAll(file, CsvSchema.categoryColumns, any()),
    ).thenAnswer((_) async {});

    await repository.deleteCategory('cat-2');

    final captured = verify(
      () => csvStore.writeAll(file, CsvSchema.categoryColumns, captureAny()),
    ).captured.single as List<Map<String, String>>;

    expect(captured, hasLength(1));
    expect(captured.single['id'], 'cat-1');
  });

  test('deleteCategory on an unknown id writes unchanged data', () async {
    final keep = buildCategory(id: 'cat-1');
    when(() => csvStore.readAll(file)).thenAnswer((_) async => [rowFor(keep)]);
    when(
      () => csvStore.writeAll(file, CsvSchema.categoryColumns, any()),
    ).thenAnswer((_) async {});

    await repository.deleteCategory('missing');

    final captured = verify(
      () => csvStore.writeAll(file, CsvSchema.categoryColumns, captureAny()),
    ).captured.single as List<Map<String, String>>;

    expect(captured, hasLength(1));
    expect(captured.single['id'], 'cat-1');
  });
}
