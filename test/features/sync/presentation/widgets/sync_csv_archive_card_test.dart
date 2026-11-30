import 'dart:io';

import 'package:budgetious/core/csv/csv_store.dart';
import 'package:budgetious/core/storage/storage_paths.dart';
import 'package:budgetious/features/budgets/data/budget_csv_service.dart';
import 'package:budgetious/features/budgets/data/budget_repository.dart';
import 'package:budgetious/features/sync/data/csv_archive_service.dart';
import 'package:budgetious/features/sync/presentation/providers.dart';
import 'package:budgetious/features/sync/presentation/widgets/sync_csv_archive_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeArchiveService extends SyncCsvArchiveService {
  _FakeArchiveService({
    this.exported = const [],
    this.summary = const CsvImportSummary(),
  }) : super(
          paths: StoragePaths(),
          store: CsvStore(),
          budgetCsv: BudgetCsvService(paths: StoragePaths()),
          budgets: BudgetRepository(store: CsvStore(), paths: StoragePaths()),
          picker: _NoopPicker(),
        );

  final List<String> exported;
  final CsvImportSummary summary;
  int exportCalls = 0;
  int importCalls = 0;

  @override
  Future<List<String>> exportAll() async {
    exportCalls++;
    return exported;
  }

  @override
  Future<CsvImportSummary> importAll() async {
    importCalls++;
    return summary;
  }
}

class _NoopPicker implements CsvArchivePicker {
  @override
  Future<List<File>> pickCsvFiles({String? dialogTitle}) async => const [];

  @override
  Future<String?> saveCsv({
    required String fileName,
    required String content,
    String? dialogTitle,
  }) async =>
      null;
}

void main() {
  Future<_FakeArchiveService> pumpCard(
    WidgetTester tester,
    _FakeArchiveService service,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [syncCsvArchiveServiceProvider.overrideWithValue(service)],
        child: const MaterialApp(
          home: Scaffold(body: SyncCsvArchiveCard()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return service;
  }

  testWidgets('renders Import and Export actions', (tester) async {
    await pumpCard(tester, _FakeArchiveService());

    expect(find.text('CSV files'), findsOneWidget);
    expect(find.text('Import'), findsOneWidget);
    expect(find.text('Export'), findsOneWidget);
  });

  testWidgets('Export calls the service and reports saved files',
      (tester) async {
    final service = await pumpCard(
      tester,
      _FakeArchiveService(exported: ['budgets.csv']),
    );

    await tester.tap(find.text('Export'));
    await tester.pumpAndSettle();

    expect(service.exportCalls, 1);
    expect(find.textContaining('Exported budgets.csv'), findsOneWidget);
  });

  testWidgets('Export with nothing to save reports it', (tester) async {
    await pumpCard(tester, _FakeArchiveService(exported: const []));

    await tester.tap(find.text('Export'));
    await tester.pumpAndSettle();

    expect(find.text('Nothing exported.'), findsOneWidget);
  });

  testWidgets('Import calls the service and reports a summary', (tester) async {
    final service = await pumpCard(
      tester,
      _FakeArchiveService(
        summary: const CsvImportSummary(budgets: 2, expenses: 1),
      ),
    );

    await tester.tap(find.text('Import'));
    await tester.pumpAndSettle();

    expect(service.importCalls, 1);
    expect(
      find.text('Imported 2 budget(s), 1 expense(s)'),
      findsOneWidget,
    );
  });

  testWidgets('Import with no files selected reports it', (tester) async {
    await pumpCard(tester, _FakeArchiveService());

    await tester.tap(find.text('Import'));
    await tester.pumpAndSettle();

    expect(find.text('No CSV files selected.'), findsOneWidget);
  });
}
