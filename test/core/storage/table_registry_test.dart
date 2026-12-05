import 'dart:io';

import 'package:budgetious/core/csv/csv_schema.dart';
import 'package:budgetious/core/storage/storage_paths.dart';
import 'package:budgetious/core/storage/table_registry.dart';
import 'package:flutter_test/flutter_test.dart';

/// A [StoragePaths] rooted in a throwaway directory.
class _TempStoragePaths extends StoragePaths {
  _TempStoragePaths(this.root);

  final Directory root;

  @override
  Future<Directory> dataDir() async => root;
}

void main() {
  group('appDataTables', () {
    test('registers all nine local CSV tables', () {
      expect(
        appDataTables.map((table) => table.fileName),
        [
          'budgets.csv',
          'expenses.csv',
          'categories.csv',
          'savings.csv',
          'savings_transactions.csv',
          'goals.csv',
          'leftovers.csv',
          'budget_credits.csv',
          'deleted_records.csv',
        ],
      );
      expect(appDataTables, hasLength(9));
    });

    test('uses unique file names', () {
      final names = appDataTables.map((table) => table.fileName).toList();
      expect(names.toSet(), hasLength(names.length));
    });

    test('gives every table non-empty headers and a display label', () {
      for (final table in appDataTables) {
        expect(
          table.headers,
          isNotEmpty,
          reason: '${table.fileName} has no headers',
        );
        expect(
          table.headers.every((header) => header.trim().isNotEmpty),
          isTrue,
          reason: '${table.fileName} has a blank header',
        );
        expect(
          table.displayLabel.trim(),
          isNotEmpty,
          reason: '${table.fileName} has no label',
        );
        expect(table.displayLabel, isNot(table.fileName));
      }
    });

    test('carries the canonical CsvSchema columns', () {
      final headers = {
        for (final table in appDataTables) table.fileName: table.headers,
      };
      expect(headers['budgets.csv'], CsvSchema.budgetColumns);
      expect(headers['expenses.csv'], CsvSchema.expenseColumns);
      expect(headers['categories.csv'], CsvSchema.categoryColumns);
      expect(headers['savings.csv'], CsvSchema.savingsColumns);
      expect(
        headers['savings_transactions.csv'],
        CsvSchema.savingsTransactionColumns,
      );
      expect(headers['goals.csv'], CsvSchema.goalColumns);
      expect(headers['leftovers.csv'], CsvSchema.leftoverColumns);
      expect(headers['budget_credits.csv'], CsvSchema.budgetCreditColumns);
      expect(
        headers[deletedRecordsFileName],
        CsvSchema.deletedRecordColumns,
      );
    });

    test('marks only deleted_records.csv as a tombstone table', () {
      for (final table in appDataTables) {
        expect(
          table.isTombstone,
          table.fileName == deletedRecordsFileName,
          reason: '${table.fileName} has the wrong isTombstone flag',
        );
      }
    });
  });

  group('tableDisplayLabel', () {
    test('maps known file names to human-readable labels', () {
      expect(tableDisplayLabel('budgets.csv'), 'Budgets');
      expect(tableDisplayLabel('savings.csv'), 'Savings pots');
      expect(tableDisplayLabel('savings_transactions.csv'), 'Savings history');
      expect(tableDisplayLabel('leftovers.csv'), 'Leftover pool');
      expect(tableDisplayLabel(deletedRecordsFileName), 'Deleted records');
    });

    test('falls back to the file name for unknown tables', () {
      expect(tableDisplayLabel('unknown.csv'), 'unknown.csv');
    });
  });

  group('StoragePaths.syncedFiles', () {
    late Directory root;

    setUp(() async {
      root = await Directory.systemTemp.createTemp('budgetious_tables_test');
    });

    tearDown(() async {
      if (await root.exists()) {
        await root.delete(recursive: true);
      }
    });

    test('resolves every registered table inside the data directory', () async {
      final paths = _TempStoragePaths(root);

      final files = await paths.syncedFiles();

      expect(files, hasLength(appDataTables.length));
      expect(
        files.map((file) => file.uri.pathSegments.last),
        appDataTables.map((table) => table.fileName),
      );
      for (final file in files) {
        expect(file.parent.path, root.path);
      }
    });

    test('fileFor resolves the same location as the named helpers', () async {
      final paths = _TempStoragePaths(root);

      for (final table in appDataTables) {
        final resolved = await table.resolve(paths);
        expect(
          resolved.path,
          '${root.path}${Platform.pathSeparator}${table.fileName}',
        );
      }
      expect((await paths.budgetsFile()).path,
          (await paths.fileFor('budgets.csv')).path);
      expect(
        (await paths.deletedRecordsFile()).path,
        (await paths.fileFor(deletedRecordsFileName)).path,
      );
    });
  });
}
