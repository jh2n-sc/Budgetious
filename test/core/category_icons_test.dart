import 'package:budgetious/core/domain/category_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('maps every known key to a distinct Material icon', () {
    final icons = {
      for (final key in CategoryIcons.keys) CategoryIcons.iconFor(key)
    };

    expect(icons.length, CategoryIcons.keys.length);
    expect(
        CategoryIcons.iconFor('groceries'), Icons.local_grocery_store_outlined);
    expect(CategoryIcons.iconFor('transport'), Icons.directions_bus_outlined);
    expect(CategoryIcons.iconFor('dining'), Icons.restaurant_outlined);
    expect(CategoryIcons.iconFor('utilities'), Icons.bolt_outlined);
    expect(CategoryIcons.iconFor('health'), Icons.medical_services_outlined);
  });

  test('falls back to the default icon for unknown and null keys', () {
    expect(CategoryIcons.iconFor('unknown'), Icons.category_outlined);
    expect(CategoryIcons.iconFor(null), Icons.category_outlined);
    expect(CategoryIcons.iconFor(''), Icons.category_outlined);
  });

  test('converts a stored ARGB value to a Color', () {
    expect(CategoryIcons.colorFor(0xFF2A6E47), const Color(0xFF2A6E47));
  });

  test('picks a readable foreground for light and dark colors', () {
    expect(CategoryIcons.onColor(const Color(0xFFFFFFFF)), Colors.black87);
    expect(CategoryIcons.onColor(const Color(0xFF000000)), Colors.white);
  });
}
