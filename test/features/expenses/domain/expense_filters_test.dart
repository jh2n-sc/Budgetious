import 'package:budgetious/features/expenses/domain/expense.dart';
import 'package:budgetious/features/expenses/domain/expense_filters.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Expense buildExpense({
    String id = 'exp-1',
    String? budgetId,
    String categoryId = 'cat-1',
    double amount = 10,
    String? note = 'note',
    DateTime? spentAt,
  }) {
    final at = DateTime.utc(2026, 3, 15, 12);
    return Expense(
      id: id,
      budgetId: budgetId,
      categoryId: categoryId,
      amount: amount,
      note: note,
      spentAt: spentAt ?? at,
      createdAt: at,
      updatedAt: at,
    );
  }

  group('applyFilters', () {
    final expenses = [
      buildExpense(id: 'a', categoryId: 'cat-1', amount: 10),
      buildExpense(
        id: 'b',
        categoryId: 'cat-2',
        amount: 20,
        spentAt: DateTime.utc(2026, 2, 1),
      ),
      buildExpense(
        id: 'c',
        categoryId: 'cat-1',
        amount: 30,
        budgetId: 'budget-1',
        spentAt: DateTime.utc(2026, 4, 1),
      ),
    ];

    test('empty filters return all expenses', () {
      expect(applyFilters(expenses, const ExpenseFilters()), expenses);
    });

    test('filters by category', () {
      final result = applyFilters(
        expenses,
        const ExpenseFilters(categoryId: 'cat-1'),
      );
      expect(result.map((e) => e.id), ['a', 'c']);
    });

    test('filters by budget', () {
      final result = applyFilters(
        expenses,
        const ExpenseFilters(budgetId: 'budget-1'),
      );
      expect(result.map((e) => e.id), ['c']);
    });

    test('filters by date range inclusive', () {
      final result = applyFilters(
        expenses,
        ExpenseFilters(
          fromDate: DateTime.utc(2026, 2, 1),
          toDate: DateTime.utc(2026, 3, 15, 12),
        ),
      );
      expect(result.map((e) => e.id), ['a', 'b']);
    });

    test('combines category and date filters', () {
      final result = applyFilters(
        expenses,
        ExpenseFilters(
          categoryId: 'cat-1',
          fromDate: DateTime.utc(2026, 3, 1),
        ),
      );
      expect(result.map((e) => e.id), ['a', 'c']);
    });

    test('returns a new list and leaves input untouched', () {
      final result = applyFilters(expenses, const ExpenseFilters());
      expect(identical(result, expenses), isFalse);
      expect(expenses, hasLength(3));
    });

    test('filters by search query across note, category, budget, and amount',
        () {
      final searchable = [
        buildExpense(
          id: 'coffee',
          categoryId: 'cat-food',
          budgetId: 'bud-dining',
          amount: 4.5,
          note: 'Morning Latte',
        ),
        buildExpense(
          id: 'train',
          categoryId: 'cat-transit',
          budgetId: 'bud-commute',
          amount: 25,
          note: null,
        ),
      ];
      const categories = {'cat-food': 'Food & Drink', 'cat-transit': 'Transit'};
      const budgets = {'bud-dining': 'Dining Out', 'bud-commute': 'Commute'};

      expect(
        applyFilters(
          searchable,
          const ExpenseFilters(searchQuery: 'latte'),
          categoryLabels: categories,
          budgetLabels: budgets,
        ).map((e) => e.id),
        ['coffee'],
      );
      expect(
        applyFilters(
          searchable,
          const ExpenseFilters(searchQuery: '  TRANSIT '),
          categoryLabels: categories,
          budgetLabels: budgets,
        ).map((e) => e.id),
        ['train'],
      );
      expect(
        applyFilters(
          searchable,
          const ExpenseFilters(searchQuery: 'dining'),
          categoryLabels: categories,
          budgetLabels: budgets,
        ).map((e) => e.id),
        ['coffee'],
      );
      expect(
        applyFilters(
          searchable,
          const ExpenseFilters(searchQuery: '4.50'),
          categoryLabels: categories,
          budgetLabels: budgets,
        ).map((e) => e.id),
        ['coffee'],
      );
    });
  });

  group('totalSpent', () {
    test('sums amounts', () {
      expect(
        totalSpent([
          buildExpense(amount: 10),
          buildExpense(amount: 2.5),
        ]),
        12.5,
      );
    });

    test('empty list is zero', () {
      expect(totalSpent(const <Expense>[]), 0);
    });
  });

  group('ExpenseFilters', () {
    test('isActive reflects presence of any field', () {
      expect(const ExpenseFilters().isActive, isFalse);
      expect(const ExpenseFilters(categoryId: 'cat-1').isActive, isTrue);
      expect(const ExpenseFilters(budgetId: 'b').isActive, isTrue);
      expect(
        ExpenseFilters(fromDate: DateTime.utc(2026)).isActive,
        isTrue,
      );
      expect(const ExpenseFilters(searchQuery: '   ').isActive, isFalse);
      expect(const ExpenseFilters(searchQuery: 'coffee').isActive, isTrue);
    });

    test('value equality', () {
      expect(
        const ExpenseFilters(categoryId: 'cat-1'),
        const ExpenseFilters(categoryId: 'cat-1'),
      );
    });

    test('with methods replace a single field', () {
      final base = ExpenseFilters(
        categoryId: 'cat-1',
        budgetId: 'budget-1',
        fromDate: DateTime.utc(2026, 3, 1),
        toDate: DateTime.utc(2026, 3, 31),
        searchQuery: 'coffee',
      );

      final recategorised = base.withCategory('cat-2');
      expect(recategorised.categoryId, 'cat-2');
      expect(recategorised.budgetId, 'budget-1');
      expect(recategorised.searchQuery, 'coffee');

      expect(base.withBudget('budget-2').budgetId, 'budget-2');
      expect(
        base.withDateRange(fromDate: DateTime.utc(2026, 2, 1)).toDate,
        DateTime.utc(2026, 3, 31),
      );
      expect(base.withSearchQuery('latte').searchQuery, 'latte');
    });

    test('clear methods drop a single field', () {
      final base = ExpenseFilters(
        categoryId: 'cat-1',
        budgetId: 'budget-1',
        fromDate: DateTime.utc(2026, 3, 1),
        toDate: DateTime.utc(2026, 3, 31),
        searchQuery: 'coffee',
      );

      final cleared = base
          .clearCategory()
          .clearBudget()
          .clearDateRange()
          .clearSearchQuery();

      expect(cleared, const ExpenseFilters());
      expect(base.clearFromDate().toDate, DateTime.utc(2026, 3, 31));
      expect(base.clearToDate().fromDate, DateTime.utc(2026, 3, 1));
    });

    test('activeCountComparedTo counts non-search fields', () {
      final defaults = ExpenseFilters(
        fromDate: DateTime.utc(2026, 3, 1),
        searchQuery: 'coffee',
      );

      expect(defaults.activeCountComparedTo(defaults), 0);
      expect(
        defaults.withCategory('cat-1').activeCountComparedTo(defaults),
        1,
      );
      expect(
        defaults
            .withCategory('cat-1')
            .withBudget('budget-1')
            .withDateRange(toDate: DateTime.utc(2026, 3, 31))
            .activeCountComparedTo(defaults),
        3,
      );
      expect(
        defaults
            .withDateRange(fromDate: DateTime.utc(2026, 2, 1))
            .activeCountComparedTo(defaults),
        1,
      );
    });
  });
}
