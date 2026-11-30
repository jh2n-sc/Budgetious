import 'package:budgetious/core/domain/category.dart';
import 'package:budgetious/core/widgets/app_button.dart';
import 'package:budgetious/core/widgets/app_card.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../domain/expense_filters.dart';

class ExpenseFiltersBar extends StatelessWidget {
  const ExpenseFiltersBar({
    super.key,
    required this.filters,
    required this.categories,
    this.budgets = const {},
    required this.onChanged,
    this.onReset,
  });

  final ExpenseFilters filters;
  final List<Category> categories;
  final Map<String, String> budgets;
  final ValueChanged<ExpenseFilters> onChanged;
  final VoidCallback? onReset;

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat.yMMMd();

    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Wrap(
        spacing: 12,
        runSpacing: 12,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          DropdownButton<String?>(
            value: filters.categoryId,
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
            onChanged: (value) => onChanged(
              ExpenseFilters(
                categoryId: value,
                budgetId: filters.budgetId,
                fromDate: filters.fromDate,
                toDate: filters.toDate,
              ),
            ),
          ),
          if (budgets.isNotEmpty)
            DropdownButton<String?>(
              value: filters.budgetId,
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
              onChanged: (value) => onChanged(
                ExpenseFilters(
                  categoryId: filters.categoryId,
                  budgetId: value,
                  fromDate: filters.fromDate,
                  toDate: filters.toDate,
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
                : () => onChanged(
                      ExpenseFilters(
                        categoryId: filters.categoryId,
                        budgetId: filters.budgetId,
                        toDate: filters.toDate,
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
                : () => onChanged(
                      ExpenseFilters(
                        categoryId: filters.categoryId,
                        budgetId: filters.budgetId,
                        fromDate: filters.fromDate,
                      ),
                    ),
            deleteIcon: filters.toDate == null
                ? null
                : const Icon(Icons.close, size: 18),
          ),
          if (onReset != null)
            AppButton(
              label: 'Clear',
              icon: Icons.filter_alt_off_outlined,
              variant: AppButtonVariant.tertiary,
              onPressed: onReset,
            ),
        ],
      ),
    );
  }

  Future<void> _pickDate(
    BuildContext context, {
    required bool isFrom,
  }) async {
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
      onChanged(
        isFrom
            ? ExpenseFilters(
                categoryId: filters.categoryId,
                budgetId: filters.budgetId,
                fromDate: picked,
                toDate: filters.toDate,
              )
            : ExpenseFilters(
                categoryId: filters.categoryId,
                budgetId: filters.budgetId,
                fromDate: filters.fromDate,
                toDate: picked,
              ),
      );
    }
  }
}
