import 'package:budgetious/core/widgets/app_button.dart';
import 'package:budgetious/core/widgets/app_text_field.dart';
import 'package:budgetious/core/widgets/currency_text.dart';
import 'package:budgetious/features/budgets/domain/budget.dart';
import 'package:flutter/material.dart';

import '../../domain/savings_pot.dart';

/// Deducts money from a savings pot, or transfers it into a monthly budget.
///
/// Shared by the mobile bottom sheet and the desktop centered dialog so both
/// shells keep the same withdraw/transfer modes, validation and submit
/// behavior.
class MoveFromPotForm extends StatefulWidget {
  const MoveFromPotForm({
    super.key,
    required this.pot,
    required this.budgets,
    required this.onCancel,
    required this.onWithdraw,
    required this.onTransfer,
  });

  final SavingsPot pot;

  /// Monthly budgets available as transfer targets.
  final List<Budget> budgets;

  final VoidCallback onCancel;

  final Future<void> Function(double amount, String note) onWithdraw;

  final Future<void> Function(Budget budget, double amount) onTransfer;

  @override
  State<MoveFromPotForm> createState() => _MoveFromPotFormState();
}

class _MoveFromPotFormState extends State<MoveFromPotForm> {
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();
  bool _transferToBudget = false;
  String? _selectedBudgetId;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    if (widget.budgets.isNotEmpty) {
      _selectedBudgetId = widget.budgets.first.id;
    }
  }

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Budget? get _selectedBudget {
    for (final budget in widget.budgets) {
      if (budget.id == _selectedBudgetId) {
        return budget;
      }
    }
    return null;
  }

  Future<void> _submit() async {
    if (_busy) {
      return;
    }
    final amount = double.tryParse(_amountController.text.trim());
    if (amount == null || amount <= 0) {
      setState(() => _error = 'Enter an amount greater than zero.');
      return;
    }
    if (amount > widget.pot.amount) {
      setState(() => _error = 'Amount exceeds pot balance.');
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      if (_transferToBudget) {
        final target = _selectedBudget;
        if (target == null) {
          setState(() => _busy = false);
          return;
        }
        await widget.onTransfer(target, amount);
      } else {
        final note = _noteController.text.trim();
        await widget.onWithdraw(amount, note.isEmpty ? 'Withdrawal' : note);
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = error.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasBudgets = widget.budgets.isNotEmpty;
    final canSubmit = !_busy && (!_transferToBudget || hasBudgets);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Move money from "${widget.pot.name}"',
          style: theme.textTheme.titleMedium,
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 4,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text('Available: ', style: theme.textTheme.bodyMedium),
            CurrencyText(
              amount: widget.pot.amount,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, constraints) {
            // Narrow widths drop the per-segment icons so the labels keep
            // their full width instead of clipping at 320px / 200% text.
            final showIcons = constraints.maxWidth >= 340;
            return SegmentedButton<bool>(
              segments: [
                ButtonSegment<bool>(
                  value: false,
                  icon: showIcons
                      ? const Icon(Icons.remove_circle_outline, size: 18)
                      : null,
                  label: const Text('Deduct'),
                ),
                ButtonSegment<bool>(
                  value: true,
                  icon: showIcons
                      ? const Icon(
                          Icons.account_balance_wallet_outlined,
                          size: 18,
                        )
                      : null,
                  label: const Text('To budget'),
                ),
              ],
              showSelectedIcon: constraints.maxWidth >= 300,
              selected: {_transferToBudget},
              onSelectionChanged: _busy
                  ? null
                  : (selection) => setState(() {
                        _transferToBudget = selection.first;
                        _error = null;
                      }),
            );
          },
        ),
        const SizedBox(height: 16),
        AppTextField(
          label: 'Amount',
          controller: _amountController,
          hintText: '0.00',
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          errorText: _error,
          onChanged: (_) {
            if (_error != null) {
              setState(() => _error = null);
            }
          },
        ),
        const SizedBox(height: 12),
        if (_transferToBudget)
          hasBudgets
              ? DropdownButtonFormField<String>(
                  initialValue: _selectedBudgetId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Target budget',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.all(Radius.circular(12)),
                    ),
                  ),
                  items: [
                    for (final budget in widget.budgets)
                      DropdownMenuItem<String>(
                        value: budget.id,
                        child: Text(budget.name),
                      ),
                  ],
                  onChanged: _busy
                      ? null
                      : (value) => setState(() => _selectedBudgetId = value),
                )
              : Text(
                  'Create a monthly budget first.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                )
        else
          AppTextField(
            label: 'Note (optional)',
            controller: _noteController,
            hintText: 'Withdrawal',
            textInputAction: TextInputAction.done,
          ),
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(
              child: AppButton(
                label: 'Cancel',
                variant: AppButtonVariant.tertiary,
                expanded: true,
                onPressed: _busy ? null : widget.onCancel,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: AppButton(
                label: _busy
                    ? 'Saving…'
                    : _transferToBudget
                        ? 'Transfer'
                        : 'Deduct',
                expanded: true,
                onPressed: canSubmit ? _submit : null,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
