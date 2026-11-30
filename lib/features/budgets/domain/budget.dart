import 'package:budgetious/core/csv/csv_schema.dart';

/// How a budget counts toward the monthly ceiling.
enum BudgetType {
  /// Counts toward the month's total ceiling.
  monthly,

  /// Set aside outside the monthly total; never added to the ceiling.
  offBudget;

  static BudgetType fromName(String? name) {
    return switch (name) {
      'offBudget' => BudgetType.offBudget,
      _ => BudgetType.monthly,
    };
  }

  String get label => switch (this) {
        BudgetType.monthly => 'Monthly',
        BudgetType.offBudget => 'Off-budget',
      };
}

class Budget {
  const Budget({
    required this.id,
    required this.name,
    required this.categoryId,
    required this.amount,
    required this.periodStart,
    required this.periodEnd,
    required this.createdAt,
    required this.updatedAt,
    this.type = BudgetType.monthly,
  });

  final String id;
  final String name;
  final String categoryId;
  final double amount;
  final DateTime periodStart;
  final DateTime periodEnd;
  final DateTime createdAt;
  final DateTime updatedAt;
  final BudgetType type;

  Budget copyWith({
    String? id,
    String? name,
    String? categoryId,
    double? amount,
    DateTime? periodStart,
    DateTime? periodEnd,
    DateTime? createdAt,
    DateTime? updatedAt,
    BudgetType? type,
  }) {
    return Budget(
      id: id ?? this.id,
      name: name ?? this.name,
      categoryId: categoryId ?? this.categoryId,
      amount: amount ?? this.amount,
      periodStart: periodStart ?? this.periodStart,
      periodEnd: periodEnd ?? this.periodEnd,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      type: type ?? this.type,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'categoryId': categoryId,
      'amount': amount,
      'periodStart': periodStart.toIso8601String(),
      'periodEnd': periodEnd.toIso8601String(),
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
      'type': type.name,
    };
  }

  factory Budget.fromMap(Map<String, dynamic> map) {
    return Budget(
      id: map['id'] as String,
      name: map['name'] as String,
      categoryId: map['categoryId'] as String,
      amount: _parseDouble(map['amount']),
      periodStart: DateTime.parse(map['periodStart'] as String),
      periodEnd: DateTime.parse(map['periodEnd'] as String),
      createdAt: DateTime.parse(map['createdAt'] as String),
      updatedAt: DateTime.parse(map['updatedAt'] as String),
      type: BudgetType.fromName(map['type']?.toString()),
    );
  }

  List<String> toCsvRow() {
    return [
      id,
      name,
      categoryId,
      amount.toString(),
      periodStart.toIso8601String(),
      periodEnd.toIso8601String(),
      createdAt.toIso8601String(),
      updatedAt.toIso8601String(),
      type.name,
    ];
  }

  factory Budget.fromCsvRow(List<String> row) {
    final legacyLength = CsvSchema.budgetColumns.length - 1;
    if (row.length < legacyLength) {
      throw ArgumentError(
        'Invalid budget CSV row: expected at least '
        '$legacyLength columns, got ${row.length}.',
      );
    }

    return Budget(
      id: row[0],
      name: row[1],
      categoryId: row[2],
      amount: double.parse(row[3]),
      periodStart: DateTime.parse(row[4]),
      periodEnd: DateTime.parse(row[5]),
      createdAt: DateTime.parse(row[6]),
      updatedAt: DateTime.parse(row[7]),
      type: row.length > legacyLength
          ? BudgetType.fromName(row[legacyLength].trim())
          : BudgetType.monthly,
    );
  }

  static double _parseDouble(dynamic value) {
    if (value is num) {
      return value.toDouble();
    }
    return double.parse(value.toString());
  }
}
