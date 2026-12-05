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
    'savings': Icons.savings_outlined,
    'home': Icons.home_outlined,
    'bills': Icons.receipt_long_outlined,
    'internet': Icons.wifi_outlined,
    'furniture': Icons.chair_outlined,
    'maintenance': Icons.build_outlined,
    'laundry': Icons.local_laundry_service_outlined,
    'coffee': Icons.coffee_outlined,
    'drinks': Icons.local_bar_outlined,
    'fastfood': Icons.fastfood_outlined,
    'car': Icons.directions_car_outlined,
    'fuel': Icons.local_gas_station_outlined,
    'flight': Icons.flight_outlined,
    'hotel': Icons.hotel_outlined,
    'shopping': Icons.shopping_bag_outlined,
    'clothing': Icons.checkroom_outlined,
    'electronics': Icons.devices_outlined,
    'beauty': Icons.spa_outlined,
    'gifts': Icons.card_giftcard_outlined,
    'fitness': Icons.fitness_center_outlined,
    'pharmacy': Icons.medication_outlined,
    'pets': Icons.pets_outlined,
    'family': Icons.child_care_outlined,
    'education': Icons.school_outlined,
    'books': Icons.menu_book_outlined,
    'work': Icons.work_outline,
    'subscriptions': Icons.subscriptions_outlined,
    'insurance': Icons.shield_outlined,
    'charity': Icons.volunteer_activism_outlined,
    'investment': Icons.trending_up_outlined,
    'emergency': Icons.health_and_safety_outlined,
    'entertainment': Icons.movie_outlined,
    'music': Icons.music_note_outlined,
    'gaming': Icons.sports_esports_outlined,
    'sports': Icons.sports_soccer_outlined,
  };

  /// Human labels for the picker tooltips, one per icon key.
  static const Map<String, String> _labels = <String, String>{
    'groceries': 'Groceries',
    'transport': 'Transport',
    'dining': 'Dining',
    'utilities': 'Utilities',
    'health': 'Health',
    'category': 'Other',
    'savings': 'Savings',
    'home': 'Home',
    'bills': 'Bills',
    'internet': 'Internet',
    'furniture': 'Furniture',
    'maintenance': 'Maintenance',
    'laundry': 'Laundry',
    'coffee': 'Coffee',
    'drinks': 'Drinks',
    'fastfood': 'Fast food',
    'car': 'Car',
    'fuel': 'Fuel',
    'flight': 'Flight',
    'hotel': 'Hotel',
    'shopping': 'Shopping',
    'clothing': 'Clothing',
    'electronics': 'Electronics',
    'beauty': 'Beauty',
    'gifts': 'Gifts',
    'fitness': 'Fitness',
    'pharmacy': 'Pharmacy',
    'pets': 'Pets',
    'family': 'Family',
    'education': 'Education',
    'books': 'Books',
    'work': 'Work',
    'subscriptions': 'Subscriptions',
    'insurance': 'Insurance',
    'charity': 'Charity',
    'investment': 'Investments',
    'emergency': 'Emergency',
    'entertainment': 'Entertainment',
    'music': 'Music',
    'gaming': 'Gaming',
    'sports': 'Sports',
  };

  static const List<String> keys = <String>[
    'groceries',
    'transport',
    'dining',
    'utilities',
    'health',
    'category',
    'savings',
    'home',
    'bills',
    'internet',
    'furniture',
    'maintenance',
    'laundry',
    'coffee',
    'drinks',
    'fastfood',
    'car',
    'fuel',
    'flight',
    'hotel',
    'shopping',
    'clothing',
    'electronics',
    'beauty',
    'gifts',
    'fitness',
    'pharmacy',
    'pets',
    'family',
    'education',
    'books',
    'work',
    'subscriptions',
    'insurance',
    'charity',
    'investment',
    'emergency',
    'entertainment',
    'music',
    'gaming',
    'sports',
  ];

  /// Palette offered by the icon/color picker, kept on-brand and calm.
  static const List<int> colorValues = <int>[
    0xFF2A6E47,
    0xFF3B6FA8,
    0xFFC4483A,
    0xFFE0A400,
    0xFF6B5B95,
    0xFF2F8F8F,
    0xFF8A5A44,
    0xFF5F6E62,
    0xFF4F8A3B,
    0xFF1F7A8C,
    0xFF2E5266,
    0xFF4C5FD5,
    0xFF8E549E,
    0xFFB84A7A,
    0xFFD96B43,
    0xFFD9822B,
    0xFF9C8A2E,
    0xFF6E7F3B,
    0xFFA66378,
    0xFF4A5568,
  ];

  static IconData iconFor(String? key) => _icons[key] ?? _icons[defaultKey]!;

  /// Readable label for [key], falling back to the raw key for unknown values.
  static String labelFor(String key) {
    final label = _labels[key];
    if (label != null) {
      return label;
    }
    final trimmed = key.trim();
    if (trimmed.isEmpty) {
      return _labels[defaultKey]!;
    }
    return '${trimmed[0].toUpperCase()}${trimmed.substring(1)}';
  }

  static Color colorFor(int colorValue) => Color(colorValue);

  static Color onColor(Color color) =>
      color.computeLuminance() > 0.5 ? Colors.black87 : Colors.white;
}
