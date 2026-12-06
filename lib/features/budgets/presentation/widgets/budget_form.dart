import 'package:budgetious/core/domain/category.dart';
import 'package:budgetious/core/widgets/app_button.dart';
import 'package:budgetious/core/widgets/app_text_field.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../domain/budget.dart';

class BudgetFormResult {
  const BudgetFormResult({
    required this.name,
    required this.categoryId,
    required this.amount,
    required this.periodStart,
    required this.periodEnd,
    this.type = BudgetType.monthly,
  });

  final String name;
  final String categoryId;
  final double amount;
  final DateTime periodStart;
  final DateTime periodEnd;
  final BudgetType type;
}

class BudgetForm extends StatefulWidget {
  const BudgetForm({
    super.key,
    required this.categories,
    required this.onSubmit,
    this.initial,
    this.template,
    this.onCancel,
  });

  final List<Category> categories;
  final Budget? initial;

  /// Last used budget; pre-fills a new budget so it can be reused each month.
  final Budget? template;
  final ValueChanged<BudgetFormResult> onSubmit;
  final VoidCallback? onCancel;

  @override
  State<BudgetForm> createState() => _BudgetFormState();
}

class _BudgetFormState extends State<BudgetForm> {
  static const _roundedBorder = OutlineInputBorder(
    borderRadius: BorderRadius.all(Radius.circular(12)),
  );

  final _nameController = TextEditingController();
  final _amountController = TextEditingController();

  String? _categoryId;
  DateTimeRange? _period;
  BudgetType _type = BudgetType.monthly;
  String? _nameError;
  String? _amountError;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    if (initial != null) {
      _nameController.text = initial.name;
      _amountController.text = initial.amount.toString();
      _categoryId = initial.categoryId;
      _type = initial.type;
      _period = DateTimeRange(
        start: initial.periodStart,
        end: initial.periodEnd,
      );
    } else {
      final template = widget.template;
      if (template != null) {
        _nameController.text = template.name;
        _amountController.text = template.amount.toString();
        _categoryId = template.categoryId;
        _type = template.type;
      } else {
        _categoryId =
            widget.categories.isEmpty ? null : widget.categories.first.id;
      }
      final now = DateTime.now();
      _period = DateTimeRange(
        start: DateTime(now.year, now.month),
        end: DateTime(now.year, now.month + 1, 0),
      );
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _pickPeriod() async {
    final now = DateTime.now();
    final current = _period ??
        DateTimeRange(
          start: DateTime(now.year, now.month),
          end: DateTime(now.year, now.month + 1, 0),
        );
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      initialDateRange: current,
    );
    if (picked != null) {
      setState(() => _period = picked);
    }
  }

  void _submit() {
    final name = _nameController.text.trim();
    final amount = double.tryParse(_amountController.text.trim());
    final period = _period;
    final categoryId = _categoryId;

    setState(() {
      _nameError = name.isEmpty ? 'Enter a name.' : null;
      _amountError =
          (amount == null || amount <= 0) ? 'Enter a valid amount.' : null;
    });

    if (_nameError != null ||
        _amountError != null ||
        period == null ||
        categoryId == null) {
      return;
    }

    widget.onSubmit(
      BudgetFormResult(
        name: name,
        categoryId: categoryId,
        amount: amount!,
        periodStart: period.start,
        periodEnd: period.end,
        type: _type,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat.yMMMd();
    final period = _period;
    final periodLabel = period == null
        ? 'Select period'
        : '${dateFormat.format(period.start)} – ${dateFormat.format(period.end)}';

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.initial == null ? 'New budget' : 'Edit budget',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 16),
            AppTextField(
              label: 'Name',
              controller: _nameController,
              errorText: _nameError,
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 12),
            AppTextField(
              label: 'Amount',
              controller: _amountController,
              errorText: _amountError,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              prefixIcon: Icons.payments_outlined,
            ),
            const SizedBox(height: 12),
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
                    value: category.id,
                    child: Text(category.name),
                  ),
              ],
              onChanged: (value) => setState(() => _categoryId = value),
            ),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, constraints) {
                // Segment icons push the pair past a 320px phone at 200% text
                // scale, so drop them before they can clip.
                final showIcons = constraints.maxWidth >= 340;
                return Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: SegmentedButton<BudgetType>(
                    segments: [
                      ButtonSegment<BudgetType>(
                        value: BudgetType.monthly,
                        icon: showIcons
                            ? const Icon(
                                Icons.account_balance_wallet_outlined,
                                size: 18,
                              )
                            : null,
                        label: const Text('Monthly'),
                      ),
                      ButtonSegment<BudgetType>(
                        value: BudgetType.offBudget,
                        icon: showIcons
                            ? const Icon(Icons.savings_outlined, size: 18)
                            : null,
                        label: const Text('Off-budget'),
                      ),
                    ],
                    selected: {_type},
                    showSelectedIcon: constraints.maxWidth >= 300,
                    onSelectionChanged: (selection) =>
                        setState(() => _type = selection.first),
                  ),
                );
              },
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _pickPeriod,
              icon: const Icon(Icons.calendar_today_outlined, size: 18),
              label: Text(periodLabel),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                if (widget.onCancel != null) ...[
                  Expanded(
                    child: AppButton(
                      label: 'Cancel',
                      variant: AppButtonVariant.tertiary,
                      onPressed: widget.onCancel,
                      expanded: true,
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: AppButton(
                    label: widget.initial == null ? 'Create' : 'Save',
                    onPressed: _submit,
                    expanded: true,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
