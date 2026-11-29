import '../csv/csv_schema.dart';

class Category {
  const Category({
    required this.id,
    required this.name,
    required this.colorValue,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final int colorValue;
  final DateTime createdAt;
  final DateTime updatedAt;

  Category copyWith({
    String? id,
    String? name,
    int? colorValue,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Category(
      id: id ?? this.id,
      name: name ?? this.name,
      colorValue: colorValue ?? this.colorValue,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'colorValue': colorValue,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
    };
  }

  factory Category.fromMap(Map<String, dynamic> map) {
    return Category(
      id: map['id'] as String,
      name: map['name'] as String,
      colorValue: _parseInt(map['colorValue']),
      createdAt: DateTime.parse(map['createdAt'] as String),
      updatedAt: DateTime.parse(map['updatedAt'] as String),
    );
  }

  List<String> toCsvRow() {
    return [
      id,
      name,
      colorValue.toString(),
      createdAt.toIso8601String(),
      updatedAt.toIso8601String(),
    ];
  }

  factory Category.fromCsvRow(List<String> row) {
    if (row.length < CsvSchema.categoryColumns.length) {
      throw ArgumentError(
        'Invalid category CSV row: expected '
        '${CsvSchema.categoryColumns.length} columns, got ${row.length}.',
      );
    }

    return Category(
      id: row[0],
      name: row[1],
      colorValue: int.parse(row[2]),
      createdAt: DateTime.parse(row[3]),
      updatedAt: DateTime.parse(row[4]),
    );
  }

  static int _parseInt(dynamic value) {
    if (value is int) {
      return value;
    }
    return int.parse(value.toString());
  }
}
