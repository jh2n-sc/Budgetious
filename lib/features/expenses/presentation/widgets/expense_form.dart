import 'package:budgetious/core/domain/category.dart';
import 'package:budgetious/core/widgets/app_button.dart';
import 'package:budgetious/core/widgets/app_text_field.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../domain/expense.dart';

class ExpenseForm extends StatefulWidget {
  const ExpenseForm({
    super.key,
    this.initial,
    required this.categories,
    this.budgets = const {},
    required this.onSubmit,
    this.onCancel,
  });

  final Expense? initial;
  final List<Category> categories;
  final Map<String, String> budgets;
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

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    _amountController = TextEditingController(
      text: initial == null ? '' : initial.amount.toStringAsFixed(2),
    );
    _noteController = TextEditingController(text: initial?.note ?? '');
    _categoryId = initial?.categoryId;
    _budgetId = initial?.budgetId;
    _spentAt = initial?.spentAt ?? DateTime.now();
    if (_categoryId == null && widget.categories.isNotEmpty) {
      _categoryId = widget.categories.first.id;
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
        DropdownButtonFormField<String>(
          value: _categoryId,
          decoration: const InputDecoration(
            labelText: 'Category',
            border: _roundedBorder,
          ),
          isExpanded: true,
          items: [
            for (final category in widget.categories)
              DropdownMenuItem(value: category.id, child: Text(category.name)),
          ],
          onChanged: (value) => setState(() => _categoryId = value),
        ),
        if (widget.budgets.isNotEmpty) ...[
          const SizedBox(height: 16),
          DropdownButtonFormField<String?>(
            value: _budgetId,
            decoration: const InputDecoration(
              labelText: 'Budget (optional)',
              border: _roundedBorder,
            ),
            isExpanded: true,
            items: [
              const DropdownMenuItem<String?>(
                value: null,
                child: Text('No budget'),
              ),
              for (final entry in widget.budgets.entries)
                DropdownMenuItem<String?>(
                  value: entry.key,
                  child: Text(entry.value),
                ),
            ],
            onChanged: (value) => setState(() => _budgetId = value),
          ),
        ],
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

    final categoryId = _categoryId;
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
