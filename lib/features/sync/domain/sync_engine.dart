import 'package:budgetious/features/settings/domain/app_settings.dart';

/// Which side of a merge wins for a conflicting row.
enum ConflictResolution { keepLocal, keepRemote }

/// A row that exists on both sides with differing content.
class SyncConflict {
  const SyncConflict({
    required this.fileName,
    required this.id,
    required this.local,
    required this.remote,
    required this.winner,
  });

  final String fileName;
  final String id;
  final Map<String, String> local;
  final Map<String, String> remote;
  final ConflictResolution winner;

  Map<String, String> get resolved =>
      winner == ConflictResolution.keepRemote ? remote : local;
}

/// Pure merge rules for remote CSV rows.
///
/// Conflict policy is last-write-wins keyed by each row's `updatedAt`
/// timestamp. Rows are identified by [idColumn]; a handful of rows without an
/// id are skipped because they cannot be merged safely, but a file where no row
/// has an id at all is corrupt (a BOM renames the column) and fails loudly.
class SyncEngine {
  const SyncEngine();

  Map<String, Map<String, String>> mergeRows(
    List<Map<String, String>> local,
    List<Map<String, String>> remote,
    String idColumn,
  ) {
    final merged = <String, Map<String, String>>{};

    void consider(Map<String, String> row) {
      final id = row[idColumn];
      if (id == null || id.isEmpty) {
        return;
      }

      final existing = merged[id];
      if (existing == null || _updatedAt(row).isAfter(_updatedAt(existing))) {
        merged[id] = Map<String, String>.of(row);
      }
    }

    // Local rows are considered first so ties resolve in favour of local data.
    for (final row in local) {
      consider(row);
    }
    for (final row in remote) {
      consider(row);
    }

    if (merged.isEmpty && (local.isNotEmpty || remote.isNotEmpty)) {
      throw FormatException('Missing required "$idColumn" column in CSV rows');
    }

    return merged;
  }

  /// Drops [merged] rows that a tombstone says were deleted.
  ///
  /// A row survives only when it has no tombstone for its [tableName], or when
  /// the row was edited strictly after it was deleted (so an edit made on
  /// another device still comes back). A tombstone at least as new as the row
  /// wins, which is what stops a hard-deleted row from being re-inserted by a
  /// stale remote copy.
  Map<String, Map<String, String>> filterTombstoned(
    Map<String, Map<String, String>> merged, {
    required String tableName,
    required Iterable<Map<String, String>> tombstones,
    String idColumn = 'id',
  }) {
    final deletedAt = <String, DateTime>{};
    for (final tombstone in tombstones) {
      if ((tombstone['tableName'] ?? '') != tableName) {
        continue;
      }
      final recordId = tombstone['recordId'] ?? '';
      if (recordId.isEmpty) {
        continue;
      }
      final timestamp = _updatedAt(tombstone);
      final existing = deletedAt[recordId];
      if (existing == null || timestamp.isAfter(existing)) {
        deletedAt[recordId] = timestamp;
      }
    }

    if (deletedAt.isEmpty) {
      return merged;
    }

    final survivors = <String, Map<String, String>>{};
    merged.forEach((key, row) {
      final id = row[idColumn] ?? key;
      final tombstoneAt = deletedAt[id];
      if (tombstoneAt == null || _updatedAt(row).isAfter(tombstoneAt)) {
        survivors[key] = row;
      }
    });
    return survivors;
  }

  /// Surfaces the winner for a single conflicting row so the UI can show it.
  SyncConflict resolveConflict(
    Map<String, String> local,
    Map<String, String> remote,
    String idColumn, {
    String fileName = '',
  }) {
    final localUpdatedAt = _updatedAt(local);
    final remoteUpdatedAt = _updatedAt(remote);
    final winner = remoteUpdatedAt.isAfter(localUpdatedAt)
        ? ConflictResolution.keepRemote
        : ConflictResolution.keepLocal;

    return SyncConflict(
      fileName: fileName,
      id: local[idColumn] ?? remote[idColumn] ?? '',
      local: Map<String, String>.of(local),
      remote: Map<String, String>.of(remote),
      winner: winner,
    );
  }

