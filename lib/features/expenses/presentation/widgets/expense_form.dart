import 'package:budgetious/core/domain/category.dart';
import 'package:budgetious/core/widgets/app_button.dart';
import 'package:budgetious/core/widgets/app_text_field.dart';
import 'package:budgetious/features/budgets/domain/budget.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../domain/expense.dart';

class ExpenseForm extends StatefulWidget {
  const ExpenseForm({
    super.key,
    this.initial,
    required this.categories,
    this.budgets = const {},
    this.budgetItems = const [],
    required this.onSubmit,
    this.onCancel,
  });

  final Expense? initial;
  final List<Category> categories;
  final Map<String, String> budgets;
  final List<Budget> budgetItems;
  final ValueChanged<Expense> onSubmit;
  final VoidCallback? onCancel;

  @override
  State<ExpenseForm> createState() => _ExpenseFormState();
}

class _ExpenseFormState extends State<ExpenseForm> {
  static const _roundedBorder = OutlineInputBorder(
    borderRadius: BorderRadius.all(Radius.circular(12)),
  );

  late final TextEditingController _amountController;
  late final TextEditingController _noteController;
  String? _categoryId;
  String? _budgetId;
  late DateTime _spentAt;
  String? _amountError;

  Map<String, String> get _budgetOptions {
    if (widget.budgetItems.isNotEmpty) {
      return {
        for (final budget in widget.budgetItems) budget.id: budget.name,
      };
    }
    return widget.budgets;
  }

  String? _categoryForBudget(String? budgetId) {
    if (budgetId == null) {
      return null;
    }
    for (final budget in widget.budgetItems) {
      if (budget.id == budgetId) {
        return budget.categoryId;
      }
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    _amountController = TextEditingController(
      text: initial == null ? '' : initial.amount.toStringAsFixed(2),
    );
    _noteController = TextEditingController(text: initial?.note ?? '');
    _spentAt = initial?.spentAt ?? DateTime.now();

    final budgetOptions = _budgetOptions;
    if (budgetOptions.isNotEmpty) {
      final initialBudgetId = initial?.budgetId;
      _budgetId = (initialBudgetId != null &&
              budgetOptions.containsKey(initialBudgetId))
          ? initialBudgetId
          : budgetOptions.keys.first;
      _categoryId = _categoryForBudget(_budgetId) ??
          initial?.categoryId ??
          (widget.categories.isNotEmpty ? widget.categories.first.id : null);
    } else {
      _budgetId = null;
      _categoryId = initial?.categoryId ??
          (widget.categories.isNotEmpty ? widget.categories.first.id : null);
    }
  }

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final budgetOptions = _budgetOptions;
    final useBudgets = budgetOptions.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          widget.initial == null ? 'New expense' : 'Edit expense',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 16),
        AppTextField(
          label: 'Amount',
          controller: _amountController,
          hintText: '0.00',
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          errorText: _amountError,
          onChanged: (_) {
            if (_amountError != null) {
              setState(() => _amountError = null);
            }
          },
        ),
        const SizedBox(height: 16),
        if (useBudgets)
          DropdownButtonFormField<String>(
            value: _budgetId,
            decoration: const InputDecoration(
              labelText: 'Budget',
              border: _roundedBorder,
            ),
            isExpanded: true,
            items: [
              for (final entry in budgetOptions.entries)
                DropdownMenuItem<String>(
                  value: entry.key,
                  child: Text(entry.value),
                ),
            ],
            onChanged: (value) => setState(() {
              _budgetId = value;
              _categoryId = _categoryForBudget(value) ?? _categoryId;
            }),
          )
        else
          DropdownButtonFormField<String>(
            value: _categoryId,
            decoration: const InputDecoration(
              labelText: 'Category',
              border: _roundedBorder,
            ),
            isExpanded: true,
            items: [
              for (final category in widget.categories)
                DropdownMenuItem(
                    value: category.id, child: Text(category.name)),
            ],
            onChanged: (value) => setState(() => _categoryId = value),
          ),
        const SizedBox(height: 16),
        InkWell(
          onTap: _pickDate,
          borderRadius: BorderRadius.circular(12),
          child: InputDecorator(
            decoration: const InputDecoration(
              labelText: 'Spent on',
              border: _roundedBorder,
              prefixIcon: Icon(Icons.calendar_today_outlined),
            ),
            child: Text(DateFormat.yMMMd().format(_spentAt)),
          ),
        ),
        const SizedBox(height: 16),
        AppTextField(
          label: 'Note',
          controller: _noteController,
          hintText: 'Optional note',
          textInputAction: TextInputAction.done,
        ),
        const SizedBox(height: 24),
        Row(
          children: [
            if (widget.onCancel != null) ...[
              Expanded(
                child: AppButton(
                  label: 'Cancel',
                  onPressed: widget.onCancel,
                  variant: AppButtonVariant.tertiary,
                  expanded: true,
                ),
              ),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: AppButton(
                label: 'Save',
                onPressed: _submit,
                expanded: true,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _spentAt,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null && mounted) {
      setState(() => _spentAt = picked);
    }
  }

  void _submit() {
    final amount = double.tryParse(_amountController.text.trim());
    if (amount == null || amount <= 0) {
      setState(() => _amountError = 'Enter an amount greater than zero');
      return;
    }

    final categoryId = _categoryForBudget(_budgetId) ?? _categoryId;
    if (categoryId == null) {
      return;
    }

    final now = DateTime.now();
    final note = _noteController.text.trim();
    final initial = widget.initial;

    widget.onSubmit(
      Expense(
        id: initial?.id ?? now.microsecondsSinceEpoch.toString(),
        budgetId: _budgetId,
        categoryId: categoryId,
        amount: amount,
        note: note.isEmpty ? null : note,
        spentAt: _spentAt,
        createdAt: initial?.createdAt ?? now,
        updatedAt: now,
      ),
    );
  }
}
