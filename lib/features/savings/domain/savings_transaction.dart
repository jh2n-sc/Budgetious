import 'package:budgetious/core/csv/csv_schema.dart';

/// A timestamped log entry for money allocated to a savings pot.
///
/// Appending a transaction never changes a pot's balance by itself; it records
/// the movement (manual add or leftover transfer) for the history view.
class SavingsTransaction {
  const SavingsTransaction({
    required this.id,
    required this.potId,
    required this.amount,
    required this.note,
    required this.createdAt,
  });

  final String id;
  final String potId;
  final double amount;
  final String note;
  final DateTime createdAt;

  SavingsTransaction copyWith({
    String? id,
    String? potId,
    double? amount,
    String? note,
    DateTime? createdAt,
  }) {
    return SavingsTransaction(
      id: id ?? this.id,
      potId: potId ?? this.potId,
      amount: amount ?? this.amount,
      note: note ?? this.note,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  List<String> toCsvRow() {
    return [
      id,
      potId,
      amount.toString(),
      note,
      createdAt.toIso8601String(),
    ];
  }

  factory SavingsTransaction.fromCsvRow(List<String> row) {
    if (row.length < CsvSchema.savingsTransactionColumns.length) {
      throw ArgumentError(
        'Invalid savings transaction CSV row: expected '
        '${CsvSchema.savingsTransactionColumns.length} columns, '
        'got ${row.length}.',
      );
    }

    return SavingsTransaction(
      id: row[0],
      potId: row[1],
      amount: double.parse(row[2]),
      note: row[3],
      createdAt: DateTime.parse(row[4]),
    );
  }
}
