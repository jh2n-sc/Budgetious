import 'dart:io';

import 'package:path_provider/path_provider.dart';

class StoragePaths {
  Future<Directory> dataDir() async {
    final documents = await getApplicationDocumentsDirectory();
    final dir =
        Directory('${documents.path}${Platform.pathSeparator}budgetious');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<File> budgetsFile() async {
    final dir = await dataDir();
    return File('${dir.path}${Platform.pathSeparator}budgets.csv');
  }

  Future<File> expensesFile() async {
    final dir = await dataDir();
    return File('${dir.path}${Platform.pathSeparator}expenses.csv');
  }

  Future<File> categoriesFile() async {
    final dir = await dataDir();
    return File('${dir.path}${Platform.pathSeparator}categories.csv');
  }

  Future<File> savingsFile() async {
    final dir = await dataDir();
    return File('${dir.path}${Platform.pathSeparator}savings.csv');
  }

  Future<File> savingsTransactionsFile() async {
    final dir = await dataDir();
    return File(
      '${dir.path}${Platform.pathSeparator}savings_transactions.csv',
    );
  }

  Future<File> goalsFile() async {
    final dir = await dataDir();
    return File('${dir.path}${Platform.pathSeparator}goals.csv');
  }

  Future<File> leftoversFile() async {
    final dir = await dataDir();
    return File('${dir.path}${Platform.pathSeparator}leftovers.csv');
  }

  Future<File> budgetCreditsFile() async {
    final dir = await dataDir();
    return File('${dir.path}${Platform.pathSeparator}budget_credits.csv');
  }

  /// Tombstones for deleted rows; synced so deletes propagate between devices.
  Future<File> deletedRecordsFile() async {
    final dir = await dataDir();
    return File('${dir.path}${Platform.pathSeparator}deleted_records.csv');
  }

  Future<File> metaFile() async {
    final dir = await dataDir();
    return File('${dir.path}${Platform.pathSeparator}meta.json');
  }

  /// Folder budget CSV backups are written to.
  Future<Directory> exportsDir() async {
    final dir = await dataDir();
    return _ensure('${dir.path}${Platform.pathSeparator}exports');
  }

  /// Folder budget CSV files are read from on import.
  Future<Directory> importsDir() async {
    final dir = await dataDir();
    return _ensure('${dir.path}${Platform.pathSeparator}imports');
  }

  /// Folder timestamped local snapshots are written to before a cloud sync.
  Future<Directory> backupsDir() async {
    final dir = await dataDir();
    return _ensure('${dir.path}${Platform.pathSeparator}backups');
  }

  /// The local CSV files that participate in cloud sync and backups.
  Future<List<File>> syncedFiles() async {
    return [
      await budgetsFile(),
      await expensesFile(),
      await categoriesFile(),
      await savingsFile(),
      await savingsTransactionsFile(),
      await goalsFile(),
      await leftoversFile(),
      await budgetCreditsFile(),
      await deletedRecordsFile(),
    ];
  }

  Future<Directory> _ensure(String path) async {
    final dir = Directory(path);
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }
}
