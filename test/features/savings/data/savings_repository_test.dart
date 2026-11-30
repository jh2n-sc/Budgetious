import 'dart:io';

import 'package:budgetious/core/csv/csv_store.dart';
import 'package:budgetious/core/storage/storage_paths.dart';
import 'package:budgetious/features/savings/data/savings_repository.dart';
import 'package:budgetious/features/savings/domain/savings_pot.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockStoragePaths extends Mock implements StoragePaths {}

void main() {
  late Directory tempDir;
  late File savingsFile;
  late SavingsRepository repository;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('savings_repo_test_');
    savingsFile = File('${tempDir.path}/savings.csv');
    final paths = MockStoragePaths();
    when(() => paths.savingsFile()).thenAnswer((_) async => savingsFile);
    repository = SavingsRepository(store: CsvStore(), paths: paths);
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  SavingsPot pot(String id, String name, double amount) {
    final now = DateTime(2026, 1, 1);
    return SavingsPot(
      id: id,
      name: name,
      amount: amount,
      createdAt: now,
      updatedAt: now,
    );
  }

  test('saves and lists pots', () async {
    await repository.savePot(pot('s1', 'Vacation', 250));
    await repository.savePot(pot('s2', 'Emergency', 1000));

    final pots = await repository.fetchPots();
    expect(pots, hasLength(2));
    final names = {for (final p in pots) p.id: p.name};
    expect(names['s1'], 'Vacation');
    expect(names['s2'], 'Emergency');
  });

  test('addAmount increases a pot balance', () async {
    await repository.savePot(pot('s1', 'Vacation', 250));

    await repository.addAmount('s1', 100);

    final pots = await repository.fetchPots();
    expect(pots.single.amount, 350);
  });

  test('deletePot removes the matching pot', () async {
    await repository.savePot(pot('s1', 'Vacation', 250));
    await repository.savePot(pot('s2', 'Emergency', 1000));

    await repository.deletePot('s1');

    final pots = await repository.fetchPots();
    expect(pots, hasLength(1));
    expect(pots.single.id, 's2');
  });
}