  /// Rows present on both sides whose content differs, newest-first wins.
  ///
  /// Rows suppressed by a tombstone are not reported: a delete is not a
  /// conflict, so passing the merged [tombstones] keeps the banner honest.
  List<SyncConflict> detectConflicts(
    List<Map<String, String>> local,
    List<Map<String, String>> remote,
    String idColumn, {
    String fileName = '',
    String tableName = '',
    Iterable<Map<String, String>> tombstones = const [],
  }) {
    final remoteById = <String, Map<String, String>>{};
    for (final row in remote) {
      final id = row[idColumn];
      if (id != null && id.isNotEmpty) {
        remoteById[id] = row;
      }
    }

    final conflicts = <SyncConflict>[];
    for (final localRow in local) {
      final id = localRow[idColumn];
      if (id == null || id.isEmpty) {
        continue;
      }

      final remoteRow = remoteById[id];
      if (remoteRow == null || !_differs(localRow, remoteRow)) {
        continue;
      }
      if (!_survivesTombstone(
        localRow,
        tableName: tableName,
        idColumn: idColumn,
        tombstones: tombstones,
      )) {
        continue;
      }

      conflicts.add(
        resolveConflict(localRow, remoteRow, idColumn, fileName: fileName),
      );
    }

    return conflicts;
  }

  /// Picks the synced settings to keep after a sync.
  ///
  /// Both sides are sanitized first, so the merge itself enforces the domain
  /// invariant whatever a remote manifest carried. Last write wins on
  /// [SyncedSettings.updatedAt]; a side with a timestamp always beats one
  /// without. When neither side has ever recorded an edit (a fresh install
  /// merging with a pre-upgrade device) the remote values are adopted only if
  /// local is still at untouched defaults, so an existing local customization
  /// is never silently replaced.
  SyncedSettings mergeSyncedSettings({
    required SyncedSettings local,
    required SyncedSettings? remote,
  }) {
    final current = SyncedSettings.sanitized(
      currencyCode: local.currencyCode,
      monthStartDay: local.monthStartDay,
      updatedAt: local.updatedAt,
    );
    final incoming = remote == null
        ? null
        : SyncedSettings.sanitized(
            currencyCode: remote.currencyCode,
            monthStartDay: remote.monthStartDay,
            updatedAt: remote.updatedAt,
          );
    if (incoming == null || incoming.isEmpty) {
      return current;
    }

    final epoch = DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
    final localTime = current.updatedAt ?? epoch;
    final remoteTime = incoming.updatedAt ?? epoch;

    final bool remoteWins;
    if (incoming.updatedAt != null || current.updatedAt != null) {
      remoteWins = remoteTime.isAfter(localTime);
    } else {
      remoteWins = !current.hasNonDefaultValues && incoming.hasNonDefaultValues;
    }

    if (remoteWins) {
      return SyncedSettings(
        currencyCode: incoming.currencyCode ?? current.currencyCode,
        monthStartDay: incoming.monthStartDay ?? current.monthStartDay,
        updatedAt: incoming.updatedAt ?? current.updatedAt,
      );
    }
    return current;
  }

  /// Whether [row] is not suppressed by the tombstone matching its id.
  bool _survivesTombstone(
    Map<String, String> row, {
    required String tableName,
    required String idColumn,
    required Iterable<Map<String, String>> tombstones,
  }) {
    final id = row[idColumn] ?? '';
    if (id.isEmpty || tableName.isEmpty) {
      return true;
    }

    for (final tombstone in tombstones) {
      if ((tombstone['tableName'] ?? '') != tableName) {
        continue;
      }
      if ((tombstone['recordId'] ?? '') != id) {
        continue;
      }
      if (!_updatedAt(row).isAfter(_updatedAt(tombstone))) {
        return false;
      }
    }
    return true;
  }

  static DateTime _updatedAt(Map<String, String> row) {
    final raw = row['updatedAt'];
    if (raw == null || raw.isEmpty) {
      return DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
    }
    return DateTime.tryParse(raw) ??
        DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
  }

  static bool _differs(Map<String, String> a, Map<String, String> b) {
    final keys = <String>{...a.keys, ...b.keys};
    for (final key in keys) {
      if (a[key] != b[key]) {
        return true;
      }
    }
    return false;
  }
}
