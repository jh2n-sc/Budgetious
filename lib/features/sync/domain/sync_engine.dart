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
/// timestamp. Rows are identified by [idColumn]; rows without an id are
/// ignored because they cannot be merged safely.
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
      if (existing == null ||
          _updatedAt(row).isAfter(_updatedAt(existing))) {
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

    return merged;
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
  List<SyncConflict> detectConflicts(
    List<Map<String, String>> local,
    List<Map<String, String>> remote,
    String idColumn, {
    String fileName = '',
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

      conflicts.add(
        resolveConflict(
          localRow,
          remoteRow,
          idColumn,
          fileName: fileName,
        ),
      );
    }

    return conflicts;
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
