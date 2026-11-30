import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:budgetious/core/csv/csv_schema.dart';
import 'package:budgetious/core/csv/csv_store.dart';
import 'package:budgetious/core/storage/storage_paths.dart';
import 'package:budgetious/features/budgets/data/budget_csv_service.dart';
import 'package:budgetious/features/budgets/data/budget_repository.dart';
import 'package:file_picker/file_picker.dart';

/// Native open/save dialogs used by the Sync CSV archive.
///
/// An interface so the flow can be faked in tests and so widgets never touch
/// the `file_picker` plugin directly.
abstract interface class CsvArchivePicker {
  /// Opens a multi-select picker for `.csv` files.
  Future<List<File>> pickCsvFiles({String? dialogTitle});

  /// Shows a save dialog prefilled with [fileName] and writes [content].
  ///
  /// Returns the saved path, or `null` when the dialog was cancelled.
  Future<String?> saveCsv({
    required String fileName,
    required String content,
    String? dialogTitle,
  });
}

/// [CsvArchivePicker] backed by `file_picker`.
///
/// `file_picker` ships native implementations for Linux (XDG portal), Windows
/// (Win32 common dialogs), Android and iOS. Its `saveFile` writes the bytes
/// itself, which keeps the export working on mobile scoped storage.
class FilePickerCsvArchivePicker implements CsvArchivePicker {
  const FilePickerCsvArchivePicker();

  static const List<String> _extensions = ['csv'];

  @override
  Future<List<File>> pickCsvFiles({String? dialogTitle}) async {
    final result = await FilePicker.pickFiles(
      dialogTitle: dialogTitle,
      type: FileType.custom,
      allowedExtensions: _extensions,
    );
    if (result == null) {
      return const [];
    }

    return [
      for (final file in result.files)
        if (file.path != null) File(file.path!),
    ];
  }

  @override
  Future<String?> saveCsv({
    required String fileName,
    required String content,
    String? dialogTitle,
  }) {
    return FilePicker.saveFile(
      dialogTitle: dialogTitle,
      fileName: fileName,
      bytes: Uint8List.fromList(utf8.encode(content)),
      type: FileType.custom,
      allowedExtensions: _extensions,
    );
  }
}

/// Number of rows imported from each local CSV file.
class CsvImportSummary {
  const CsvImportSummary({
    this.budgets = 0,
    this.expenses = 0,
    this.categories = 0,
    this.savings = 0,
    this.goals = 0,
    this.skipped = 0,
  });

  final int budgets;
  final int expenses;
  final int categories;
  final int savings;
  final int goals;
  final int skipped;

  int get total => budgets + expenses + categories + savings + goals;
}

enum _ArchiveKind { budgets, expenses, categories, savings, goals }

/// Imports and exports the local CSV files (`budgets.csv`, `expenses.csv`,
/// `categories.csv`) through native file dialogs.
///
/// Encoding/decoding is delegated to the existing [BudgetCsvService],
/// [BudgetRepository] and [CsvStore]/[CsvSchema] so no CSV format lives here.
class SyncCsvArchiveService {
  SyncCsvArchiveService({
    required StoragePaths paths,
    required CsvStore store,
    required BudgetCsvService budgetCsv,
    required BudgetRepository budgets,
    CsvArchivePicker? picker,
  })  : _paths = paths,
        _store = store,
        _budgetCsv = budgetCsv,
        _budgets = budgets,
        _picker = picker ?? const FilePickerCsvArchivePicker();

  static const String budgetsFileName = 'budgets.csv';
  static const String expensesFileName = 'expenses.csv';
  static const String categoriesFileName = 'categories.csv';
  static const String savingsFileName = 'savings.csv';
  static const String goalsFileName = 'goals.csv';

  final StoragePaths _paths;
  final CsvStore _store;
  final BudgetCsvService _budgetCsv;
  final BudgetRepository _budgets;
  final CsvArchivePicker _picker;

  /// Saves each non-empty local CSV file through its own save dialog.
  ///
  /// Returns the file names actually saved; cancelling a dialog skips only
  /// that file.
  Future<List<String>> exportAll() async {
    final saved = <String>[];

    for (final target in [
      (budgetsFileName, await _paths.budgetsFile()),
      (expensesFileName, await _paths.expensesFile()),
      (categoriesFileName, await _paths.categoriesFile()),
      (savingsFileName, await _paths.savingsFile()),
      (goalsFileName, await _paths.goalsFile()),
    ]) {
      final (fileName, file) = target;
      if (!await file.exists()) {
        continue;
      }
      final path = await _picker.saveCsv(
        fileName: fileName,
        content: await file.readAsString(),
        dialogTitle: 'Export $fileName',
      );
      if (path != null) {
        saved.add(fileName);
      }
    }

    return saved;
  }

