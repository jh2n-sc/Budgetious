import 'package:budgetious/features/settings/domain/app_settings.dart';
import 'package:budgetious/features/sync/domain/sync_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const engine = SyncEngine();

  Map<String, String> row(String id, String updatedAt, {String? name}) {
    return {'id': id, 'name': name ?? 'row-$id', 'updatedAt': updatedAt};
  }

  Map<String, String> tombstone(
    String tableName,
    String recordId,
    String updatedAt,
  ) {
    return {
      'id': '$tableName:$recordId',
      'tableName': tableName,
      'recordId': recordId,
      'updatedAt': updatedAt,
    };
  }

  group('mergeRows', () {
    test('keeps rows that only exist locally', () {
      final merged = engine.mergeRows(
        [row('a', '2024-01-01T00:00:00Z')],
        const [],
        'id',
      );

      expect(merged.keys, ['a']);
      expect(merged['a']!['name'], 'row-a');
    });

    test('keeps rows that only exist remotely', () {
      final merged = engine.mergeRows(const [], [
        row('b', '2024-01-01T00:00:00Z', name: 'remote'),
      ], 'id');

      expect(merged.keys, ['b']);
      expect(merged['b']!['name'], 'remote');
    });

    test('newer remote row wins', () {
      final merged = engine.mergeRows(
        [row('a', '2024-01-01T00:00:00Z', name: 'local')],
        [row('a', '2024-02-01T00:00:00Z', name: 'remote')],
        'id',
      );

      expect(merged['a']!['name'], 'remote');
    });

    test('newer local row wins', () {
      final merged = engine.mergeRows(
        [row('a', '2024-03-01T00:00:00Z', name: 'local')],
        [row('a', '2024-02-01T00:00:00Z', name: 'remote')],
        'id',
      );

      expect(merged['a']!['name'], 'local');
    });

    test('tie on updatedAt keeps local', () {
      const timestamp = '2024-01-01T00:00:00Z';
      final merged = engine.mergeRows(
        [row('a', timestamp, name: 'local')],
        [row('a', timestamp, name: 'remote')],
        'id',
      );

      expect(merged['a']!['name'], 'local');
    });

    test('parses timestamps rather than comparing raw strings', () {
      // Lexically "2024-1-9" sorts after "2024-10-01" as text, but not in time.
      final merged = engine.mergeRows(
        [row('a', '2024-10-01T00:00:00Z', name: 'local')],
        [row('a', '2024-09-01T00:00:00Z', name: 'remote')],
        'id',
      );

      expect(merged['a']!['name'], 'local');
    });

    test('rows without an id are ignored', () {
      final merged = engine.mergeRows(
        [
          {'updatedAt': '2024-01-01T00:00:00Z'},
          row('a', '2024-01-01T00:00:00Z'),
        ],
        [
          {'id': '', 'updatedAt': '2024-01-01T00:00:00Z'},
        ],
        'id',
      );

      expect(merged.keys, ['a']);
    });

    test('missing updatedAt is treated as oldest', () {
      final merged = engine.mergeRows(
        [
          {'id': 'a', 'name': 'local'},
        ],
        [row('a', '2024-01-01T00:00:00Z', name: 'remote')],
        'id',
      );

      expect(merged['a']!['name'], 'remote');
    });
  });

  group('resolveConflict', () {
    test('picks the newer remote row', () {
      final conflict = engine.resolveConflict(
        row('a', '2024-01-01T00:00:00Z', name: 'local'),
        row('a', '2024-02-01T00:00:00Z', name: 'remote'),
        'id',
        fileName: 'budgets.csv',
      );

      expect(conflict.winner, ConflictResolution.keepRemote);
      expect(conflict.resolved['name'], 'remote');
      expect(conflict.fileName, 'budgets.csv');
      expect(conflict.id, 'a');
    });

    test('picks the newer local row on a tie', () {
      final conflict = engine.resolveConflict(
        row('a', '2024-01-01T00:00:00Z', name: 'local'),
        row('a', '2024-01-01T00:00:00Z', name: 'remote'),
        'id',
      );

      expect(conflict.winner, ConflictResolution.keepLocal);
      expect(conflict.resolved['name'], 'local');
    });
  });

  group('detectConflicts', () {
    test('returns only rows that differ on both sides', () {
      final conflicts = engine.detectConflicts(
        [
          row('a', '2024-01-01T00:00:00Z', name: 'local-a'),
          row('b', '2024-01-01T00:00:00Z', name: 'same'),
        ],
        [
          row('a', '2024-02-01T00:00:00Z', name: 'remote-a'),
          row('b', '2024-01-01T00:00:00Z', name: 'same'),
        ],
        'id',
        fileName: 'expenses.csv',
      );

      expect(conflicts, hasLength(1));
      expect(conflicts.single.id, 'a');
      expect(conflicts.single.winner, ConflictResolution.keepRemote);
    });

    test('returns nothing when there is no overlap', () {
      final conflicts = engine.detectConflicts(
        [row('a', '2024-01-01T00:00:00Z')],
        [row('b', '2024-01-01T00:00:00Z')],
        'id',
      );

      expect(conflicts, isEmpty);
    });

    test('a tombstoned row is not reported as a conflict', () {
      final conflicts = engine.detectConflicts(
        [row('a', '2024-01-01T00:00:00Z', name: 'local-a')],
        [row('a', '2024-02-01T00:00:00Z', name: 'remote-a')],
        'id',
        fileName: 'budgets.csv',
        tableName: 'budgets.csv',
        tombstones: [tombstone('budgets.csv', 'a', '2024-03-01T00:00:00Z')],
      );

      expect(conflicts, isEmpty);
    });

    test('a tombstone for another table does not hide a conflict', () {
      final conflicts = engine.detectConflicts(
        [row('a', '2024-01-01T00:00:00Z', name: 'local-a')],
        [row('a', '2024-02-01T00:00:00Z', name: 'remote-a')],
        'id',
        fileName: 'expenses.csv',
        tableName: 'expenses.csv',
        tombstones: [tombstone('budgets.csv', 'a', '2024-03-01T00:00:00Z')],
      );

      expect(conflicts, hasLength(1));
    });

    test('a row edited after its delete still reports a conflict', () {
      final conflicts = engine.detectConflicts(
        [row('a', '2024-04-01T00:00:00Z', name: 'local-a')],
        [row('a', '2024-02-01T00:00:00Z', name: 'remote-a')],
        'id',
        fileName: 'budgets.csv',
        tableName: 'budgets.csv',
        tombstones: [tombstone('budgets.csv', 'a', '2024-03-01T00:00:00Z')],
      );

      expect(conflicts, hasLength(1));
    });
  });

  group('filterTombstoned', () {
    test('drops a row whose tombstone is newer', () {
      final filtered = engine.filterTombstoned(
        {
          'a': row('a', '2024-01-01T00:00:00Z'),
          'b': row('b', '2024-01-01T00:00:00Z'),
        },
        tableName: 'budgets.csv',
        tombstones: [tombstone('budgets.csv', 'a', '2024-02-01T00:00:00Z')],
      );

      expect(filtered.keys, ['b']);
    });

    test('drops a row when the tombstone is the same instant', () {
      const timestamp = '2024-01-01T00:00:00Z';
      final filtered = engine.filterTombstoned(
        {'a': row('a', timestamp)},
        tableName: 'budgets.csv',
        tombstones: [tombstone('budgets.csv', 'a', timestamp)],
      );

      expect(filtered, isEmpty);
    });

    test('keeps a row edited after the delete', () {
      final filtered = engine.filterTombstoned(
        {'a': row('a', '2024-03-01T00:00:00Z', name: 'edited')},
        tableName: 'budgets.csv',
        tombstones: [tombstone('budgets.csv', 'a', '2024-02-01T00:00:00Z')],
      );

      expect(filtered['a']!['name'], 'edited');
    });

    test('ignores tombstones for other tables', () {
      final filtered = engine.filterTombstoned(
        {'a': row('a', '2024-01-01T00:00:00Z')},
        tableName: 'expenses.csv',
        tombstones: [tombstone('budgets.csv', 'a', '2024-02-01T00:00:00Z')],
      );

      expect(filtered.keys, ['a']);
    });

    test('returns the rows untouched when there are no tombstones', () {
      final merged = {'a': row('a', '2024-01-01T00:00:00Z')};
      final filtered = engine.filterTombstoned(
        merged,
        tableName: 'budgets.csv',
        tombstones: const [],
      );

      expect(filtered.keys, ['a']);
    });

    test('uses the newest tombstone when a record was deleted twice', () {
      // The row is newer than the first delete but older than the second one.
      final filtered = engine.filterTombstoned(
        {'a': row('a', '2024-01-20T00:00:00Z')},
        tableName: 'budgets.csv',
        tombstones: [
          tombstone('budgets.csv', 'a', '2024-01-15T00:00:00Z'),
          tombstone('budgets.csv', 'a', '2024-02-01T00:00:00Z'),
        ],
      );

      expect(filtered, isEmpty);
    });

    test('honours a custom id column', () {
      final filtered = engine.filterTombstoned(
        {
          'k1': {'key': 'k1', 'updatedAt': '2024-01-01T00:00:00Z'},
        },
        tableName: 'budgets.csv',
        tombstones: [tombstone('budgets.csv', 'k1', '2024-02-01T00:00:00Z')],
        idColumn: 'key',
      );

      expect(filtered, isEmpty);
    });
  });

  group('mergeSyncedSettings', () {
    test('keeps local when there is no remote settings at all', () {
      final local = SyncedSettings(
        currencyCode: 'EUR',
        monthStartDay: 10,
        updatedAt: DateTime.utc(2026, 5, 1),
      );

      expect(engine.mergeSyncedSettings(local: local, remote: null), local);
    });

    test('keeps local when the remote settings are empty', () {
      final local = SyncedSettings(
        currencyCode: 'EUR',
        updatedAt: DateTime.utc(2026, 5, 1),
      );

      expect(
        engine.mergeSyncedSettings(
          local: local,
          remote: SyncedSettings(updatedAt: DateTime.utc(2026, 6, 1)),
        ),
        local,
      );
    });

    test('adopts a newer remote setting wholesale', () {
      final merged = engine.mergeSyncedSettings(
        local: SyncedSettings(
          currencyCode: 'EUR',
          monthStartDay: 5,
          updatedAt: DateTime.utc(2026, 5, 1),
        ),
        remote: SyncedSettings(
          currencyCode: 'PHP',
          monthStartDay: 25,
          updatedAt: DateTime.utc(2026, 6, 1),
        ),
      );

      expect(merged.currencyCode, 'PHP');
      expect(merged.monthStartDay, 25);
      expect(merged.updatedAt, DateTime.utc(2026, 6, 1));
    });

    test('keeps the newer local setting', () {
      final local = SyncedSettings(
        currencyCode: 'EUR',
        monthStartDay: 5,
        updatedAt: DateTime.utc(2026, 7, 1),
      );

      final merged = engine.mergeSyncedSettings(
        local: local,
        remote: SyncedSettings(
          currencyCode: 'PHP',
          monthStartDay: 25,
          updatedAt: DateTime.utc(2026, 6, 1),
        ),
      );

      expect(merged, local);
    });

    test('keeps local on an identical timestamp', () {
      final stamp = DateTime.utc(2026, 5, 1);
      final local = SyncedSettings(currencyCode: 'EUR', updatedAt: stamp);

      final merged = engine.mergeSyncedSettings(
        local: local,
        remote: SyncedSettings(currencyCode: 'GBP', updatedAt: stamp),
      );

      expect(merged.currencyCode, 'EUR');
    });

    test('fills remote gaps from local when remote wins', () {
      final merged = engine.mergeSyncedSettings(
        local: SyncedSettings(
          currencyCode: 'EUR',
          monthStartDay: 5,
          updatedAt: DateTime.utc(2026, 5, 1),
        ),
        remote: SyncedSettings(
          monthStartDay: 25,
          updatedAt: DateTime.utc(2026, 6, 1),
        ),
      );

      expect(merged.currencyCode, 'EUR');
      expect(merged.monthStartDay, 25);
      expect(merged.updatedAt, DateTime.utc(2026, 6, 1));
    });

    test('adopts non-default remote values when neither side is stamped', () {
      final merged = engine.mergeSyncedSettings(
        // A fresh install: still at the built-in defaults, nothing recorded.
        local: const SyncedSettings(
          currencyCode: defaultCurrencyCode,
          monthStartDay: defaultMonthStartDay,
        ),
        remote: const SyncedSettings(currencyCode: 'JPY', monthStartDay: 20),
      );

      expect(merged.currencyCode, 'JPY');
      expect(merged.monthStartDay, 20);
      expect(merged.updatedAt, isNull);
    });

    test('keeps locally customized values when neither side is stamped', () {
      const local = SyncedSettings(currencyCode: 'GBP', monthStartDay: 3);

      final merged = engine.mergeSyncedSettings(
        local: local,
        remote: const SyncedSettings(currencyCode: 'JPY', monthStartDay: 20),
      );

      expect(merged, local);
    });

    test('keeps local when unstamped remote only holds defaults', () {
      const local = SyncedSettings();

      final merged = engine.mergeSyncedSettings(
        local: local,
        remote: const SyncedSettings(currencyCode: defaultCurrencyCode),
      );

      expect(merged, local);
    });

    test('an unstamped local loses to a stamped remote', () {
      final merged = engine.mergeSyncedSettings(
        local: const SyncedSettings(currencyCode: 'EUR'),
        remote: SyncedSettings(
          currencyCode: 'PHP',
          updatedAt: DateTime.utc(2026, 6, 1),
        ),
      );

      expect(merged.currencyCode, 'PHP');
      expect(merged.updatedAt, DateTime.utc(2026, 6, 1));
    });

    test('a stamped local beats an unstamped remote', () {
      final local = SyncedSettings(
        currencyCode: 'EUR',
        updatedAt: DateTime.utc(2020, 1, 1),
      );

      final merged = engine.mergeSyncedSettings(
        local: local,
        remote: const SyncedSettings(currencyCode: 'PHP'),
      );

      expect(merged, local);
    });
  });

  group('v1.1 blocker regressions (B3)', () {
    test('B3: mergeRows throws when id column is missing across all rows', () {
      final bomCorruptedLocal = [
        {'\uFEFFid': 'a', 'name': 'Food', 'updatedAt': '2026-01-01T00:00:00Z'},
        {'\uFEFFid': 'b', 'name': 'Rent', 'updatedAt': '2026-01-01T00:00:00Z'},
      ];

      expect(
        () => engine.mergeRows(bomCorruptedLocal, const [], 'id'),
        throwsA(isA<FormatException>()),
      );
    });
  });
}
