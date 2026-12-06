import 'package:budgetious/core/domain/category.dart';
import 'package:budgetious/core/widgets/app_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../domain/expense_filters.dart';
import '../providers.dart';

/// Compact single-row search + filter control bar.
class ExpenseFiltersBar extends ConsumerStatefulWidget {
  const ExpenseFiltersBar({
    super.key,
    required this.filters,
    required this.categories,
    required this.monthStartDay,
    this.budgets = const {},
    required this.onChanged,
  });

  final ExpenseFilters filters;
  final List<Category> categories;
  final Map<String, String> budgets;
  final int monthStartDay;
  final ValueChanged<ExpenseFilters> onChanged;

  @override
  ConsumerState<ExpenseFiltersBar> createState() => _ExpenseFiltersBarState();
}

class _ExpenseFiltersBarState extends ConsumerState<ExpenseFiltersBar> {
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

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final filters = widget.filters;
    final filterCount = ref.watch(activeExpenseFilterCountProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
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
                            widget.onChanged(filters.clearSearchQuery());
                          },
                        ),
                  isDense: true,
                  filled: true,
                  fillColor: scheme.brightness == Brightness.dark
                      ? scheme.surfaceContainer
                      : scheme.surface,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(
                      color: scheme.outlineVariant.withValues(alpha: 0.45),
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(
                      color: scheme.outlineVariant.withValues(alpha: 0.45),
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: scheme.primary, width: 2),
                  ),
                ),
                onChanged: (value) =>
                    widget.onChanged(filters.withSearchQuery(value)),
              ),
            ),
            const SizedBox(width: 12),
            Badge.count(
              count: filterCount,
              isLabelVisible: filterCount > 0,
              child: IconButton.filledTonal(
                tooltip: 'Filter expenses',
                icon: const Icon(Icons.tune),
                onPressed: () => _openFilters(context),
              ),
            ),
          ],
        ),
        if (filterCount > 0) ...[
          const SizedBox(height: 8),
          _ActiveFilterChips(
            filters: filters,
            categories: widget.categories,
            budgets: widget.budgets,
            onChanged: widget.onChanged,
            onClear: () => widget.onChanged(
              filters.clearCategory().clearBudget().clearDateRange(),
            ),
          ),
        ],
      ],
    );
  }

  Future<void> _openFilters(BuildContext context) async {
    final result = await showModalBottomSheet<ExpenseFilters>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheetContext) => ExpenseFiltersDialog(
        filters: widget.filters,
        categories: widget.categories,
        budgets: widget.budgets,
        monthStartDay: widget.monthStartDay,
      ),
    );
    if (result != null) {
      widget.onChanged(result);
    }
  }
}

/// Slim row of removable chips describing the active (non-search) filters.
class _ActiveFilterChips extends StatelessWidget {
  const _ActiveFilterChips({
    required this.filters,
    required this.categories,
    required this.budgets,
    required this.onChanged,
    required this.onClear,
  });

  final ExpenseFilters filters;
  final List<Category> categories;
  final Map<String, String> budgets;
  final ValueChanged<ExpenseFilters> onChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat.yMMMd();
    final categoryNames = {
      for (final category in categories) category.id: category.name,
    };
    final categoryName = categoryNames[filters.categoryId];
    final budgetName = budgets[filters.budgetId];

    final chips = <Widget>[
      if (filters.categoryId != null)
        InputChip(
          label: Text(categoryName ?? 'Category'),
          onDeleted: () => onChanged(filters.clearCategory()),
          deleteIcon: const Icon(Icons.close, size: 18),
        ),
      if (filters.budgetId != null)
        InputChip(
          label: Text(budgetName ?? 'Budget'),
          onDeleted: () => onChanged(filters.clearBudget()),
          deleteIcon: const Icon(Icons.close, size: 18),
        ),
      if (filters.fromDate != null)
        InputChip(
          label: Text('From ${dateFormat.format(filters.fromDate!)}'),
          onDeleted: () => onChanged(filters.clearFromDate()),
          deleteIcon: const Icon(Icons.close, size: 18),
        ),
      if (filters.toDate != null)
        InputChip(
          label: Text('To ${dateFormat.format(filters.toDate!)}'),
          onDeleted: () => onChanged(filters.clearToDate()),
          deleteIcon: const Icon(Icons.close, size: 18),
        ),
    ];

    return Wrap(
      spacing: 8,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        ...chips,
        AppButton(
          label: 'Clear',
          icon: Icons.filter_alt_off_outlined,
          variant: AppButtonVariant.tertiary,
          onPressed: onClear,
        ),
      ],
    );
  }
}

