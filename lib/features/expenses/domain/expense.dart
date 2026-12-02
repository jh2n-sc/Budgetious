class Expense {
  const Expense({
    required this.id,
    this.budgetId,
    required this.categoryId,
    required this.amount,
    this.title,
    this.note,
    required this.spentAt,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String? budgetId;
  final String categoryId;
  final double amount;
  final String? title;
  final String? note;
  final DateTime spentAt;
  final DateTime createdAt;
  final DateTime updatedAt;

  Expense copyWith({
    String? id,
    String? budgetId,
    String? categoryId,
    double? amount,
    String? title,
    String? note,
    DateTime? spentAt,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Expense(
      id: id ?? this.id,
      budgetId: budgetId ?? this.budgetId,
      categoryId: categoryId ?? this.categoryId,
      amount: amount ?? this.amount,
      title: title ?? this.title,
      note: note ?? this.note,
      spentAt: spentAt ?? this.spentAt,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'budgetId': budgetId,
      'categoryId': categoryId,
      'amount': amount,
      'title': title,
      'note': note,
      'spentAt': spentAt.toIso8601String(),
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
    };
  }

  factory Expense.fromMap(Map<String, dynamic> map) {
    return Expense(
      id: map['id'] as String,
      budgetId: _optionalString(map['budgetId']),
      categoryId: map['categoryId'] as String,
      amount: _parseDouble(map['amount']),
      title: _optionalString(map['title']),
      note: _optionalString(map['note']),
      spentAt: DateTime.parse(map['spentAt'] as String),
      createdAt: DateTime.parse(map['createdAt'] as String),
      updatedAt: DateTime.parse(map['updatedAt'] as String),
    );
  }

  List<String> toCsvRow() {
    return [
      id,
      budgetId ?? '',
      categoryId,
      amount.toString(),
      note ?? '',
      spentAt.toIso8601String(),
      createdAt.toIso8601String(),
      updatedAt.toIso8601String(),
      title ?? '',
    ];
  }

  factory Expense.fromCsvRow(List<String> row) {
    const legacyColumnCount = 8;
    if (row.length < legacyColumnCount) {
      throw ArgumentError(
        'Invalid expense CSV row: expected at least '
        '$legacyColumnCount columns, got ${row.length}.',
      );
    }

    return Expense(
      id: row[0],
      budgetId: _optionalString(row[1]),
      categoryId: row[2],
      amount: double.parse(row[3]),
      note: _optionalString(row[4]),
      spentAt: DateTime.parse(row[5]),
      createdAt: DateTime.parse(row[6]),
      updatedAt: DateTime.parse(row[7]),
      title: row.length > legacyColumnCount ? _optionalString(row[8]) : null,
    );
  }

  static String? _optionalString(dynamic value) {
    if (value == null) {
      return null;
    }
    final text = value.toString();
    return text.isEmpty ? null : text;
  }

  static double _parseDouble(dynamic value) {
    if (value is num) {
      return value.toDouble();
    }
    return double.parse(value.toString());
  }
}
