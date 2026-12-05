import 'package:budgetious/core/domain/category_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// The seven icon keys and eight color values that shipped in the first
/// release. They are persisted in users' CSV files, so every expansion of the
/// catalog must keep them byte-for-byte identical.
const List<String> _originalKeys = <String>[
  'groceries',
  'transport',
  'dining',
  'utilities',
  'health',
  'category',
  'savings',
];

const Map<String, IconData> _originalIcons = <String, IconData>{
  'groceries': Icons.local_grocery_store_outlined,
  'transport': Icons.directions_bus_outlined,
  'dining': Icons.restaurant_outlined,
  'utilities': Icons.bolt_outlined,
  'health': Icons.medical_services_outlined,
  'category': Icons.category_outlined,
  'savings': Icons.savings_outlined,
};

const List<int> _originalColorValues = <int>[
  0xFF2A6E47,
  0xFF3B6FA8,
  0xFFC4483A,
  0xFFE0A400,
  0xFF6B5B95,
  0xFF2F8F8F,
  0xFF8A5A44,
  0xFF5F6E62,
];

/// Keys the expanded catalog must offer so budgets, bills, and savings pots
/// can be told apart at a glance.
const List<String> _newKeys = <String>[
  'home',
  'bills',
  'coffee',
  'car',
  'flight',
  'shopping',
  'fitness',
  'education',
  'subscriptions',
  'entertainment',
  'pets',
  'gifts',
  'emergency',
];

void main() {
  test('maps every known key to a distinct Material icon', () {
    final icons = {
      for (final key in CategoryIcons.keys) CategoryIcons.iconFor(key),
    };

    expect(icons.length, CategoryIcons.keys.length);
    expect(
      CategoryIcons.iconFor('groceries'),
      Icons.local_grocery_store_outlined,
    );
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

  group('expanded icon catalog', () {
    test('offers at least 35 icon keys', () {
      expect(CategoryIcons.keys.length, greaterThanOrEqualTo(35));
    });

    test('keeps every original key pointing at its original icon', () {
      for (final key in _originalKeys) {
        expect(CategoryIcons.keys, contains(key));
      }
      _originalIcons.forEach((key, icon) {
        expect(CategoryIcons.iconFor(key), icon, reason: 'icon for "$key"');
      });
    });

    test('adds distinct budgeting and savings icons', () {
      for (final key in _newKeys) {
        expect(CategoryIcons.keys, contains(key));
      }

      final newIcons = {for (final key in _newKeys) CategoryIcons.iconFor(key)};

      expect(
        newIcons.length,
        _newKeys.length,
        reason: 'new icon keys must resolve to distinct icons',
      );
      expect(
        newIcons,
        isNot(contains(Icons.category_outlined)),
        reason: 'new icon keys must not fall back to the default icon',
      );
    });
  });

  group('expanded color palette', () {
    test('offers at least 16 color values', () {
      expect(CategoryIcons.colorValues.length, greaterThanOrEqualTo(16));
    });

    test('every color is unique and fully opaque', () {
      const values = CategoryIcons.colorValues;

      expect(
        values.toSet().length,
        values.length,
        reason: 'the palette must not repeat a color',
      );
      for (final value in values) {
        expect(
          value & 0xFF000000,
          0xFF000000,
          reason: 'color 0x${value.toRadixString(16)} must be fully opaque',
        );
      }
    });

    test('keeps the original palette with the brand green first', () {
      expect(CategoryIcons.colorValues.first, 0xFF2A6E47);
      for (final value in _originalColorValues) {
        expect(CategoryIcons.colorValues, contains(value));
      }
    });

    test('every color resolves to a readable foreground', () {
      for (final value in CategoryIcons.colorValues) {
        final onColor = CategoryIcons.onColor(CategoryIcons.colorFor(value));

        expect(
          onColor == Colors.black87 || onColor == Colors.white,
          isTrue,
          reason: 'unexpected foreground $onColor for 0x'
              '${value.toRadixString(16)}',
        );
      }
    });
  });

  group('human labels', () {
    test('every key has a non-empty label', () {
      for (final key in CategoryIcons.keys) {
        expect(
          CategoryIcons.labelFor(key).trim(),
          isNotEmpty,
          reason: 'label for "$key"',
        );
      }
    });

    test('labels read naturally', () {
      expect(CategoryIcons.labelFor('groceries'), 'Groceries');
      expect(CategoryIcons.labelFor('fastfood'), 'Fast food');
    });

    test('falls back gracefully for unknown and empty keys', () {
      expect(CategoryIcons.labelFor('unknown').trim(), isNotEmpty);
      expect(CategoryIcons.labelFor('').trim(), isNotEmpty);
    });
  });
}
