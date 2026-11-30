import 'dart:io';

import 'package:budgetious/core/csv/csv_schema.dart';
import 'package:budgetious/core/csv/csv_store.dart';
import 'package:budgetious/core/storage/storage_paths.dart';
import 'package:budgetious/features/budgets/data/budget_csv_service.dart';
import 'package:budgetious/features/budgets/data/budget_repository.dart';
import 'package:budgetious/features/budgets/domain/budget.dart';
import 'package:budgetious/features/sync/data/csv_archive_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockStoragePaths extends Mock implements StoragePaths {}

class _FakeArchivePicker implements CsvArchivePicker {
  _FakeArchivePicker({this.files = const [], this.cancelledSave = false});

  final List<File> files;
  final bool cancelledSave;
  final Map<String, String> saved = {};

  @override
  Future<List<File>> pickCsvFiles({String? dialogTitle}) async => files;

  @override
  Future<String?> saveCsv({
    required String fileName,
    required String content,
    String? dialogTitle,
  }) async {
    if (cancelledSave) {
      return null;
    }
    saved[fileName] = content;
    return '/chosen/$fileName';
  }
}

void main() {
  late MockStoragePaths paths;
  late Directory tempDir;
  late File budgetsFile;
  late File expensesFile;
  late File categoriesFile;
  late CsvStore store;

  setUp(() async {
    paths = MockStoragePaths();
    tempDir = await Directory.systemTemp.createTemp('csv_archive_test_');
    budgetsFile = File('${tempDir.path}/budgets.csv');
    expensesFile = File('${tempDir.path}/expenses.csv');
    categoriesFile = File('${tempDir.path}/categories.csv');
    store = CsvStore();

    when(() => paths.budgetsFile()).thenAnswer((_) async => budgetsFile);
    when(() => paths.expensesFile()).thenAnswer((_) async => expensesFile);
    when(() => paths.categoriesFile()).thenAnswer((_) async => categoriesFile);
    when(() => paths.savingsFile())
        .thenAnswer((_) async => File('${tempDir.path}/savings.csv'));
    when(() => paths.goalsFile())
        .thenAnswer((_) async => File('${tempDir.path}/goals.csv'));
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  SyncCsvArchiveService buildService(CsvArchivePicker picker) {
    return SyncCsvArchiveService(
      paths: paths,
      store: store,
      budgetCsv: BudgetCsvService(paths: paths),
      budgets: BudgetRepository(store: store, paths: paths),
      picker: picker,
    );
  }

  final budget = Budget(
    id: 'budget-1',
    name: 'Groceries',
    categoryId: 'cat-1',
    amount: 450.5,
    periodStart: DateTime(2026, 5, 1),
    periodEnd: DateTime(2026, 5, 31),
    createdAt: DateTime(2026, 5, 1, 8),
    updatedAt: DateTime(2026, 5, 2, 8),
  );

  String encodeBudgets(List<Budget> budgets) =>
      BudgetCsvService(paths: paths).encode(budgets);

  group('exportAll', () {
    test('saves each existing local CSV file', () async {
      await budgetsFile.writeAsString(encodeBudgets([budget]));
      await expensesFile.writeAsString(
        'id,budgetId,categoryId,amount,note,spentAt,createdAt,updatedAt\n'
        'expense-1,budget-1,cat-1,12,,2026-05-03,2026-05-03,2026-05-03',
      );
      await categoriesFile.writeAsString(
        '${CsvSchema.categoryColumns.join(',')}\n'
        'cat-1,Food,4283215696,2026-05-01,2026-05-01,category',
      );

      final picker = _FakeArchivePicker();
      final saved = await buildService(picker).exportAll();

      expect(saved, ['budgets.csv', 'expenses.csv', 'categories.csv']);
      expect(picker.saved.keys, containsAll(saved));
      expect(picker.saved['budgets.csv'], encodeBudgets([budget]));
    });

    test('skips missing files and cancelled dialogs', () async {
      await budgetsFile.writeAsString(encodeBudgets([budget]));

      final picker = _FakeArchivePicker(cancelledSave: true);
      final saved = await buildService(picker).exportAll();

      expect(saved, isEmpty);
    });
  });

  group('importAll', () {
    test('imports budgets by header and upserts them', () async {
      final incoming = File('${tempDir.path}/incoming_budgets.csv');
      await incoming.writeAsString(
        encodeBudgets([
          budget,
          budget.copyWith(id: 'budget-2', name: 'Travel'),
        ]),
      );

      final picker = _FakeArchivePicker(files: [incoming]);
      final summary = await buildService(picker).importAll();

      expect(summary.budgets, 2);
      expect(summary.total, 2);
      final rows = await store.readAll(budgetsFile);
      expect(rows, hasLength(2));
      expect(
          rows.map((row) => row['name']), containsAll(['Groceries', 'Travel']));
    });

    test('imports expenses and categories by header', () async {
      final expenses = File('${tempDir.path}/expenses_export.csv');
      await expenses.writeAsString(
        'id,budgetId,categoryId,amount,note,spentAt,createdAt,updatedAt\n'
        'expense-1,budget-1,cat-1,12,coffee,2026-05-03,2026-05-03,2026-05-03',
      );
      final categories = File('${tempDir.path}/categories_export.csv');
      await categories.writeAsString(
        '${CsvSchema.categoryColumns.join(',')}\n'
        'cat-1,Food,4283215696,2026-05-01,2026-05-01,category',
      );

      final picker = _FakeArchivePicker(files: [expenses, categories]);
      final summary = await buildService(picker).importAll();

      expect(summary.expenses, 1);
      expect(summary.categories, 1);
      expect(await store.readAll(expensesFile), hasLength(1));
      expect(await store.readAll(categoriesFile), hasLength(1));
    });

    test('classifies by file name when the header is unknown', () async {
      final budgets = File('${tempDir.path}/my-budgets-backup.csv');
      await budgets.writeAsString(encodeBudgets([budget]));

      final picker = _FakeArchivePicker(files: [budgets]);
      final summary = await buildService(picker).importAll();

      expect(summary.budgets, 1);
    });

    test('counts unrecognized files as skipped', () async {
      final unknown = File('${tempDir.path}/notes.csv');
      await unknown.writeAsString('foo,bar\n1,2');

      final picker = _FakeArchivePicker(files: [unknown]);
      final summary = await buildService(picker).importAll();

      expect(summary.total, 0);
      expect(summary.skipped, 1);
    });
  });
}
