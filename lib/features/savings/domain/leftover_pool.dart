/// Persistent rollover pool of unspent budget, kept in `leftovers.csv`.
///
/// [lastClosedMonth] is the most recent calendar month whose leftover has been
/// added to [available]; it is normalized to the first day of that month.
class LeftoverPool {
  const LeftoverPool({
    required this.id,
    required this.lastClosedMonth,
    required this.available,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final DateTime lastClosedMonth;
  final double available;
  final DateTime createdAt;
  final DateTime updatedAt;

  static DateTime normalizeMonth(DateTime month) =>
      DateTime(month.year, month.month);

  static String monthKey(DateTime month) =>
      '${month.year.toString().padLeft(4, '0')}-'
      '${month.month.toString().padLeft(2, '0')}';

  static DateTime parseMonth(String raw) {
    final parts = raw.split('-');
    if (parts.length >= 2) {
      final year = int.tryParse(parts[0]);
      final month = int.tryParse(parts[1]);
      if (year != null && month != null) {
        return DateTime(year, month);
      }
    }
    final parsed = DateTime.tryParse(raw);
    return parsed == null ? DateTime(1970) : normalizeMonth(parsed);
  }

  LeftoverPool copyWith({
    String? id,
    DateTime? lastClosedMonth,
    double? available,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return LeftoverPool(
      id: id ?? this.id,
      lastClosedMonth: lastClosedMonth ?? this.lastClosedMonth,
      available: available ?? this.available,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  List<String> toCsvRow() {
    return [
      id,
      monthKey(lastClosedMonth),
      available.toString(),
      createdAt.toIso8601String(),
      updatedAt.toIso8601String(),
    ];
  }

  factory LeftoverPool.fromCsvRow(List<String> row) {
    return LeftoverPool(
      id: row[0],
      lastClosedMonth: parseMonth(row[1]),
      available: double.parse(row[2]),
      createdAt: DateTime.parse(row[3]),
      updatedAt: DateTime.parse(row[4]),
    );
  }
}

/// A single target allocation while moving leftover. Not persisted directly;
/// the pool's `available` is decremented and each target is applied in turn.
class LeftoverAllocation {
  const LeftoverAllocation({
    required this.targetType,
    required this.targetId,
    required this.amount,
  });

  final LeftoverTargetType targetType;
  final String targetId;
  final double amount;
}

enum LeftoverTargetType { pot, budget }
