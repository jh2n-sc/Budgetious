import 'package:budgetious/core/csv/csv_schema.dart';

/// A named savings pot (a balance the user can add money to).
class SavingsPot {
  const SavingsPot({
    required this.id,
    required this.name,
    required this.amount,
    required this.createdAt,
    required this.updatedAt,
    this.colorValue = defaultColorValue,
    this.icon = defaultIcon,
  });

  static const int defaultColorValue = 0xFF2A6E47;
  static const String defaultIcon = 'savings';

  final String id;
  final String name;
  final double amount;
  final DateTime createdAt;
  final DateTime updatedAt;
  final int colorValue;
  final String icon;

  SavingsPot copyWith({
    String? id,
    String? name,
    double? amount,
    DateTime? createdAt,
    DateTime? updatedAt,
    int? colorValue,
    String? icon,
  }) {
    return SavingsPot(
      id: id ?? this.id,
      name: name ?? this.name,
      amount: amount ?? this.amount,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      colorValue: colorValue ?? this.colorValue,
      icon: icon ?? this.icon,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'amount': amount,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
      'colorValue': colorValue,
      'icon': icon,
    };
  }

  factory SavingsPot.fromMap(Map<String, dynamic> map) {
    return SavingsPot(
      id: map['id'] as String,
      name: map['name'] as String,
      amount: _parseDouble(map['amount']),
      createdAt: DateTime.parse(map['createdAt'] as String),
      updatedAt: DateTime.parse(map['updatedAt'] as String),
      colorValue: _parseInt(map['colorValue']) ?? defaultColorValue,
      icon: _parseIcon(map['icon']),
    );
  }

  List<String> toCsvRow() {
    return [
      id,
      name,
      amount.toString(),
      createdAt.toIso8601String(),
      updatedAt.toIso8601String(),
      colorValue.toString(),
      icon,
    ];
  }

  factory SavingsPot.fromCsvRow(List<String> row) {
    final legacyLength = CsvSchema.savingsColumns.length - 2;
    if (row.length < legacyLength) {
      throw ArgumentError(
        'Invalid savings pot CSV row: expected at least '
        '$legacyLength columns, got ${row.length}.',
      );
    }

    return SavingsPot(
      id: row[0],
      name: row[1],
      amount: double.parse(row[2]),
      createdAt: DateTime.parse(row[3]),
      updatedAt: DateTime.parse(row[4]),
      colorValue: row.length > legacyLength
          ? (int.tryParse(row[legacyLength].trim()) ?? defaultColorValue)
          : defaultColorValue,
      icon: row.length > legacyLength + 1
          ? _parseIcon(row[legacyLength + 1])
          : defaultIcon,
    );
  }

  static double _parseDouble(dynamic value) {
    if (value is num) {
      return value.toDouble();
    }
    return double.parse(value.toString());
  }

  static int? _parseInt(dynamic value) {
    if (value is int) {
      return value;
    }
    final text = value.toString().trim();
    return text.isEmpty ? null : int.tryParse(text);
  }

  static String _parseIcon(dynamic value) {
    if (value == null) {
      return defaultIcon;
    }
    final text = value.toString().trim();
    return text.isEmpty ? defaultIcon : text;
  }
}
