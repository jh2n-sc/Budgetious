import 'package:budgetious/features/sync/domain/sync_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const engine = SyncEngine();

  Map<String, String> row(String id, String updatedAt, {String? name}) {
    return {
      'id': id,
      'name': name ?? 'row-$id',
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
      final merged = engine.mergeRows(
        const [],
        [row('b', '2024-01-01T00:00:00Z', name: 'remote')],
        'id',
      );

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
  });
}
