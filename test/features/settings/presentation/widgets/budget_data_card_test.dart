import 'package:budgetious/core/csv/csv_schema.dart';
import 'package:budgetious/core/widgets/app_button.dart';
import 'package:budgetious/features/settings/data/backup_service.dart';
import 'package:budgetious/features/settings/domain/app_settings.dart';
import 'package:budgetious/features/settings/presentation/widgets/budget_data_card.dart';
import 'package:budgetious/features/sync/data/csv_archive_service.dart';
import 'package:budgetious/features/sync/data/sync_bundle_codec.dart';
import 'package:budgetious/features/sync/presentation/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeArchiveService implements AppDataArchiveService {
  _FakeArchiveService({
    this.preview,
    this.throwOnPick = false,
  });

  final BundleImportPreview? preview;
  final bool throwOnPick;

  int exportCalls = 0;
  int previewCalls = 0;
  int applyCalls = 0;
  bool? appliedReplace;
  SyncBundle? appliedBundle;

  @override
  Future<String?> exportBundle() async {
    exportCalls++;
    return '/chosen/budgetious-backup-2026-05-01.zip';
  }

  @override
  Future<String?> exportSnapshot(BackupSnapshot snapshot) async =>
      '/chosen/budgetious-snapshot-${snapshot.name}.zip';

  @override
  Future<BundleImportPreview?> pickBundleForPreview() async {
    previewCalls++;
    if (throwOnPick) {
      throw const FormatException('not a zip');
    }
    return preview;
  }

  @override
  Future<BundleImportSummary> applyImportedBundle(
    SyncBundle bundle, {
    bool replaceExisting = false,
  }) async {
    applyCalls++;
    appliedReplace = replaceExisting;
    appliedBundle = bundle;
    return BundleImportSummary(
      counts: {for (final key in bundle.tables.keys) key: 1},
    );
  }
}

