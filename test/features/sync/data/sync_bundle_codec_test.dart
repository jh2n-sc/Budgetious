import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:budgetious/core/csv/csv_schema.dart';
import 'package:budgetious/features/settings/domain/app_settings.dart';
import 'package:budgetious/features/sync/data/sync_bundle_codec.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const codec = SyncBundleCodec();

  Map<String, ({List<String> headers, List<Map<String, String>> rows})>
      sampleTables() {
    return {
      'budgets.csv': (
        headers: CsvSchema.budgetColumns,
        rows: [
          {'id': 'b1', 'name': 'Groceries', 'amount': '450'},
        ],
      ),
      'expenses.csv': (
        headers: CsvSchema.expenseColumns,
        rows: [
          {'id': 'e1', 'amount': '12'},
        ],
      ),
      'categories.csv': (
        headers: CsvSchema.categoryColumns,
        rows: [
          {'id': 'c1', 'name': 'Food'},
        ],
      ),
      'savings.csv': (
        headers: CsvSchema.savingsColumns,
        rows: [
          {'id': 's1', 'name': 'Holiday'},
        ],
      ),
      'savings_transactions.csv': (
        headers: CsvSchema.savingsTransactionColumns,
        rows: [
          {'id': 't1', 'potId': 's1', 'amount': '20'},
        ],
      ),
      'goals.csv': (
        headers: CsvSchema.goalColumns,
        rows: [
          {'id': 'g1', 'month': '2026-05', 'amount': '500'},
        ],
      ),
      'leftovers.csv': (
        headers: CsvSchema.leftoverColumns,
        rows: [
          {'id': 'l1', 'month': '2026-05', 'available': '30'},
        ],
      ),
      'budget_credits.csv': (
        headers: CsvSchema.budgetCreditColumns,
        rows: [
          {'id': 'bc1', 'budgetId': 'b1', 'amount': '5'},
        ],
      ),
    };
  }

  test('round-trips all eight tables through a ZIP', () {
    final exportedAt = DateTime.utc(2026, 5, 1, 12);
    final bytes = codec.encode(tables: sampleTables(), exportedAt: exportedAt);

    final bundle = codec.decode(bytes);

    expect(bundle.bundleVersion, SyncBundleCodec.currentBundleVersion);
    expect(bundle.schemaVersion, CsvSchema.schemaVersion);
    expect(bundle.exportedAt, exportedAt);
    expect(bundle.tables.keys, containsAll(sampleTables().keys));
    expect(bundle.rowsFor('budgets.csv').single['name'], 'Groceries');
    expect(bundle.rowsFor('savings_transactions.csv').single['potId'], 's1');
    expect(bundle.rowsFor('budget_credits.csv').single['budgetId'], 'b1');
  });

  test('writes a manifest with version, schema, date and file list', () {
    final bytes = codec.encode(tables: sampleTables());
    final archive = ZipDecoder().decodeBytes(bytes);
    final manifest = archive.findFile(SyncBundleCodec.manifestFileName);

    expect(manifest, isNotNull);
    final decoded = jsonDecode(
      utf8.decode(manifest!.content as List<int>),
    ) as Map<String, dynamic>;
    expect(decoded['bundleVersion'], SyncBundleCodec.currentBundleVersion);
    expect(decoded['schemaVersion'], CsvSchema.schemaVersion);
    expect(DateTime.parse(decoded['exportedAt'] as String), isA<DateTime>());
    expect(decoded['files'], contains('budgets.csv'));
    expect((decoded['files'] as List).length, 8);
  });

  test('adds the .csv suffix to table keys without one', () {
    final bytes = codec.encode(
      tables: {
        'budgets': (
          headers: CsvSchema.budgetColumns,
          rows: [
            {'id': 'b1', 'name': 'Food'},
          ],
        ),
      },
    );

    expect(codec.decode(bytes).tables.keys, contains('budgets.csv'));
  });

  test('rejects an empty byte array', () {
    expect(() => codec.decode(Uint8List(0)), throwsA(isA<FormatException>()));
  });

  test('rejects non-ZIP bytes', () {
    expect(
      () => codec.decode(Uint8List.fromList(utf8.encode('not a zip'))),
      throwsA(isA<FormatException>()),
    );
  });

  test('rejects an unsupported bundle version', () {
    final manifest = jsonEncode({
      'bundleVersion': 99,
      'schemaVersion': CsvSchema.schemaVersion,
      'exportedAt': DateTime.utc(2026).toIso8601String(),
      'files': <String>[],
    });
    final bytes = _zip({'manifest.json': manifest});

    expect(
      () => codec.decode(bytes),
      throwsA(
        isA<FormatException>().having(
          (error) => error.message,
          'message',
          contains('Unsupported sync bundle version'),
        ),
      ),
    );
  });

  test('rejects a bundle written by a newer schema', () {
    final manifest = jsonEncode({
      'bundleVersion': SyncBundleCodec.currentBundleVersion,
      'schemaVersion': CsvSchema.schemaVersion + 1,
      'exportedAt': DateTime.utc(2026).toIso8601String(),
      'files': ['budgets.csv'],
    });
    final bytes = _zip({
      'manifest.json': manifest,
      'budgets.csv': 'id,name\nb1,Food\n',
    });

    expect(
      () => codec.decode(bytes),
      throwsA(
        isA<FormatException>().having(
          (error) => error.message,
          'message',
          contains('Unsupported sync bundle schema version'),
        ),
      ),
    );
  });

  test('tolerates a missing manifest when known CSV entries exist', () {
    final bytes = _zip({'budgets.csv': 'id,name\nb1,Food\n'});

    final bundle = codec.decode(bytes);

    expect(bundle.bundleVersion, SyncBundleCodec.currentBundleVersion);
    expect(bundle.rowsFor('budgets.csv').single['name'], 'Food');
  });

  test('rejects a ZIP with no manifest and no CSV entries', () {
    final bytes = _zip({'readme.txt': 'hello'});

    expect(() => codec.decode(bytes), throwsA(isA<FormatException>()));
  });

  test('rejects a ZIP with an invalid manifest', () {
    final bytes = _zip({'manifest.json': 'not json'});

    expect(() => codec.decode(bytes), throwsA(isA<FormatException>()));
  });

  group('synced settings', () {
    test('defaults to no settings on a decoded bundle', () {
      final bundle = codec.decode(codec.encode(tables: sampleTables()));

      expect(bundle.settings, isNull);
    });

    test('round-trips settings through the manifest', () {
      final settings = SyncedSettings(
        currencyCode: 'PHP',
        monthStartDay: 20,
        updatedAt: DateTime.utc(2026, 5, 1, 12, 30),
      );

      final bytes = codec.encode(tables: sampleTables(), settings: settings);
      final bundle = codec.decode(bytes);

      expect(bundle.settings, isNotNull);
      expect(bundle.settings!.currencyCode, 'PHP');
      expect(bundle.settings!.monthStartDay, 20);
      expect(bundle.settings!.updatedAt, DateTime.utc(2026, 5, 1, 12, 30));
      // Settings ride along without disturbing the tables or the version.
      expect(bundle.bundleVersion, SyncBundleCodec.currentBundleVersion);
      expect(bundle.rowsFor('budgets.csv').single['name'], 'Groceries');
    });

    test('writes settings into the manifest map', () {
      final bytes = codec.encode(
        tables: sampleTables(),
        settings: const SyncedSettings(currencyCode: 'EUR', monthStartDay: 15),
      );
      final archive = ZipDecoder().decodeBytes(bytes);
      final manifest = archive.findFile(SyncBundleCodec.manifestFileName)!;
      final decoded = jsonDecode(utf8.decode(manifest.content as List<int>))
          as Map<String, dynamic>;

      expect(decoded['settings'], {
        'currencyCode': 'EUR',
        'monthStartDay': 15,
      });
      expect(decoded['bundleVersion'], SyncBundleCodec.currentBundleVersion);
    });

    test('omits the settings key for empty settings', () {
      final bytes = codec.encode(
        tables: sampleTables(),
        // A bare timestamp carries no synced value.
        settings: SyncedSettings(updatedAt: DateTime.utc(2026, 5, 1)),
      );
      final archive = ZipDecoder().decodeBytes(bytes);
      final manifest = archive.findFile(SyncBundleCodec.manifestFileName)!;
      final decoded = jsonDecode(utf8.decode(manifest.content as List<int>))
          as Map<String, dynamic>;

      expect(decoded.containsKey('settings'), isFalse);
      expect(codec.decode(bytes).settings, isNull);
    });

    test('decodes a legacy manifest without a settings key', () {
      final manifest = jsonEncode({
        'bundleVersion': 1,
        'schemaVersion': CsvSchema.schemaVersion,
        'exportedAt': DateTime.utc(2026).toIso8601String(),
        'files': ['budgets.csv'],
      });
      final bytes = _zip({
        'manifest.json': manifest,
        'budgets.csv': 'id,name\nb1,Food\n',
      });

      final bundle = codec.decode(bytes);

      expect(bundle.settings, isNull);
      expect(bundle.rowsFor('budgets.csv').single['name'], 'Food');
    });

    test('ignores malformed settings in the manifest', () {
      for (final raw in <Object>[
        'nonsense',
        42,
        <Object>[],
        <String, Object>{}
      ]) {
        final manifest = jsonEncode({
          'bundleVersion': 1,
          'schemaVersion': CsvSchema.schemaVersion,
          'exportedAt': DateTime.utc(2026).toIso8601String(),
          'files': ['budgets.csv'],
          'settings': raw,
        });
        final bytes = _zip({
          'manifest.json': manifest,
          'budgets.csv': 'id,name\nb1,Food\n',
        });

        expect(
          codec.decode(bytes).settings,
          isNull,
          reason: 'should ignore settings: $raw',
        );
      }
    });

    test('drops an unsupported currency from a decoded manifest', () {
      final manifest = jsonEncode({
        'bundleVersion': 1,
        'schemaVersion': CsvSchema.schemaVersion,
        'exportedAt': DateTime.utc(2026).toIso8601String(),
        'files': ['budgets.csv'],
        'settings': {'currencyCode': 'XYZ', 'monthStartDay': 99},
      });
      final bytes = _zip({
        'manifest.json': manifest,
        'budgets.csv': 'id,name\nb1,Food\n',
      });

      final settings = codec.decode(bytes).settings;

      expect(settings, isNotNull);
      expect(settings!.currencyCode, isNull);
      expect(settings.monthStartDay, maxMonthStartDay);
    });
  });
}

Uint8List _zip(Map<String, String> files) {
  final archive = Archive();
  for (final entry in files.entries) {
    archive.addFile(ArchiveFile.string(entry.key, entry.value));
  }
  return Uint8List.fromList(ZipEncoder().encode(archive)!);
}
