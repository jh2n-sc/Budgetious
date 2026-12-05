import 'dart:io';

import 'package:budgetious/core/storage/table_registry.dart';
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

  /// Resolves [fileName] inside the app data directory.
  ///
  /// Every table is addressed by file name through [appDataTables], so the
  /// named helpers below are thin aliases kept for existing callers.
  Future<File> fileFor(String fileName) async {
    final dir = await dataDir();
    return File('${dir.path}${Platform.pathSeparator}$fileName');
  }

  Future<File> budgetsFile() => fileFor('budgets.csv');

  Future<File> expensesFile() => fileFor('expenses.csv');

  Future<File> categoriesFile() => fileFor('categories.csv');

  Future<File> savingsFile() => fileFor('savings.csv');

  Future<File> savingsTransactionsFile() => fileFor('savings_transactions.csv');

  Future<File> goalsFile() => fileFor('goals.csv');

  Future<File> leftoversFile() => fileFor('leftovers.csv');

  Future<File> budgetCreditsFile() => fileFor('budget_credits.csv');

  /// Tombstones for deleted rows; synced so deletes propagate between devices.
  Future<File> deletedRecordsFile() => fileFor(deletedRecordsFileName);

  Future<File> metaFile() => fileFor('meta.json');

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
    final files = <File>[];
    for (final table in appDataTables) {
      files.add(await table.resolve(this));
    }
    return files;
  }

  Future<Directory> _ensure(String path) async {
    final dir = Directory(path);
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }
}
