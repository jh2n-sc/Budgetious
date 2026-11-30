import 'dart:io';

import 'package:budgetious/core/storage/storage_paths.dart';
import 'package:budgetious/features/budgets/data/budget_csv_service.dart';
import 'package:budgetious/features/budgets/domain/budget.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockStoragePaths extends Mock implements StoragePaths {}

class _FakePicker implements CsvFilePicker {
  _FakePicker({this.pickResult, this.saveResult = '/tmp/saved.csv'});

  String? pickResult;
  String? saveResult;
  String? savedFileName;
  String? savedContent;
  String? pickedInitialDirectory;
  String? savedInitialDirectory;
  bool pickCancelled = false;

  @override
  Future<String?> pickCsvContent({
    String? dialogTitle,
    String? initialDirectory,
  }) async {
    pickedInitialDirectory = initialDirectory;
    return pickResult;
  }

  @override
  Future<String?> saveCsv({
    required String fileName,
    required String content,
    String? dialogTitle,
    String? initialDirectory,
  }) async {
    savedFileName = fileName;
    savedContent = content;
    savedInitialDirectory = initialDirectory;
    return saveResult;
  }
}

void main() {
  late MockStoragePaths paths;
  late Directory tempDir;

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

  setUp(() async {
    paths = MockStoragePaths();
    tempDir = await Directory.systemTemp.createTemp('budget_csv_test_');
    when(() => paths.importsDir()).thenAnswer((_) async => tempDir);
    when(() => paths.exportsDir()).thenAnswer((_) async => tempDir);
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('encode/decode', () {
    late BudgetCsvService service;

    setUp(() {
      service = BudgetCsvService(paths: paths, picker: _FakePicker());
    });

    test('encode and decode round-trip a budget', () {
      final encoded = service.encode([budget]);
      final decoded = service.decode(encoded);

      expect(decoded, hasLength(1));
      final restored = decoded.single;
      expect(restored.id, budget.id);
      expect(restored.name, budget.name);
      expect(restored.categoryId, budget.categoryId);
      expect(restored.amount, budget.amount);
      expect(restored.periodStart, budget.periodStart);
      expect(restored.periodEnd, budget.periodEnd);
    });

    test('decode accepts rows without a header', () {
      final decoded = service.decode(budget.toCsvRow().join(','));

      expect(decoded.single.id, 'budget-1');
      expect(decoded.single.name, 'Groceries');
    });

    test('decode skips blank rows', () {
      final decoded = service.decode('\n\n');

      expect(decoded, isEmpty);
    });

    test('decode rejects rows missing required values', () {
      expect(
        () => service.decode(
          'id,name,categoryId,amount\n'
          'budget-1,Fun,cat-2,not-a-number',
        ),
        throwsFormatException,
      );
    });

    test('decode fills missing timestamps with a fallback', () {
      final decoded = service.decode(
        'id,name,categoryId,amount\n'
        'budget-9,Fun,cat-2,100',
      );

      expect(decoded.single.id, 'budget-9');
      expect(decoded.single.amount, 100);
      expect(decoded.single.periodStart, isA<DateTime>());
    });
  });

  group('picker flow', () {
    test('exportWithPicker saves to the exports folder with the default name',
        () async {
      final picker = _FakePicker(saveResult: '/chosen/budgets.csv');
      final service = BudgetCsvService(paths: paths, picker: picker);

      final savedPath = await service.exportWithPicker([budget]);

      expect(savedPath, '/chosen/budgets.csv');
      expect(picker.savedFileName, BudgetCsvService.defaultFileName);
      expect(picker.savedContent, service.encode([budget]));
      expect(picker.savedInitialDirectory, tempDir.path);
    });

    test('exportWithPicker returns null when the dialog is cancelled',
        () async {
      final picker = _FakePicker(saveResult: null);
      final service = BudgetCsvService(paths: paths, picker: picker);

      expect(await service.exportWithPicker([budget]), isNull);
      expect(picker.savedContent, isNotNull);
    });

    test('pickImportContent returns the picked file content', () async {
      final picker = _FakePicker(pickResult: 'id,name\nbudget-1,Groceries');
      final service = BudgetCsvService(paths: paths, picker: picker);

      final content = await service.pickImportContent();

      expect(content, 'id,name\nbudget-1,Groceries');
      expect(picker.pickedInitialDirectory, tempDir.path);
    });

    test('pickImportContent returns null when the dialog is cancelled',
        () async {
      final picker = _FakePicker(pickResult: null);
      final service = BudgetCsvService(paths: paths, picker: picker);

      expect(await service.pickImportContent(), isNull);
    });
  });
}
