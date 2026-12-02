import 'dart:io';
import 'dart:math' as math;

import 'package:budgetious/core/csv/csv_schema.dart';
import 'package:budgetious/core/csv/csv_store.dart';

/// Seeds the Linux desktop preview with realistic sample data relative to
/// today's date so every screen — including the Home elapsed-days projection
/// chart, completed previous month view, and category filters — is immediately
/// populated. Safe to run repeatedly: it overwrites the CSVs.
///
/// Usage: dart run tool/seed_test_data.dart
Future<void> main() async {
  final dir = _dataDir();
  await dir.create(recursive: true);

  final store = CsvStore();
  final now = DateTime.now();
  final currentStart = DateTime(now.year, now.month, 1);
  final currentEnd = DateTime(now.year, now.month + 1, 0);
  final prevStart = DateTime(now.year, now.month - 1, 1);
  final prevEnd = DateTime(now.year, now.month, 0);

  final createdAt = prevStart.add(const Duration(hours: 8)).toIso8601String();
  final updatedAt = now.toIso8601String();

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
    // Current month budgets (ceiling = 1,150)
    _budget('budget-groceries', 'Monthly groceries', 'cat-groceries', 500,
        currentStart, currentEnd, createdAt, updatedAt),
    _budget('budget-transport', 'Commute & fuel', 'cat-transport', 200,
        currentStart, currentEnd, createdAt, updatedAt),
    _budget('budget-dining', 'Eating out', 'cat-dining', 150, currentStart,
        currentEnd, createdAt, updatedAt),
    _budget('budget-utilities', 'Bills', 'cat-utilities', 300, currentStart,
        currentEnd, createdAt, updatedAt),
    // Previous month budgets so stepping back shows a full completed month
    _budget('budget-prev-groceries', 'Last month groceries', 'cat-groceries',
        500, prevStart, prevEnd, createdAt, updatedAt),
    _budget('budget-prev-transport', 'Last month commute', 'cat-transport', 200,
        prevStart, prevEnd, createdAt, updatedAt),
    _budget('budget-prev-dining', 'Last month dining', 'cat-dining', 150,
        prevStart, prevEnd, createdAt, updatedAt),
    _budget('budget-prev-utilities', 'Last month bills', 'cat-utilities', 300,
        prevStart, prevEnd, createdAt, updatedAt),
  ];

  // Spread current-month expenses across days 1..now.day so the elapsed-days
  // projection always activates cleanly (from day 2 onward) and projects
  // realistically across All categories (~$1,054 -> amber over $950 goal,
  // under $1,150 ceiling), Groceries (green on track), and Dining Out (red
  // over its $150 ceiling).
  final elapsed = math.max(1, now.day);
  DateTime currentDay(double fraction, {int hour = 12}) {
    final day = math.max(1, math.min(elapsed, (elapsed * fraction).round()));
    return DateTime(now.year, now.month, day, hour, 15);
  }

  String amt(double dailyRate) => (dailyRate * elapsed).toStringAsFixed(2);

  final expenses = <Map<String, String>>[
    // Current month (elapsed days 1..today)
    _expense(
      'exp-cur-1',
      'budget-groceries',
      'cat-groceries',
      amt(8.0),
      'Fresh produce & staples',
      currentDay(0.25, hour: 10).toIso8601String(),
    ),
    _expense(
      'exp-cur-2',
      'budget-groceries',
      'cat-groceries',
      amt(5.0),
      'Market restock',
      currentDay(0.85, hour: 17).toIso8601String(),
    ),
    _expense(
      'exp-cur-3',
      'budget-transport',
      'cat-transport',
      amt(5.5),
      'Transit & fuel',
      currentDay(0.45, hour: 8).toIso8601String(),
    ),
    _expense(
      'exp-cur-4',
      'budget-dining',
      'cat-dining',
      amt(7.5),
      'Lunch & coffee',
      currentDay(0.95, hour: 13).toIso8601String(),
    ),
    _expense(
      'exp-cur-5',
      'budget-utilities',
      'cat-utilities',
      amt(8.0),
      'Utility pre-pay',
      currentDay(0.60, hour: 11).toIso8601String(),
    ),

    // Previous completed month (full history across days 2..25)
    _expense(
      'exp-prev-1',
      'budget-prev-groceries',
      'cat-groceries',
      '120.50',
      'Weekly shop',
      DateTime(prevStart.year, prevStart.month, 3, 18, 30).toIso8601String(),
    ),
    _expense(
      'exp-prev-2',
      'budget-prev-groceries',
      'cat-groceries',
      '210.75',
      'Bulk pantry stock',
      DateTime(prevStart.year, prevStart.month, 10, 12, 0).toIso8601String(),
    ),
    _expense(
      'exp-prev-3',
      'budget-prev-transport',
      'cat-transport',
      '45.00',
      'Fuel top-up',
      DateTime(prevStart.year, prevStart.month, 4, 7, 45).toIso8601String(),
    ),
    _expense(
      'exp-prev-4',
      'budget-prev-transport',
      'cat-transport',
      '60.00',
      'Monthly transit pass',
      DateTime(prevStart.year, prevStart.month, 6, 9, 0).toIso8601String(),
    ),
    _expense(
      'exp-prev-5',
      'budget-prev-dining',
      'cat-dining',
      '82.40',
      'Team lunch',
      DateTime(prevStart.year, prevStart.month, 8, 13, 20).toIso8601String(),
    ),
    _expense(
      'exp-prev-6',
      'budget-prev-dining',
      'cat-dining',
      '115.90',
      'Birthday dinner',
      DateTime(prevStart.year, prevStart.month, 15, 20, 15).toIso8601String(),
    ),
    _expense(
      'exp-prev-7',
      'budget-prev-utilities',
      'cat-utilities',
      '150.00',
      'Electricity',
      DateTime(prevStart.year, prevStart.month, 12, 10, 0).toIso8601String(),
    ),
    _expense(
      'exp-prev-8',
      'budget-prev-utilities',
      'cat-utilities',
      '149.99',
      'Internet bill',
      DateTime(prevStart.year, prevStart.month, 20, 10, 30).toIso8601String(),
    ),
    _expense(
      'exp-prev-9',
      '',
      'cat-health',
      '38.00',
      'Pharmacy',
      DateTime(prevStart.year, prevStart.month, 18, 16, 40).toIso8601String(),
    ),
    _expense(
      'exp-prev-10',
      '',
      'cat-groceries',
      '24.60',
      'Corner store',
      DateTime(prevStart.year, prevStart.month, 22, 19, 5).toIso8601String(),
    ),
    _expense(
      'exp-prev-11',
      '',
      'cat-dining',
      '19.90',
      'Coffee run',
      DateTime(prevStart.year, prevStart.month, 25, 8, 10).toIso8601String(),
    ),
  ];

  final goals = <Map<String, String>>[
    {
      'id': 'goal-current',
      'month': _monthKey(currentStart),
      'amount': '950.0',
      'createdAt': createdAt,
      'updatedAt': updatedAt,
    },
    {
      'id': 'goal-prev',
      'month': _monthKey(prevStart),
      'amount': '950.0',
      'createdAt': createdAt,
      'updatedAt': updatedAt,
    },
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
  await store.writeAll(
    File('${dir.path}/goals.csv'),
    CsvSchema.goalColumns,
    goals,
  );

  stdout.writeln(
    'Seeded ${categories.length} categories, ${budgets.length} budgets, '
    '${expenses.length} expenses and ${goals.length} monthly goals for '
    '${_monthKey(prevStart)} & ${_monthKey(currentStart)} into ${dir.path}',
  );
}

String _monthKey(DateTime date) => '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}';

Map<String, String> _budget(
  String id,
  String name,
  String categoryId,
  double amount,
  DateTime periodStart,
  DateTime periodEnd,
  String createdAt,
  String updatedAt,
) {
  return {
    'id': id,
    'name': name,
    'categoryId': categoryId,
    'amount': amount.toString(),
    'periodStart': periodStart.toIso8601String(),
    'periodEnd': periodEnd.toIso8601String(),
    'createdAt': createdAt,
    'updatedAt': updatedAt,
    'type': 'monthly',
  };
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
