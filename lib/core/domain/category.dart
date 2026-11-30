import '../csv/csv_schema.dart';

class Category {
  const Category({
    required this.id,
    required this.name,
    required this.colorValue,
    required this.createdAt,
    required this.updatedAt,
    this.icon = defaultIcon,
  });

  static const String defaultIcon = 'category';

  final String id;
  final String name;
  final int colorValue;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String icon;

  Category copyWith({
    String? id,
    String? name,
    int? colorValue,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? icon,
  }) {
    return Category(
      id: id ?? this.id,
      name: name ?? this.name,
      colorValue: colorValue ?? this.colorValue,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      icon: icon ?? this.icon,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'colorValue': colorValue,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
      'icon': icon,
    };
  }

  factory Category.fromMap(Map<String, dynamic> map) {
    return Category(
      id: map['id'] as String,
      name: map['name'] as String,
      colorValue: _parseInt(map['colorValue']),
      createdAt: DateTime.parse(map['createdAt'] as String),
      updatedAt: DateTime.parse(map['updatedAt'] as String),
      icon: _parseIcon(map['icon']),
    );
  }

  List<String> toCsvRow() {
    return [
      id,
      name,
      colorValue.toString(),
      createdAt.toIso8601String(),
      updatedAt.toIso8601String(),
      icon,
    ];
  }

  factory Category.fromCsvRow(List<String> row) {
    final legacyLength = CsvSchema.categoryColumnsV1.length;
    if (row.length < legacyLength) {
      throw ArgumentError(
        'Invalid category CSV row: expected at least '
        '$legacyLength columns, got ${row.length}.',
      );
    }

    return Category(
      id: row[0],
      name: row[1],
      colorValue: int.parse(row[2]),
      createdAt: DateTime.parse(row[3]),
      updatedAt: DateTime.parse(row[4]),
      icon: row.length > legacyLength
          ? _parseIcon(row[legacyLength])
          : defaultIcon,
    );
  }

  static int _parseInt(dynamic value) {
    if (value is int) {
      return value;
    }
    return int.parse(value.toString());
  }

  static String _parseIcon(dynamic value) {
    if (value == null) {
      return defaultIcon;
    }
    final text = value.toString().trim();
    return text.isEmpty ? defaultIcon : text;
  }
}
