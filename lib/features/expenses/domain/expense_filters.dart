import 'expense.dart';

class ExpenseFilters {
  const ExpenseFilters({
    this.categoryId,
    this.budgetId,
    this.fromDate,
    this.toDate,
  });

  final String? categoryId;
  final String? budgetId;
  final DateTime? fromDate;
  final DateTime? toDate;

  ExpenseFilters copyWith({
    String? categoryId,
    String? budgetId,
    DateTime? fromDate,
    DateTime? toDate,
  }) {
    return ExpenseFilters(
      categoryId: categoryId ?? this.categoryId,
      budgetId: budgetId ?? this.budgetId,
      fromDate: fromDate ?? this.fromDate,
      toDate: toDate ?? this.toDate,
    );
  }

  bool get isActive =>
      categoryId != null ||
      budgetId != null ||
      fromDate != null ||
      toDate != null;

  @override
  bool operator ==(Object other) {
    return other is ExpenseFilters &&
        other.categoryId == categoryId &&
        other.budgetId == budgetId &&
        other.fromDate == fromDate &&
        other.toDate == toDate;
  }

  @override
  int get hashCode => Object.hash(categoryId, budgetId, fromDate, toDate);
}

List<Expense> applyFilters(
  List<Expense> expenses,
  ExpenseFilters filters,
) {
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
    if (filters.toDate != null && expense.spentAt.isAfter(filters.toDate!)) {
      return false;
    }
    return true;
  }).toList(growable: false);
}

double totalSpent(List<Expense> expenses) {
  var total = 0.0;
  for (final expense in expenses) {
    total += expense.amount;
  }
  return total;
}
