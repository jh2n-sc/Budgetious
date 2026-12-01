import 'package:budgetious/core/domain/category.dart';
import 'package:budgetious/core/domain/month_bounds.dart';
import 'package:budgetious/core/widgets/app_button.dart';
import 'package:budgetious/core/widgets/app_card.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../domain/expense_filters.dart';

class ExpenseFiltersBar extends StatefulWidget {
  const ExpenseFiltersBar({
    super.key,
    required this.filters,
    required this.categories,
    required this.monthStartDay,
    this.budgets = const {},
    required this.onChanged,
    this.onReset,
  });

  final ExpenseFilters filters;
  final List<Category> categories;
  final Map<String, String> budgets;
  final int monthStartDay;
  final ValueChanged<ExpenseFilters> onChanged;
  final VoidCallback? onReset;

  @override
  State<ExpenseFiltersBar> createState() => _ExpenseFiltersBarState();
}

class _ExpenseFiltersBarState extends State<ExpenseFiltersBar> {
  late final TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(text: widget.filters.searchQuery);
  }

  @override
  void didUpdateWidget(covariant ExpenseFiltersBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.filters.searchQuery != _searchController.text) {
      _searchController.value = TextEditingValue(
        text: widget.filters.searchQuery,
        selection: TextSelection.collapsed(
          offset: widget.filters.searchQuery.length,
        ),
      );
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  /// The default start of the date range: the current budget month.
  DateTime get _defaultFromDate =>
      MonthBounds.monthStart(DateTime.now(), widget.monthStartDay);

  @override
  Widget build(BuildContext context) {
    final filters = widget.filters;
    final categories = widget.categories;
    final budgets = widget.budgets;
    final dateFormat = DateFormat.yMMMd();
    final categoryIds = {for (final category in categories) category.id};
    // Guard against stale ids (a deleted category/budget) that would crash
    // DropdownButton's value assertion.
    final effectiveCategoryId =
        categoryIds.contains(filters.categoryId) ? filters.categoryId : null;
    final effectiveBudgetId =
        budgets.containsKey(filters.budgetId) ? filters.budgetId : null;

    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _searchController,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'Search expenses…',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: filters.searchQuery.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear search',
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        _searchController.clear();
                        widget.onChanged(
                          ExpenseFilters(
                            categoryId: filters.categoryId,
                            budgetId: filters.budgetId,
                            fromDate: filters.fromDate,
                            toDate: filters.toDate,
                          ),
                        );
                      },
                    ),
              isDense: true,
              border: const OutlineInputBorder(),
            ),
            onChanged: (value) => widget.onChanged(
              ExpenseFilters(
                categoryId: filters.categoryId,
                budgetId: filters.budgetId,
                fromDate: filters.fromDate,
                toDate: filters.toDate,
                searchQuery: value,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              DropdownButton<String?>(
                value: effectiveCategoryId,
                hint: const Text('All categories'),
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('All categories'),
                  ),
                  for (final category in categories)
                    DropdownMenuItem<String?>(
                      value: category.id,
                      child: Text(category.name),
                    ),
                ],
                onChanged: (value) => widget.onChanged(
                  ExpenseFilters(
                    categoryId: value,
                    budgetId: filters.budgetId,
                    fromDate: filters.fromDate,
                    toDate: filters.toDate,
                    searchQuery: filters.searchQuery,
                  ),
                ),
              ),
              if (budgets.isNotEmpty)
                DropdownButton<String?>(
                  value: effectiveBudgetId,
                  hint: const Text('All budgets'),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('All budgets'),
                    ),
                    for (final entry in budgets.entries)
                      DropdownMenuItem<String?>(
                        value: entry.key,
                        child: Text(entry.value),
                      ),
                  ],
                  onChanged: (value) => widget.onChanged(
                    ExpenseFilters(
                      categoryId: filters.categoryId,
                      budgetId: value,
                      fromDate: filters.fromDate,
                      toDate: filters.toDate,
                      searchQuery: filters.searchQuery,
                    ),
                  ),
                ),
              InputChip(
                label: Text(
                  filters.fromDate == null
                      ? 'From date'
                      : 'From ${dateFormat.format(filters.fromDate!)}',
                ),
                onPressed: () => _pickDate(context, isFrom: true),
                onDeleted: filters.fromDate == null
                    ? null
                    : () => widget.onChanged(
                          ExpenseFilters(
                            categoryId: filters.categoryId,
                            budgetId: filters.budgetId,
                            fromDate: _defaultFromDate,
                            toDate: filters.toDate,
                            searchQuery: filters.searchQuery,
                          ),
                        ),
                deleteIcon: filters.fromDate == null
                    ? null
                    : const Icon(Icons.close, size: 18),
              ),
              InputChip(
                label: Text(
                  filters.toDate == null
                      ? 'To date'
                      : 'To ${dateFormat.format(filters.toDate!)}',
                ),
                onPressed: () => _pickDate(context, isFrom: false),
                onDeleted: filters.toDate == null
                    ? null
                    : () => widget.onChanged(
                          ExpenseFilters(
                            categoryId: filters.categoryId,
                            budgetId: filters.budgetId,
                            fromDate: filters.fromDate ?? _defaultFromDate,
                            searchQuery: filters.searchQuery,
                          ),
                        ),
                deleteIcon: filters.toDate == null
                    ? null
                    : const Icon(Icons.close, size: 18),
              ),
              if (widget.onReset != null)
                AppButton(
                  label: 'Clear',
                  icon: Icons.filter_alt_off_outlined,
                  variant: AppButtonVariant.tertiary,
                  onPressed: widget.onReset,
                ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _pickDate(
    BuildContext context, {
    required bool isFrom,
  }) async {
    final filters = widget.filters;
    final initial = isFrom
        ? filters.fromDate ?? DateTime.now()
        : filters.toDate ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null && context.mounted) {
      widget.onChanged(
        isFrom
            ? ExpenseFilters(
                categoryId: filters.categoryId,
                budgetId: filters.budgetId,
                fromDate: picked,
                toDate: filters.toDate,
                searchQuery: filters.searchQuery,
              )
            : ExpenseFilters(
                categoryId: filters.categoryId,
                budgetId: filters.budgetId,
                fromDate: filters.fromDate,
                toDate: picked,
                searchQuery: filters.searchQuery,
              ),
      );
    }
  }
}
