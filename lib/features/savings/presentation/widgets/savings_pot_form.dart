import 'package:budgetious/core/widgets/app_button.dart';
import 'package:budgetious/core/widgets/app_card.dart';
import 'package:budgetious/core/widgets/app_text_field.dart';
import 'package:budgetious/core/widgets/icon_color_picker.dart';
import 'package:flutter/material.dart';

import '../../domain/savings_pot.dart';

/// Collects a savings pot name, starting amount, icon, and color.
class SavingsPotForm extends StatefulWidget {
  const SavingsPotForm({
    super.key,
    this.initialName = '',
    required this.onSubmit,
    this.onCancel,
  });

  final String initialName;
  final void Function(String name, double amount, String icon, int colorValue)
      onSubmit;
  final VoidCallback? onCancel;

  @override
  State<SavingsPotForm> createState() => _SavingsPotFormState();
}

class _SavingsPotFormState extends State<SavingsPotForm> {
  late final TextEditingController _nameController;
  final _amountController = TextEditingController();
  String? _nameError;
  String _icon = SavingsPot.defaultIcon;
  int _colorValue = SavingsPot.defaultColorValue;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialName);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _nameError = 'Enter a name.');
      return;
    }
    final amount = double.tryParse(_amountController.text.trim()) ?? 0;
    widget.onSubmit(name, amount < 0 ? 0 : amount, _icon, _colorValue);
  }

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.initialName.isEmpty ? 'New savings pot' : 'Edit pot',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 16),
          AppTextField(
            label: 'Name',
            controller: _nameController,
            errorText: _nameError,
            onChanged: (_) {
              if (_nameError != null) {
                setState(() => _nameError = null);
              }
            },
          ),
          const SizedBox(height: 12),
          AppTextField(
            label: 'Starting amount (optional)',
            controller: _amountController,
            hintText: '0.00',
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
          ),
          const SizedBox(height: 20),
          IconColorPicker(
            selectedIcon: _icon,
            selectedColorValue: _colorValue,
            onIconChanged: (icon) => setState(() => _icon = icon),
            onColorChanged: (color) => setState(() => _colorValue = color),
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
                  label: widget.initialName.isEmpty ? 'Create' : 'Save',
                  onPressed: _submit,
                  expanded: true,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
