import 'package:budgetious/core/csv/csv_store.dart';
import 'package:budgetious/core/domain/category.dart';
import 'package:budgetious/core/domain/month_bounds.dart';
import 'package:budgetious/core/storage/storage_paths.dart';
import 'package:budgetious/features/budgets/presentation/providers.dart';
import 'package:budgetious/features/home/presentation/providers.dart';
import 'package:budgetious/features/savings/presentation/providers.dart';
import 'package:budgetious/features/settings/presentation/providers.dart';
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
  ref.watch(budgetListProvider);
  return ref.watch(budgetLabelRepositoryProvider).fetchBudgetLabels();
});

/// Default filters: scoped to the current budget month (from its start day
/// setting) with no explicit to-date. Explicitly picked dates always win.
ExpenseFilters defaultExpenseFilters(int monthStartDay) {
  return ExpenseFilters(
    fromDate: MonthBounds.monthStart(DateTime.now(), monthStartDay),
  );
}

final expenseFiltersProvider = StateProvider<ExpenseFilters>((ref) {
  return defaultExpenseFilters(
    ref.watch(settingsControllerProvider).monthStartDay,
  );
});

final filteredExpensesProvider = Provider<AsyncValue<List<Expense>>>((ref) {
  final filters = ref.watch(expenseFiltersProvider);
  final categories =
      ref.watch(expenseCategoriesProvider).valueOrNull ?? const <Category>[];
  final categoryLabels = {
    for (final category in categories) category.id: category.name,
  };
  final budgetLabels = ref.watch(expenseBudgetLabelsProvider).valueOrNull ??
      const <String, String>{};
  return ref.watch(expenseListProvider).whenData(
        (expenses) => _sortNewestFirst(
          applyFilters(
            expenses,
            filters,
            categoryLabels: categoryLabels,
            budgetLabels: budgetLabels,
          ),
        ),
      );
});

final filteredTotalProvider = Provider<AsyncValue<double>>((ref) {
  return ref.watch(filteredExpensesProvider).whenData(totalSpent);
});

class ExpenseController {
  const ExpenseController({
    required ExpenseRepository repository,
    required void Function() onChanged,
  })  : _repository = repository,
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
    onChanged: () {
      ref.invalidate(expenseListProvider);
      ref.invalidate(spentByBudgetProvider);
      ref.invalidate(budgetSummariesProvider);
      ref.invalidate(availableLeftoverProvider);
      ref.invalidate(homeDashboardProvider);
      ref.invalidate(homeMonthBoundsProvider);
    },
  );
});

class CategoryController {
  const CategoryController({
    required CategoryRepository repository,
    required void Function() onChanged,
  })  : _repository = repository,
        _onChanged = onChanged;

  final CategoryRepository _repository;
  final void Function() _onChanged;

  Future<void> save(Category category) async {
    await _repository.saveCategory(category);
    _onChanged();
  }

  Future<Category> create({
    required String name,
    required String icon,
    required int colorValue,
    DateTime? now,
  }) async {
    final timestamp = now ?? DateTime.now();
    final category = Category(
      id: 'category-${timestamp.microsecondsSinceEpoch}',
      name: name,
      icon: icon,
      colorValue: colorValue,
      createdAt: timestamp,
      updatedAt: timestamp,
    );
    await save(category);
    return category;
  }

  Future<Category> update(
    Category existing, {
    required String name,
    required String icon,
    required int colorValue,
    DateTime? now,
  }) async {
    final updated = existing.copyWith(
      name: name,
      icon: icon,
      colorValue: colorValue,
      updatedAt: now ?? DateTime.now(),
    );
    await save(updated);
    return updated;
  }

  Future<void> delete(String id) async {
    await _repository.deleteCategory(id);
    _onChanged();
  }
}

final categoryControllerProvider = Provider<CategoryController>((ref) {
  return CategoryController(
    repository: ref.watch(categoryRepositoryProvider),
    onChanged: () {
      ref.invalidate(expenseCategoriesProvider);
      ref.invalidate(categoryListProvider);
      ref.invalidate(homeDashboardProvider);
    },
  );
});

List<Expense> _sortNewestFirst(List<Expense> expenses) {
  final sorted = [...expenses]..sort((a, b) {
      final bySpentAt = b.spentAt.compareTo(a.spentAt);
      if (bySpentAt != 0) {
        return bySpentAt;
      }
      return b.createdAt.compareTo(a.createdAt);
    });
  return sorted;
}
