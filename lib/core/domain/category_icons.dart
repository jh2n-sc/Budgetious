import 'package:flutter/material.dart';

/// Maps the short icon keys stored on [Category] to Material icons, and turns
/// the stored ARGB [Category.colorValue] into usable colors.
abstract final class CategoryIcons {
  static const String defaultKey = 'category';

  static const Map<String, IconData> _icons = <String, IconData>{
    'groceries': Icons.local_grocery_store_outlined,
    'transport': Icons.directions_bus_outlined,
    'dining': Icons.restaurant_outlined,
    'utilities': Icons.bolt_outlined,
    'health': Icons.medical_services_outlined,
    'category': Icons.category_outlined,
  };

  static const List<String> keys = <String>[
    'groceries',
    'transport',
    'dining',
    'utilities',
    'health',
    'category',
  ];

  static IconData iconFor(String? key) => _icons[key] ?? _icons[defaultKey]!;

  static Color colorFor(int colorValue) => Color(colorValue);

  static Color onColor(Color color) =>
      color.computeLuminance() > 0.5 ? Colors.black87 : Colors.white;
}
