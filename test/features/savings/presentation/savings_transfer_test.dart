import 'dart:io';

import 'package:budgetious/core/csv/csv_store.dart';
import 'package:budgetious/core/storage/storage_paths.dart';
import 'package:budgetious/features/budgets/data/budget_credit_repository.dart';
import 'package:budgetious/features/budgets/data/budget_repository.dart';
import 'package:budgetious/features/budgets/data/budget_spend_source.dart';
import 'package:budgetious/features/budgets/domain/budget.dart';
import 'package:budgetious/features/budgets/presentation/providers.dart';
import 'package:budgetious/features/savings/data/savings_repository.dart';
import 'package:budgetious/features/savings/data/savings_transaction_repository.dart';
import 'package:budgetious/features/savings/presentation/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _TempStoragePaths extends StoragePaths {
  _TempStoragePaths(this.root);

  final Directory root;

  @override
  Future<Directory> dataDir() async => root;
}

void main() {
  late Directory root;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('budgetious_savings_xfer');
  });

  tearDown(() async {
    if (await root.exists()) {
      await root.delete(recursive: true);
    }
  });

  ProviderContainer buildContainer(_TempStoragePaths paths) {
    final store = CsvStore();
    return ProviderContainer(
      overrides: [
        csvStoreProvider.overrideWithValue(store),
        storagePathsProvider.overrideWithValue(paths),
        budgetRepositoryProvider.overrideWith(
          (ref) => BudgetRepository(store: store, paths: paths),
        ),
        budgetSpendSourceProvider.overrideWith(
          (ref) => BudgetSpendSource(store: store, paths: paths),
        ),
        budgetCreditRepositoryProvider.overrideWith(
          (ref) => BudgetCreditRepository(store: store, paths: paths),
        ),
        savingsRepositoryProvider.overrideWith(
          (ref) => SavingsRepository(store: store, paths: paths),
        ),
        savingsTransactionRepositoryProvider.overrideWith(
          (ref) => SavingsTransactionRepository(store: store, paths: paths),
        ),
      ],
    );
  }

  test('withdraw deducts from pot and logs a negative transaction', () async {
    final paths = _TempStoragePaths(root);
    final container = buildContainer(paths);
    addTearDown(container.dispose);

    final pot = await container
        .read(savingsControllerProvider)
        .create(name: 'Emergency', amount: 300);

    await container
        .read(savingsControllerProvider)
        .withdraw(pot.id, 75, note: 'Car repair');

    final pots = await container.read(savingsPotsProvider.future);
    expect(pots.single.amount, 225);

    final history = await container.read(savingsTransactionsProvider.future);
    expect(history.single.amount, -75);
    expect(history.single.note, 'Car repair');
  });

  test('withdraw rejects amounts above pot balance', () async {
    final paths = _TempStoragePaths(root);
    final container = buildContainer(paths);
    addTearDown(container.dispose);

    final pot = await container
        .read(savingsControllerProvider)
        .create(name: 'Emergency', amount: 100);

    await expectLater(
      () => container.read(savingsControllerProvider).withdraw(pot.id, 150),
      throwsA(isA<StateError>()),
    );

    final pots = await container.read(savingsPotsProvider.future);
    expect(pots.single.amount, 100);
  });

  test('transferToBudget deducts pot and credits the target budget', () async {
    final paths = _TempStoragePaths(root);
    final container = buildContainer(paths);
    addTearDown(container.dispose);

    final now = DateTime.now();
    await container.read(budgetRepositoryProvider).saveBudget(
          Budget(
            id: 'b-food',
            name: 'Groceries',
            categoryId: 'cat-food',
            amount: 500,
            periodStart: DateTime(now.year, now.month, 1),
            periodEnd: DateTime(now.year, now.month + 1, 0),
            createdAt: now,
            updatedAt: now,
          ),
        );

    final pot = await container
        .read(savingsControllerProvider)
        .create(name: 'Reserve', amount: 400);

    await container.read(savingsControllerProvider).transferToBudget(
          potId: pot.id,
          budgetId: 'b-food',
          amount: 150,
          budgetName: 'Groceries',
          now: now,
        );

    final pots = await container.read(savingsPotsProvider.future);
    expect(pots.single.amount, 250);

    final history = await container.read(savingsTransactionsProvider.future);
    expect(history.single.amount, -150);
    expect(history.single.note, 'Transferred to Groceries');

    final summaries = await container.read(budgetSummariesProvider.future);
    expect(summaries.single.credit, 150);
    expect(summaries.single.availableAmount, 650);
    expect(summaries.single.remaining, 650);
  });
}