  /// Picks one or more CSV files and merges the rows they contain into the
  /// local files, upserting by id so existing data survives.
  Future<CsvImportSummary> importAll() async {
    final files = await _picker.pickCsvFiles(dialogTitle: 'Import CSV files');
    var budgets = 0;
    var expenses = 0;
    var categories = 0;
    var savings = 0;
    var goals = 0;
    var skipped = 0;

    for (final file in files) {
      final kind = await _classify(file);
      switch (kind) {
        case _ArchiveKind.budgets:
          final parsed = _budgetCsv.decode(await file.readAsString());
          await _budgets.importBudgets(parsed);
          budgets += parsed.length;
        case _ArchiveKind.expenses:
          final rows = await _store.readAll(file);
          await _mergeInto(
            await _paths.expensesFile(),
            CsvSchema.expenseColumns,
            rows,
          );
          expenses += rows.length;
        case _ArchiveKind.categories:
          final rows = await _store.readAll(file);
          await _mergeInto(
            await _paths.categoriesFile(),
            CsvSchema.categoryColumns,
            rows,
          );
          categories += rows.length;
        case _ArchiveKind.savings:
          final rows = await _store.readAll(file);
          await _mergeInto(
            await _paths.savingsFile(),
            CsvSchema.savingsColumns,
            rows,
          );
          savings += rows.length;
        case _ArchiveKind.goals:
          final rows = await _store.readAll(file);
          await _mergeInto(
            await _paths.goalsFile(),
            CsvSchema.goalColumns,
            rows,
            key: 'month',
          );
          goals += rows.length;
        case null:
          skipped++;
      }
    }

    return CsvImportSummary(
      budgets: budgets,
      expenses: expenses,
      categories: categories,
      savings: savings,
      goals: goals,
      skipped: skipped,
    );
  }

  Future<void> _mergeInto(
    File localFile,
    List<String> headers,
    List<Map<String, String>> incoming, {
    String key = 'id',
  }) async {
    final existing = await _store.readAll(localFile);
    final byKey = <String, Map<String, String>>{
      for (final row in existing)
        if ((row[key] ?? '').isNotEmpty) row[key]!: row,
    };
    for (final row in incoming) {
      final value = row[key] ?? '';
      if (value.isNotEmpty) {
        byKey[value] = row;
      }
    }
    await _store.writeAll(localFile, headers, byKey.values.toList());
  }

  /// Identifies a CSV file by its header row, falling back to its file name.
  Future<_ArchiveKind?> _classify(File file) async {
    final content = await file.readAsString();
    final headerLine = content
        .split(RegExp('\r?\n'))
        .firstWhere((line) => line.trim().isNotEmpty, orElse: () => '');
    final headers = headerLine
        .split(',')
        .map((header) => header.trim().toLowerCase())
        .toSet();
    if (headers.contains('spentat')) {
      return _ArchiveKind.expenses;
    }
    if (headers.contains('colorvalue')) {
      return _ArchiveKind.categories;
    }
    if (headers.contains('month')) {
      return _ArchiveKind.goals;
    }
    if (headers.contains('periodstart')) {
      return _ArchiveKind.budgets;
    }

    final name = file.uri.pathSegments.last.toLowerCase();
    if (name.contains('saving')) {
      return _ArchiveKind.savings;
    }
    if (name.contains('goal')) {
      return _ArchiveKind.goals;
    }
    if (name.contains('budget')) {
      return _ArchiveKind.budgets;
    }
    if (name.contains('expense')) {
      return _ArchiveKind.expenses;
    }
    if (name.contains('categor')) {
      return _ArchiveKind.categories;
    }
    // Savings and budgets both use `name`; savings also has `amount` but no
    // `periodStart`, so headers alone can distinguish them.
    if (headers.contains('name') && headers.contains('amount')) {
      return _ArchiveKind.savings;
    }
    if (headers.contains('name')) {
      return _ArchiveKind.budgets;
    }
    return null;
  }
}