/// Modal editor for [ExpenseFilters]. Pops the chosen filters, preserving the
/// active [ExpenseFilters.searchQuery].
class ExpenseFiltersDialog extends StatefulWidget {
  const ExpenseFiltersDialog({
    super.key,
    required this.filters,
    required this.categories,
    this.budgets = const {},
    required this.monthStartDay,
  });

  final ExpenseFilters filters;
  final List<Category> categories;
  final Map<String, String> budgets;
  final int monthStartDay;

  @override
  State<ExpenseFiltersDialog> createState() => _ExpenseFiltersDialogState();
}

class _ExpenseFiltersDialogState extends State<ExpenseFiltersDialog> {
  late ExpenseFilters _draft = widget.filters;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dateFormat = DateFormat.yMMMd();
    final categoryIds = {for (final category in widget.categories) category.id};
    // Guard against stale ids that would trip DropdownButton's value assert.
    final effectiveCategoryId =
        categoryIds.contains(_draft.categoryId) ? _draft.categoryId : null;
    final effectiveBudgetId =
        widget.budgets.containsKey(_draft.budgetId) ? _draft.budgetId : null;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          0,
          16,
          MediaQuery.viewInsetsOf(context).bottom + 16,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Filter expenses', style: theme.textTheme.titleMedium),
              const SizedBox(height: 16),
              DropdownButtonFormField<String?>(
                value: effectiveCategoryId,
                decoration: InputDecoration(
                  labelText: 'Category',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('All categories'),
                  ),
                  for (final category in widget.categories)
                    DropdownMenuItem<String?>(
                      value: category.id,
                      child: Text(category.name),
                    ),
                ],
                onChanged: (value) =>
                    setState(() => _draft = _draft.withCategory(value)),
              ),
              if (widget.budgets.isNotEmpty) ...[
                const SizedBox(height: 12),
                DropdownButtonFormField<String?>(
                  value: effectiveBudgetId,
                  decoration: InputDecoration(
                    labelText: 'Budget',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('All budgets'),
                    ),
                    for (final entry in widget.budgets.entries)
                      DropdownMenuItem<String?>(
                        value: entry.key,
                        child: Text(entry.value),
                      ),
                  ],
                  onChanged: (value) =>
                      setState(() => _draft = _draft.withBudget(value)),
                ),
              ],
              const SizedBox(height: 12),
              _DateField(
                label: 'From',
                value: _draft.fromDate == null
                    ? null
                    : dateFormat.format(_draft.fromDate!),
                onTap: () => _pickDate(isFrom: true),
                onClear: _draft.fromDate == null
                    ? null
                    : () => setState(() => _draft = _draft.clearFromDate()),
              ),
              const SizedBox(height: 12),
              _DateField(
                label: 'To',
                value: _draft.toDate == null
                    ? null
                    : dateFormat.format(_draft.toDate!),
                onTap: () => _pickDate(isFrom: false),
                onClear: _draft.toDate == null
                    ? null
                    : () => setState(() => _draft = _draft.clearToDate()),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: AppButton(
                      label: 'Reset',
                      variant: AppButtonVariant.tertiary,
                      expanded: true,
                      onPressed: _reset,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: AppButton(
                      label: 'Apply',
                      expanded: true,
                      onPressed: _apply,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickDate({required bool isFrom}) async {
    final initial =
        (isFrom ? _draft.fromDate : _draft.toDate) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null && mounted) {
      setState(() {
        _draft = isFrom
            ? _draft.withDateRange(fromDate: picked)
            : _draft.withDateRange(toDate: picked);
      });
    }
  }

  void _reset() {
    Navigator.of(context).pop(
      defaultExpenseFilters(widget.monthStartDay)
          .withSearchQuery(widget.filters.searchQuery),
    );
  }

  void _apply() {
    Navigator.of(context).pop(_draft);
  }
}

class _DateField extends StatelessWidget {
  const _DateField({
    required this.label,
    required this.value,
    required this.onTap,
    this.onClear,
  });

  final String label;
  final String? value;
  final VoidCallback onTap;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          suffixIcon: onClear == null
              ? const Icon(Icons.calendar_today_outlined)
              : IconButton(
                  tooltip: 'Clear $label date',
                  icon: const Icon(Icons.clear),
                  onPressed: onClear,
                ),
        ),
        child: Text(value ?? 'Any date'),
      ),
    );
  }
}
