import 'expense.dart';

class ExpenseFilters {
  const ExpenseFilters({
    this.categoryId,
    this.budgetId,
    this.fromDate,
    this.toDate,
    this.searchQuery = '',
  });

  final String? categoryId;
  final String? budgetId;
  final DateTime? fromDate;
  final DateTime? toDate;
  final String searchQuery;

  ExpenseFilters withCategory(String? categoryId) => ExpenseFilters(
        categoryId: categoryId,
        budgetId: budgetId,
        fromDate: fromDate,
        toDate: toDate,
        searchQuery: searchQuery,
      );

  ExpenseFilters clearCategory() => withCategory(null);

  ExpenseFilters withBudget(String? budgetId) => ExpenseFilters(
        categoryId: categoryId,
        budgetId: budgetId,
        fromDate: fromDate,
        toDate: toDate,
        searchQuery: searchQuery,
      );

  ExpenseFilters clearBudget() => withBudget(null);

  /// A `null` bound keeps the current one; use the `clear` methods to drop it.
  ExpenseFilters withDateRange({DateTime? fromDate, DateTime? toDate}) =>
      ExpenseFilters(
        categoryId: categoryId,
        budgetId: budgetId,
        fromDate: fromDate ?? this.fromDate,
        toDate: toDate ?? this.toDate,
        searchQuery: searchQuery,
      );

  ExpenseFilters clearDateRange() => ExpenseFilters(
        categoryId: categoryId,
        budgetId: budgetId,
        searchQuery: searchQuery,
      );

  ExpenseFilters clearFromDate() => ExpenseFilters(
        categoryId: categoryId,
        budgetId: budgetId,
        toDate: toDate,
        searchQuery: searchQuery,
      );

  ExpenseFilters clearToDate() => ExpenseFilters(
        categoryId: categoryId,
        budgetId: budgetId,
        fromDate: fromDate,
        searchQuery: searchQuery,
      );

  ExpenseFilters withSearchQuery(String searchQuery) => ExpenseFilters(
        categoryId: categoryId,
        budgetId: budgetId,
        fromDate: fromDate,
        toDate: toDate,
        searchQuery: searchQuery,
      );

  ExpenseFilters clearSearchQuery() => withSearchQuery('');

  bool get isActive =>
      categoryId != null ||
      budgetId != null ||
      fromDate != null ||
      toDate != null ||
      searchQuery.trim().isNotEmpty;

  /// How many non-search filters differ from [defaults], for the filter badge.
  int activeCountComparedTo(ExpenseFilters defaults) {
    var count = 0;
    if (categoryId != defaults.categoryId) {
      count++;
    }
    if (budgetId != defaults.budgetId) {
      count++;
    }
    if (fromDate != defaults.fromDate) {
      count++;
    }
    if (toDate != defaults.toDate) {
      count++;
    }
    return count;
  }

  @override
  bool operator ==(Object other) {
    return other is ExpenseFilters &&
        other.categoryId == categoryId &&
        other.budgetId == budgetId &&
        other.fromDate == fromDate &&
        other.toDate == toDate &&
        other.searchQuery == searchQuery;
  }

  @override
  int get hashCode =>
      Object.hash(categoryId, budgetId, fromDate, toDate, searchQuery);
}

List<Expense> applyFilters(
  List<Expense> expenses,
  ExpenseFilters filters, {
  Map<String, String> categoryLabels = const {},
  Map<String, String> budgetLabels = const {},
}) {
  final query = filters.searchQuery.trim().toLowerCase();

  return expenses.where((expense) {
    if (filters.categoryId != null &&
        expense.categoryId != filters.categoryId) {
      return false;
    }
    if (filters.budgetId != null && expense.budgetId != filters.budgetId) {
      return false;
    }
    if (filters.fromDate != null &&
        expense.spentAt.isBefore(filters.fromDate!)) {
      return false;
    }
    if (filters.toDate != null && !_isWithinEndDate(expense, filters.toDate!)) {
      return false;
    }
    if (query.isNotEmpty &&
        !_matchesQuery(
          expense,
          query,
          categoryLabels: categoryLabels,
          budgetLabels: budgetLabels,
        )) {
      return false;
    }
    return true;
  }).toList(growable: false);
}

bool _matchesQuery(
  Expense expense,
  String query, {
  required Map<String, String> categoryLabels,
  required Map<String, String> budgetLabels,
}) {
  final title = expense.title;
  if (title != null && title.toLowerCase().contains(query)) {
    return true;
  }
  final note = expense.note;
  if (note != null && note.toLowerCase().contains(query)) {
    return true;
  }
  final categoryLabel = categoryLabels[expense.categoryId];
  if (categoryLabel != null && categoryLabel.toLowerCase().contains(query)) {
    return true;
  }
  if (expense.budgetId != null) {
    final budgetLabel = budgetLabels[expense.budgetId];
    if (budgetLabel != null && budgetLabel.toLowerCase().contains(query)) {
      return true;
    }
  }
  if (expense.amount.toString().contains(query) ||
      expense.amount.toStringAsFixed(2).contains(query)) {
    return true;
  }
  return false;
}

double totalSpent(List<Expense> expenses) {
  var total = 0.0;
  for (final expense in expenses) {
    total += expense.amount;
  }
  return total;
}

/// The to-date is inclusive of the whole selected day, so an expense is only
/// rejected when it happened after the last millisecond of that day.
bool _isWithinEndDate(Expense expense, DateTime toDate) {
  final endOfDay =
      DateTime(toDate.year, toDate.month, toDate.day, 23, 59, 59, 999);
  return !expense.spentAt.isAfter(endOfDay);
}
