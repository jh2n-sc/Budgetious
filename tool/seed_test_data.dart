import 'dart:io';

import 'package:budgetious/core/csv/csv_schema.dart';
import 'package:budgetious/core/csv/csv_store.dart';

/// Seeds the Linux desktop preview with realistic sample data so every screen
/// has something to show. Safe to run repeatedly: it overwrites the CSVs.
///
/// Usage: dart run tool/seed_test_data.dart
Future<void> main() async {
  final dir = _dataDir();
  await dir.create(recursive: true);

  final store = CsvStore();
  const createdAt = '2026-11-01T08:00:00.000';
  const updatedAt = '2026-11-05T08:00:00.000';

  final categories = <Map<String, String>>[
    {
      'id': 'cat-groceries',
      'name': 'Groceries',
      'colorValue': '0xFF2A6E47',
      'createdAt': createdAt,
      'updatedAt': updatedAt,
      'icon': 'groceries',
    },
    {
      'id': 'cat-transport',
      'name': 'Transport',
      'colorValue': '0xFF3B6FA8',
      'createdAt': createdAt,
      'updatedAt': updatedAt,
      'icon': 'transport',
    },
    {
      'id': 'cat-dining',
      'name': 'Dining Out',
      'colorValue': '0xFFE0A400',
      'createdAt': createdAt,
      'updatedAt': updatedAt,
      'icon': 'dining',
    },
    {
      'id': 'cat-utilities',
      'name': 'Utilities',
      'colorValue': '0xFFC4483A',
      'createdAt': createdAt,
      'updatedAt': updatedAt,
      'icon': 'utilities',
    },
    {
      'id': 'cat-health',
      'name': 'Health',
      'colorValue': '0xFF55B07A',
      'createdAt': createdAt,
      'updatedAt': updatedAt,
      'icon': 'health',
    },
  ];

  final budgets = <Map<String, String>>[
    {
      'id': 'budget-groceries',
      'name': 'Monthly groceries',
      'categoryId': 'cat-groceries',
      'amount': '500.0',
      'periodStart': '2026-11-01T00:00:00.000',
      'periodEnd': '2026-11-30T00:00:00.000',
      'createdAt': createdAt,
      'updatedAt': updatedAt,
    },
    {
      'id': 'budget-transport',
      'name': 'Commute & fuel',
      'categoryId': 'cat-transport',
      'amount': '200.0',
      'periodStart': '2026-11-01T00:00:00.000',
      'periodEnd': '2026-11-30T00:00:00.000',
      'createdAt': createdAt,
      'updatedAt': updatedAt,
    },
    {
      'id': 'budget-dining',
      'name': 'Eating out',
      'categoryId': 'cat-dining',
      'amount': '150.0',
      'periodStart': '2026-11-01T00:00:00.000',
      'periodEnd': '2026-11-30T00:00:00.000',
      'createdAt': createdAt,
      'updatedAt': updatedAt,
    },
    {
      'id': 'budget-utilities',
      'name': 'Bills',
      'categoryId': 'cat-utilities',
      'amount': '300.0',
      'periodStart': '2026-11-01T00:00:00.000',
      'periodEnd': '2026-11-30T00:00:00.000',
      'createdAt': createdAt,
      'updatedAt': updatedAt,
    },
  ];

  final expenses = <Map<String, String>>[
    _expense('exp-1', 'budget-groceries', 'cat-groceries', '120.50',
        'Weekly shop', '2026-11-03T18:30:00.000'),
    _expense('exp-2', 'budget-groceries', 'cat-groceries', '210.75',
        'Bulk pantry stock', '2026-11-10T12:00:00.000'),
    _expense('exp-3', 'budget-transport', 'cat-transport', '45.00',
        'Fuel top-up', '2026-11-04T07:45:00.000'),
    _expense('exp-4', 'budget-transport', 'cat-transport', '60.00',
        'Monthly transit pass', '2026-11-06T09:00:00.000'),
    _expense('exp-5', 'budget-dining', 'cat-dining', '82.40', 'Team lunch',
        '2026-11-08T13:20:00.000'),
    _expense('exp-6', 'budget-dining', 'cat-dining', '115.90',
        'Birthday dinner', '2026-11-15T20:15:00.000'),
    _expense('exp-7', 'budget-utilities', 'cat-utilities', '150.00',
        'Electricity', '2026-11-12T10:00:00.000'),
    _expense('exp-8', 'budget-utilities', 'cat-utilities', '149.99',
        'Internet bill', '2026-11-20T10:30:00.000'),
    _expense('exp-9', '', 'cat-health', '38.00', 'Pharmacy',
        '2026-11-18T16:40:00.000'),
    _expense('exp-10', '', 'cat-groceries', '24.60', 'Corner store',
        '2026-11-22T19:05:00.000'),
    _expense('exp-11', '', 'cat-dining', '19.90', 'Coffee run',
        '2026-11-25T08:10:00.000'),
  ];

  await store.writeAll(
    File('${dir.path}/categories.csv'),
    CsvSchema.categoryColumns,
    categories,
  );
  await store.writeAll(
    File('${dir.path}/budgets.csv'),
    CsvSchema.budgetColumns,
    budgets,
  );
  await store.writeAll(
    File('${dir.path}/expenses.csv'),
    CsvSchema.expenseColumns,
    expenses,
  );

  stdout.writeln('Seeded ${categories.length} categories, '
      '${budgets.length} budgets and ${expenses.length} expenses into '
      '${dir.path}');
}

Map<String, String> _expense(
  String id,
  String budgetId,
  String categoryId,
  String amount,
  String note,
  String spentAt,
) {
  return {
    'id': id,
    'budgetId': budgetId,
    'categoryId': categoryId,
    'amount': amount,
    'note': note,
    'spentAt': spentAt,
    'createdAt': spentAt,
    'updatedAt': spentAt,
  };
}

Directory _dataDir() {
  final env = Platform.environment;
  final xdg = env['XDG_DOCUMENTS_DIR'];
  final home = env['HOME'] ?? '';
  final documents = (xdg != null && xdg.isNotEmpty)
      ? xdg
      : '$home${Platform.pathSeparator}Documents';
  return Directory('$documents${Platform.pathSeparator}budgetious');
}
