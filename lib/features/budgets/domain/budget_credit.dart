/// A one-time credit applied to a budget for a single month.
///
/// Credits raise a budget's available amount without changing its recurring
/// `Budget.amount`, so they do not inflate the monthly ceiling or leftover.
class BudgetCredit {
  const BudgetCredit({
    required this.id,
    required this.budgetId,
    required this.month,
    required this.amount,
    required this.createdAt,
  });

  final String id;
  final String budgetId;
  final DateTime month;
  final double amount;
  final DateTime createdAt;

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

  BudgetCredit copyWith({
    String? id,
    String? budgetId,
    DateTime? month,
    double? amount,
    DateTime? createdAt,
  }) {
    return BudgetCredit(
      id: id ?? this.id,
      budgetId: budgetId ?? this.budgetId,
      month: month ?? this.month,
      amount: amount ?? this.amount,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  List<String> toCsvRow() {
    return [
      id,
      budgetId,
      monthKey(month),
      amount.toString(),
      createdAt.toIso8601String(),
    ];
  }

  factory BudgetCredit.fromCsvRow(List<String> row) {
    return BudgetCredit(
      id: row[0],
      budgetId: row[1],
      month: parseMonth(row[2]),
      amount: double.parse(row[3]),
      createdAt: DateTime.parse(row[4]),
    );
  }
}
