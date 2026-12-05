import 'package:budgetious/features/budgets/data/budget_repository.dart';
import 'package:budgetious/features/budgets/domain/budget.dart';
import 'package:budgetious/features/budgets/presentation/providers.dart';
import 'package:budgetious/core/csv/csv_store.dart';
import 'package:budgetious/core/storage/storage_paths.dart';
import 'package:flutter_test/flutter_test.dart';

/// Records budget mutations instead of writing CSV files.
class _FakeBudgetRepository extends BudgetRepository {
  _FakeBudgetRepository() : super(store: CsvStore(), paths: StoragePaths());

  final List<Budget> saved = <Budget>[];
  final Map<String, double> addedMoney = <String, double>{};
  final List<String> deleted = <String>[];

  @override
  Future<void> saveBudget(Budget budget) async {
    saved.add(budget);
  }

  @override
  Future<void> addMoney(String id, double delta) async {
    addedMoney[id] = delta;
  }

  @override
  Future<void> deleteBudget(String id) async {
    deleted.add(id);
  }
}

void main() {
  late _FakeBudgetRepository repository;

  setUp(() {
    repository = _FakeBudgetRepository();
  });

  Budget budget({String id = 'budget-1', double amount = 500}) {
    return Budget(
      id: id,
      name: 'Food',
      categoryId: 'cat-food',
      amount: amount,
      periodStart: DateTime(2026, 3),
      periodEnd: DateTime(2026, 3, 31),
      createdAt: DateTime(2026, 3, 1),
      updatedAt: DateTime(2026, 3, 1),
    );
  }

  test('saveBudget creates a budget with a generated id and timestamps',
      () async {
    final controller = BudgetController(
      repository: repository,
      onChanged: () {},
    );

    final saved = await controller.saveBudget(
      name: 'Groceries',
      categoryId: 'cat-food',
      amount: 300,
      periodStart: DateTime(2026, 4),
      periodEnd: DateTime(2026, 4, 30),
      type: BudgetType.offBudget,
      now: DateTime(2026, 4, 2, 10),
    );

    expect(
        saved.id, 'budget-${DateTime(2026, 4, 2, 10).microsecondsSinceEpoch}');
    expect(saved.name, 'Groceries');
    expect(saved.amount, 300);
    expect(saved.type, BudgetType.offBudget);
    expect(saved.createdAt, DateTime(2026, 4, 2, 10));
    expect(saved.updatedAt, DateTime(2026, 4, 2, 10));
    expect(repository.saved.single, same(saved));
  });

  test('saveBudget keeps the id and creation time of the edited budget',
      () async {
    final controller = BudgetController(
      repository: repository,
      onChanged: () {},
    );
    final existing = budget();

    final saved = await controller.saveBudget(
      existing: existing,
      name: 'Food & drink',
      categoryId: 'cat-food',
      amount: 650,
      periodStart: existing.periodStart,
      periodEnd: existing.periodEnd,
      now: DateTime(2026, 3, 20),
    );

    expect(saved.id, existing.id);
    expect(saved.createdAt, existing.createdAt);
    expect(saved.updatedAt, DateTime(2026, 3, 20));
    expect(saved.amount, 650);
    expect(saved.name, 'Food & drink');
    expect(repository.saved.single.amount, 650);
  });

  test('addMoney tops up an existing budget and ignores non-positive amounts',
      () async {
    final controller = BudgetController(
      repository: repository,
      onChanged: () {},
    );

    await controller.addMoney(budget(), 250);
    await controller.addMoney(budget(), 0);
    await controller.addMoney(budget(), -40);

    expect(repository.addedMoney, {'budget-1': 250});
  });

  test('deleteBudget deletes by id', () async {
    final controller = BudgetController(
      repository: repository,
      onChanged: () {},
    );

    await controller.deleteBudget(budget(id: 'budget-9'));

    expect(repository.deleted, ['budget-9']);
  });

  test('every mutation notifies its listeners', () async {
    var changes = 0;
    final controller = BudgetController(
      repository: repository,
      onChanged: () => changes += 1,
    );

    await controller.saveBudget(
      name: 'Food',
      categoryId: 'cat-food',
      amount: 100,
      periodStart: DateTime(2026, 3),
      periodEnd: DateTime(2026, 3, 31),
    );
    await controller.addMoney(budget(), 10);
    await controller.deleteBudget(budget());
    controller.refresh();

    expect(changes, 4);
  });

  test('latestBudget returns the most recently updated budget', () {
    final older = budget(id: 'older').copyWith(updatedAt: DateTime(2026, 3, 1));
    final newer = budget(id: 'newer').copyWith(updatedAt: DateTime(2026, 3, 9));

    expect(BudgetController.latestBudget([older, newer]), same(newer));
    expect(BudgetController.latestBudget([newer, older]), same(newer));
    expect(BudgetController.latestBudget(const []), isNull);
  });
}
