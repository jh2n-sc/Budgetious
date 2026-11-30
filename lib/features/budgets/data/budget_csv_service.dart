import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:budgetious/core/csv/csv_schema.dart';
import 'package:budgetious/core/storage/storage_paths.dart';
import 'package:csv/csv.dart';
import 'package:file_picker/file_picker.dart';

import '../domain/budget.dart';

/// Native open/save dialogs for `.csv` files.
///
/// Kept as an interface so the picker can be faked in unit tests and so the
/// import/export flow never touches `file_picker` from widgets.
abstract interface class CsvFilePicker {
  /// Returns the content of a `.csv` file the user picked, or `null` if the
  /// dialog was cancelled.
  Future<String?> pickCsvContent({
    String? dialogTitle,
    String? initialDirectory,
  });

  /// Shows a save dialog with [fileName] prefilled and writes [content].
  ///
  /// Returns the saved path, or `null` if the dialog was cancelled.
  Future<String?> saveCsv({
    required String fileName,
    required String content,
    String? dialogTitle,
    String? initialDirectory,
  });
}

/// [CsvFilePicker] backed by the `file_picker` plugin.
///
/// `file_picker` ships native implementations for Linux (XDG portal) and
/// Windows (Win32 common dialogs) as well as Android, iOS and macOS, and its
/// `saveFile` writes the bytes itself on desktop.
class FilePickerCsvFilePicker implements CsvFilePicker {
  const FilePickerCsvFilePicker();

  static const List<String> _extensions = ['csv'];

  @override
  Future<String?> pickCsvContent({
    String? dialogTitle,
    String? initialDirectory,
  }) async {
    final result = await FilePicker.pickFiles(
      dialogTitle: dialogTitle,
      initialDirectory: initialDirectory,
      type: FileType.custom,
      allowedExtensions: _extensions,
    );
    if (result == null || result.files.isEmpty) {
      return null;
    }

    final file = result.files.first;
    final path = file.path;
    if (path != null) {
      return File(path).readAsString();
    }

    final bytes = file.bytes;
    return bytes == null ? null : utf8.decode(bytes);
  }

  @override
  Future<String?> saveCsv({
    required String fileName,
    required String content,
    String? dialogTitle,
    String? initialDirectory,
  }) {
    return FilePicker.saveFile(
      dialogTitle: dialogTitle,
      fileName: fileName,
      initialDirectory: initialDirectory,
      bytes: Uint8List.fromList(utf8.encode(content)),
      type: FileType.custom,
      allowedExtensions: _extensions,
    );
  }
}

/// Encodes and decodes budgets as `.csv`, and moves budget CSV files through
/// the native open/save dialogs.
class BudgetCsvService {
  BudgetCsvService({
    required StoragePaths paths,
    CsvFilePicker? picker,
    CsvToListConverter? reader,
    ListToCsvConverter? writer,
  })  : _paths = paths,
        _picker = picker ?? const FilePickerCsvFilePicker(),
        _reader = reader ??
            const CsvToListConverter(eol: '\n', shouldParseNumbers: false),
        _writer = writer ?? const ListToCsvConverter(eol: '\n');

  static const String defaultFileName = 'budgets.csv';

  final StoragePaths _paths;
  final CsvFilePicker _picker;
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
          type: BudgetType.fromName(values['type']),
        ),
      );
    }

    return budgets;
  }

  /// Lets the user pick a budget CSV file and returns its content.
  Future<String?> pickImportContent() async {
    final dir = await _paths.importsDir();
    return _picker.pickCsvContent(
      dialogTitle: 'Import budget CSV',
      initialDirectory: dir.path,
    );
  }

  /// Encodes [budgets] and lets the user choose where to save them.
  ///
  /// Returns the saved path, or `null` when the dialog was cancelled.
  Future<String?> exportWithPicker(List<Budget> budgets) async {
    final dir = await _paths.exportsDir();
    return _picker.saveCsv(
      fileName: defaultFileName,
      content: encode(budgets),
      dialogTitle: 'Export budget CSV',
      initialDirectory: dir.path,
    );
  }

  static DateTime _parseDate(String? raw, DateTime fallback) {
    if (raw == null || raw.isEmpty) {
      return fallback;
    }
    return DateTime.tryParse(raw) ?? fallback;
  }
}
