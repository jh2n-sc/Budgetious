/// A user-set spending/saving target for a single month.
///
/// Stored one-per-month in `goals.csv`. [month] is normalized to the first day
/// of the month; the CSV keeps it as a `YYYY-MM` key.
class MonthlyGoal {
  const MonthlyGoal({
    required this.id,
    required this.month,
    required this.amount,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final DateTime month;
  final double amount;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// Normalizes [date] to the first day of its month.
  static DateTime normalize(DateTime date) => DateTime(date.year, date.month);

  /// `YYYY-MM` key used in the CSV.
  static String monthKey(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}';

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
    return parsed == null ? DateTime(1970) : normalize(parsed);
  }

  String get csvMonth => monthKey(month);

  MonthlyGoal copyWith({
    String? id,
    DateTime? month,
    double? amount,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return MonthlyGoal(
      id: id ?? this.id,
      month: month ?? this.month,
      amount: amount ?? this.amount,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'month': csvMonth,
      'amount': amount,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
    };
  }

  factory MonthlyGoal.fromMap(Map<String, dynamic> map) {
    return MonthlyGoal(
      id: map['id'] as String,
      month: parseMonth(map['month'] as String),
      amount: _parseDouble(map['amount']),
      createdAt: DateTime.parse(map['createdAt'] as String),
      updatedAt: DateTime.parse(map['updatedAt'] as String),
    );
  }

  List<String> toCsvRow() {
    return [
      id,
      csvMonth,
      amount.toString(),
      createdAt.toIso8601String(),
      updatedAt.toIso8601String(),
    ];
  }

  factory MonthlyGoal.fromCsvRow(List<String> row) {
    return MonthlyGoal(
      id: row[0],
      month: parseMonth(row[1]),
      amount: double.parse(row[2]),
      createdAt: DateTime.parse(row[3]),
      updatedAt: DateTime.parse(row[4]),
    );
  }

  static double _parseDouble(dynamic value) {
    if (value is num) {
      return value.toDouble();
    }
    return double.parse(value.toString());
  }
}
