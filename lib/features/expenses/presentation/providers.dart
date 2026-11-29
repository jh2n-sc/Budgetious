import 'package:budgetious/core/csv/csv_store.dart';
import 'package:budgetious/core/domain/category.dart';
import 'package:budgetious/core/storage/storage_paths.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/budget_label_repository.dart';
import '../data/category_repository.dart';
import '../data/expense_repository.dart';
import '../domain/expense.dart';
import '../domain/expense_filters.dart';

final _csvStoreProvider = Provider<CsvStore>((ref) => CsvStore());

final _storagePathsProvider = Provider<StoragePaths>((ref) => StoragePaths());

final expenseRepositoryProvider = Provider<ExpenseRepository>((ref) {
  return ExpenseRepository(
    csvStore: ref.watch(_csvStoreProvider),
    storagePaths: ref.watch(_storagePathsProvider),
  );
});

final categoryRepositoryProvider = Provider<CategoryRepository>((ref) {
  return CategoryRepository(
    csvStore: ref.watch(_csvStoreProvider),
    storagePaths: ref.watch(_storagePathsProvider),
  );
});

final budgetLabelRepositoryProvider = Provider<BudgetLabelRepository>((ref) {
  return BudgetLabelRepository(
    csvStore: ref.watch(_csvStoreProvider),
    storagePaths: ref.watch(_storagePathsProvider),
  );
});

final expenseListProvider = FutureProvider<List<Expense>>((ref) {
  return ref.watch(expenseRepositoryProvider).fetchExpenses();
});

final expenseCategoriesProvider = FutureProvider<List<Category>>((ref) {
  return ref.watch(categoryRepositoryProvider).fetchCategories();
});

final expenseBudgetLabelsProvider = FutureProvider<Map<String, String>>((ref) {
  return ref.watch(budgetLabelRepositoryProvider).fetchBudgetLabels();
});

final expenseFiltersProvider = StateProvider<ExpenseFilters>((ref) {
  return const ExpenseFilters();
});

final filteredExpensesProvider = Provider<AsyncValue<List<Expense>>>((ref) {
  final filters = ref.watch(expenseFiltersProvider);
  return ref
      .watch(expenseListProvider)
      .whenData((expenses) => applyFilters(expenses, filters));
});

final filteredTotalProvider = Provider<AsyncValue<double>>((ref) {
  return ref.watch(filteredExpensesProvider).whenData(totalSpent);
});

class ExpenseController {
  const ExpenseController({
    required ExpenseRepository repository,
    required void Function() onChanged,
  }) : _repository = repository,
       _onChanged = onChanged;

  final ExpenseRepository _repository;
  final void Function() _onChanged;

  Future<void> save(Expense expense) async {
    await _repository.saveExpense(expense);
    _onChanged();
  }

  Future<void> delete(String id) async {
    await _repository.deleteExpense(id);
    _onChanged();
  }
}

final expenseControllerProvider = Provider<ExpenseController>((ref) {
  return ExpenseController(
    repository: ref.watch(expenseRepositoryProvider),
    onChanged: () => ref.invalidate(expenseListProvider),
  );
});
