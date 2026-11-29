import 'dart:io';

import 'package:path_provider/path_provider.dart';

class StoragePaths {
  Future<Directory> dataDir() async {
    final documents = await getApplicationDocumentsDirectory();
    final dir = Directory('${documents.path}${Platform.pathSeparator}budgetious');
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

  Future<File> metaFile() async {
    final dir = await dataDir();
    return File('${dir.path}${Platform.pathSeparator}meta.json');
  }
}
