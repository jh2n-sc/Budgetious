import 'dart:io';

import 'package:budgetious/core/csv/csv_schema.dart';
import 'package:budgetious/core/storage/storage_paths.dart';
import 'package:csv/csv.dart';

import '../domain/budget.dart';

/// Encodes and decodes budgets as `.csv`, and reads/writes the import and
/// export folders under the app data directory.
class BudgetCsvService {
  BudgetCsvService({
    required StoragePaths paths,
    CsvToListConverter? reader,
    ListToCsvConverter? writer,
  })  : _paths = paths,
        _reader = reader ??
            const CsvToListConverter(eol: '\n', shouldParseNumbers: false),
        _writer = writer ?? const ListToCsvConverter(eol: '\n');

  final StoragePaths _paths;
  final CsvToListConverter _reader;
  final ListToCsvConverter _writer;

  String encode(List<Budget> budgets) {
    return _writer.convert([
      CsvSchema.budgetColumns,
      for (final budget in budgets) budget.toCsvRow(),
    ]);
  }

  List<Budget> decode(String content) {
    final rows = _reader.convert(content);
    if (rows.isEmpty) {
      return const [];
    }

    final first = rows.first.map((cell) => cell.toString().trim()).toList();
    final hasHeader = first.contains('id') && first.contains('name');
    final headers = hasHeader ? first : CsvSchema.budgetColumns;
    final dataRows = hasHeader ? rows.skip(1) : rows;
    final now = DateTime.now();
    final budgets = <Budget>[];

    var line = hasHeader ? 1 : 0;
    for (final row in dataRows) {
      line += 1;
      final values = <String, String>{};
      for (var i = 0; i < headers.length; i++) {
        values[headers[i]] = i < row.length ? row[i].toString().trim() : '';
      }
      if (values.values.every((value) => value.isEmpty)) {
        continue;
      }

      final id = values['id'] ?? '';
      final name = values['name'] ?? '';
      final categoryId = values['categoryId'] ?? '';
      final amount = double.tryParse(values['amount'] ?? '');
      if (id.isEmpty || name.isEmpty || amount == null) {
        throw FormatException(
          'Budget CSV row $line needs an id, name and numeric amount.',
        );
      }

      final periodStart = _parseDate(values['periodStart'], now);
      final periodEnd = _parseDate(values['periodEnd'], periodStart);

      budgets.add(
        Budget(
          id: id,
          name: name,
          categoryId: categoryId,
          amount: amount,
          periodStart: periodStart,
          periodEnd: periodEnd,
          createdAt: _parseDate(values['createdAt'], now),
          updatedAt: _parseDate(values['updatedAt'], now),
        ),
      );
    }

    return budgets;
  }

  /// Writes [budgets] to a timestamped file in the exports folder.
  Future<File> exportToFile(List<Budget> budgets, {DateTime? now}) async {
    final dir = await _paths.exportsDir();
    final stamp = _timestamp(now ?? DateTime.now());
    final file = File('${dir.path}${Platform.pathSeparator}budgets_$stamp.csv');
    await file.writeAsString(encode(budgets), flush: true);
    return file;
  }

  /// CSV files the user has placed in the imports folder, newest first.
  Future<List<File>> importFiles() async {
    final dir = await _paths.importsDir();
    if (!await dir.exists()) {
      return const [];
    }

    final files = <File>[];
    await for (final entity in dir.list()) {
      if (entity is File && entity.path.toLowerCase().endsWith('.csv')) {
        files.add(entity);
      }
    }
    files.sort((a, b) => b.path.compareTo(a.path));
    return files;
  }

  static DateTime _parseDate(String? raw, DateTime fallback) {
    if (raw == null || raw.isEmpty) {
      return fallback;
    }
    return DateTime.tryParse(raw) ?? fallback;
  }

  static String _timestamp(DateTime time) {
    String pad(int value) => value.toString().padLeft(2, '0');
    return '${time.year}${pad(time.month)}${pad(time.day)}_'
        '${pad(time.hour)}${pad(time.minute)}${pad(time.second)}';
  }
}