void main() {
  SyncBundle sampleBundle({SyncedSettings? settings}) {
    return const SyncBundleCodec().decode(
      const SyncBundleCodec().encode(
        tables: {
          'budgets.csv': (
            headers: CsvSchema.budgetColumns,
            rows: [
              {'id': 'b1', 'name': 'Groceries'},
              {'id': 'b2', 'name': 'Travel'},
            ],
          ),
          'expenses.csv': (
            headers: CsvSchema.expenseColumns,
            rows: [
              {'id': 'e1', 'amount': '12'},
            ],
          ),
        },
        exportedAt: DateTime.utc(2026, 5, 1),
        settings: settings,
      ),
    );
  }

  BundleImportPreview samplePreview({SyncedSettings? settings}) {
    final bundle = sampleBundle(settings: settings);
    return BundleImportPreview(
      bundle: bundle,
      rowCounts: {
        for (final entry in bundle.tables.entries)
          entry.key: entry.value.length,
      },
    );
  }

  Future<void> pumpCard(
    WidgetTester tester,
    _FakeArchiveService service,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDataArchiveServiceProvider.overrideWithValue(service)],
        child: const MaterialApp(
          home: Scaffold(body: BudgetDataCard()),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('renders the App data title and both buttons', (tester) async {
    await pumpCard(tester, _FakeArchiveService());

    expect(find.text('App data'), findsOneWidget);
    expect(find.text('Import ZIP'), findsOneWidget);
    expect(find.text('Export ZIP'), findsOneWidget);
  });

  testWidgets('both buttons are expanded and evenly sized', (tester) async {
    await pumpCard(tester, _FakeArchiveService());

    final buttons =
        tester.widgetList<AppButton>(find.byType(AppButton)).toList();
    expect(buttons, hasLength(2));
    expect(buttons.every((button) => button.expanded), isTrue);

    final importRow = find.ancestor(
      of: find.text('Import ZIP'),
      matching: find.byType(Expanded),
    );
    final exportRow = find.ancestor(
      of: find.text('Export ZIP'),
      matching: find.byType(Expanded),
    );
    expect(importRow, findsWidgets);
    expect(exportRow, findsWidgets);
  });

  testWidgets('Export ZIP calls the service and reports the path',
      (tester) async {
    final service = _FakeArchiveService();
    await pumpCard(tester, service);

    await tester.tap(find.text('Export ZIP'));
    await tester.pumpAndSettle();

    expect(service.exportCalls, 1);
    expect(
      find.textContaining('Exported app data to'),
      findsOneWidget,
    );
  });

  testWidgets('Import ZIP opens a preview dialog with row counts',
      (tester) async {
    final service = _FakeArchiveService(preview: samplePreview());
    await pumpCard(tester, service);

    await tester.tap(find.text('Import ZIP'));
    await tester.pumpAndSettle();

    expect(service.previewCalls, 1);
    expect(find.text('Import app data'), findsOneWidget);
    expect(find.text('Budgets'), findsOneWidget);
    expect(find.text('Expenses'), findsOneWidget);
    expect(find.text('2'), findsOneWidget); // budgets row count
    expect(find.text('Merge'), findsOneWidget);
    expect(find.text('Replace'), findsOneWidget);
  });

  testWidgets('confirming with Merge applies a merged import', (tester) async {
    final service = _FakeArchiveService(preview: samplePreview());
    await pumpCard(tester, service);

    await tester.tap(find.text('Import ZIP'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Import'));
    await tester.pumpAndSettle();

    expect(service.applyCalls, 1);
    expect(service.appliedReplace, isFalse);
    expect(find.textContaining('Imported app data'), findsOneWidget);
  });

  testWidgets('selecting Replace applies a replacing import', (tester) async {
    final service = _FakeArchiveService(preview: samplePreview());
    await pumpCard(tester, service);

    await tester.tap(find.text('Import ZIP'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Replace'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Import'));
    await tester.pumpAndSettle();

    expect(service.appliedReplace, isTrue);
  });

  testWidgets('cancelling the preview applies nothing', (tester) async {
    final service = _FakeArchiveService(preview: samplePreview());
    await pumpCard(tester, service);

    await tester.tap(find.text('Import ZIP'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(service.applyCalls, 0);
  });

  testWidgets('a corrupt ZIP surfaces an error and does not open the dialog',
      (tester) async {
    final service = _FakeArchiveService(throwOnPick: true);
    await pumpCard(tester, service);

    await tester.tap(find.text('Import ZIP'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Could not read ZIP'), findsOneWidget);
    expect(find.text('Import app data'), findsNothing);
  });

  testWidgets('cancelled picker opens no dialog', (tester) async {
    final service = _FakeArchiveService(preview: null);
    await pumpCard(tester, service);

    await tester.tap(find.text('Import ZIP'));
    await tester.pumpAndSettle();

    expect(service.applyCalls, 0);
    expect(find.text('Import app data'), findsNothing);
  });

  testWidgets('the preview lists the bundle settings when present',
      (tester) async {
    final service = _FakeArchiveService(
      preview: samplePreview(
        settings: const SyncedSettings(currencyCode: 'EUR', monthStartDay: 25),
      ),
    );
    await pumpCard(tester, service);

    await tester.tap(find.text('Import ZIP'));
    await tester.pumpAndSettle();

    expect(find.text('Currency'), findsOneWidget);
    expect(find.text('EUR'), findsOneWidget);
    expect(find.text('Month start day'), findsOneWidget);
    expect(find.text('Day 25'), findsOneWidget);
    // The table row counts stay visible next to the settings preview.
    expect(find.text('Budgets'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
  });

  testWidgets('a legacy ZIP without settings shows no settings preview',
      (tester) async {
    final service = _FakeArchiveService(preview: samplePreview());
    await pumpCard(tester, service);

    await tester.tap(find.text('Import ZIP'));
    await tester.pumpAndSettle();

    expect(find.text('Currency'), findsNothing);
    expect(find.text('Month start day'), findsNothing);
    expect(find.text('Budgets'), findsOneWidget);
  });
}
