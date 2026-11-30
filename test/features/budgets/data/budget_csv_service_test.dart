import 'dart:io';

import 'package:budgetious/core/storage/storage_paths.dart';
import 'package:budgetious/features/budgets/data/budget_csv_service.dart';
import 'package:budgetious/features/budgets/domain/budget.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockStoragePaths extends Mock implements StoragePaths {}

void main() {
  late MockStoragePaths paths;
  late BudgetCsvService service;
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
    service = BudgetCsvService(paths: paths);
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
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

  test('exportToFile writes a timestamped CSV into the exports folder',
      () async {
    when(() => paths.exportsDir()).thenAnswer((_) async => tempDir);

    final file = await service.exportToFile(
      [budget],
      now: DateTime(2026, 11, 29, 14, 30, 5),
    );

    expect(file.path, endsWith('budgets_20261129_143005.csv'));
    expect(await file.exists(), isTrue);
    expect(await file.readAsString(), service.encode([budget]));
  });

  test('importFiles lists only csv files from the imports folder', () async {
    when(() => paths.importsDir()).thenAnswer((_) async => tempDir);
    await File('${tempDir.path}/a.csv').writeAsString('id,name');
    await File('${tempDir.path}/b.txt').writeAsString('ignore');

    final files = await service.importFiles();

    expect(files, hasLength(1));
    expect(files.single.path, endsWith('a.csv'));
  });
}
