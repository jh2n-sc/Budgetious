import 'dart:io';

import 'package:budgetious/core/storage/storage_paths.dart';
import 'package:budgetious/core/storage/storage_providers.dart';
import 'package:budgetious/features/budgets/domain/budget.dart';
import 'package:budgetious/features/budgets/presentation/providers.dart';
import 'package:budgetious/features/expenses/domain/expense.dart';
import 'package:budgetious/features/expenses/presentation/providers.dart';
import 'package:budgetious/features/goals/domain/monthly_goal.dart';
import 'package:budgetious/features/goals/presentation/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// A [StoragePaths] rooted in a throwaway directory.
class _TempStoragePaths extends StoragePaths {
  _TempStoragePaths(this.root);

  final Directory root;

  @override
  Future<Directory> dataDir() async => root;
}

/// Exposes a [Ref] so tests can drive the container-scoped helpers directly.
final _refProvider = Provider<Ref>((ref) => ref);

void main() {
  late Directory root;
  late _TempStoragePaths paths;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('budgetious_providers_test');
    paths = _TempStoragePaths(root);
  });

  tearDown(() async {
    if (await root.exists()) {
      await root.delete(recursive: true);
    }
  });

  ProviderContainer buildContainer() {
    final container = ProviderContainer(
      overrides: [storagePathsProvider.overrideWithValue(paths)],
    );
    addTearDown(container.dispose);
    return container;
  }

  File tableFile(String fileName) =>
      File('${root.path}${Platform.pathSeparator}$fileName');

  test('one storagePathsProvider override redirects every feature', () async {
    final container = buildContainer();
    final now = DateTime.now();

    expect(identical(container.read(storagePathsProvider), paths), isTrue);

    await container.read(budgetRepositoryProvider).saveBudget(
          Budget(
            id: 'b-food',
            name: 'Groceries',
            categoryId: 'cat-food',
            amount: 250,
            periodStart: DateTime(now.year, now.month, 1),
            periodEnd: DateTime(now.year, now.month + 1, 0),
            createdAt: now,
            updatedAt: now,
          ),
        );
    await container.read(expenseRepositoryProvider).saveExpense(
          Expense(
            id: 'e-1',
            budgetId: 'b-food',
            categoryId: 'cat-food',
            amount: 12.5,
            spentAt: now,
            createdAt: now,
            updatedAt: now,
          ),
        );
    await container.read(goalRepositoryProvider).save(
          MonthlyGoal(
            id: 'goal-1',
            month: DateTime(now.year, now.month),
            amount: 900,
            createdAt: now,
            updatedAt: now,
          ),
        );

    expect(tableFile('budgets.csv').existsSync(), isTrue);
    expect(tableFile('expenses.csv').existsSync(), isTrue);
    expect(tableFile('goals.csv').existsSync(), isTrue);
    expect(await container.read(budgetListProvider.future), hasLength(1));
    expect(await container.read(expenseListProvider.future), hasLength(1));
  });

  test('bumping dataRevisionProvider re-evaluates watching providers',
      () async {
    final container = buildContainer();
    final now = DateTime.now();
    final repository = container.read(budgetRepositoryProvider);

    await repository.saveBudget(
      Budget(
        id: 'b-1',
        name: 'Rent',
        categoryId: 'cat-home',
        amount: 1000,
        periodStart: DateTime(now.year, now.month, 1),
        periodEnd: DateTime(now.year, now.month + 1, 0),
        createdAt: now,
        updatedAt: now,
      ),
    );
    expect(await container.read(budgetListProvider.future), hasLength(1));

    // A second write alone does not refresh the cached read provider.
    await repository.saveBudget(
      Budget(
        id: 'b-2',
        name: 'Food',
        categoryId: 'cat-food',
        amount: 400,
        periodStart: DateTime(now.year, now.month, 1),
        periodEnd: DateTime(now.year, now.month + 1, 0),
        createdAt: now,
        updatedAt: now,
      ),
    );
    expect(await container.read(budgetListProvider.future), hasLength(1));

    container.read(dataRevisionProvider.notifier).state++;
    expect(await container.read(budgetListProvider.future), hasLength(2));
  });

  test('notifyLocalDataChanged bumps the revision and refreshes readers',
      () async {
    final container = buildContainer();
    final now = DateTime.now();
    final repository = container.read(budgetRepositoryProvider);

    expect(container.read(dataRevisionProvider), 0);

    await repository.saveBudget(
      Budget(
        id: 'b-1',
        name: 'Rent',
        categoryId: 'cat-home',
        amount: 1000,
        periodStart: DateTime(now.year, now.month, 1),
        periodEnd: DateTime(now.year, now.month + 1, 0),
        createdAt: now,
        updatedAt: now,
      ),
    );
    expect(await container.read(budgetListProvider.future), isNotEmpty);

    await repository.saveBudget(
      Budget(
        id: 'b-2',
        name: 'Food',
        categoryId: 'cat-food',
        amount: 400,
        periodStart: DateTime(now.year, now.month, 1),
        periodEnd: DateTime(now.year, now.month + 1, 0),
        createdAt: now,
        updatedAt: now,
      ),
    );

    notifyLocalDataChanged(container.read(_refProvider));

    expect(container.read(dataRevisionProvider), 1);
    expect(await container.read(budgetListProvider.future), hasLength(2));
  });
}
