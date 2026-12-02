import 'package:budgetious/core/domain/category.dart';
import 'package:budgetious/core/domain/category_icons.dart';
import 'package:budgetious/core/widgets/app_button.dart';
import 'package:budgetious/core/widgets/app_text_field.dart';
import 'package:budgetious/core/widgets/icon_color_picker.dart';
import 'package:flutter/material.dart';

class CategoryEditorResult {
  const CategoryEditorResult({
    required this.name,
    required this.icon,
    required this.colorValue,
  });

  final String name;
  final String icon;
  final int colorValue;
}

class CategoryEditorForm extends StatefulWidget {
  const CategoryEditorForm({
    super.key,
    required this.onSubmit,
    this.initial,
    this.onCancel,
  });

  final Category? initial;
  final ValueChanged<CategoryEditorResult> onSubmit;
  final VoidCallback? onCancel;

  @override
  State<CategoryEditorForm> createState() => _CategoryEditorFormState();
}

class _CategoryEditorFormState extends State<CategoryEditorForm> {
  final _nameController = TextEditingController();

  late String _icon;
  late int _colorValue;
  String? _nameError;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    _nameController.text = initial?.name ?? '';
    _icon = initial?.icon ?? CategoryIcons.defaultKey;
    _colorValue = initial?.colorValue ?? CategoryIcons.colorValues.first;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _nameController.text.trim();
    setState(() {
      _nameError = name.isEmpty ? 'Enter a name.' : null;
    });
    if (_nameError != null) {
      return;
    }

    widget.onSubmit(
      CategoryEditorResult(
        name: name,
        icon: _icon,
        colorValue: _colorValue,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.initial == null ? 'New category' : 'Edit category',
                style: theme.textTheme.titleLarge,
              ),
              const SizedBox(height: 16),
              AppTextField(
                label: 'Name',
                controller: _nameController,
                errorText: _nameError,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _submit(),
              ),
              const SizedBox(height: 20),
              IconColorPicker(
                selectedIcon: _icon,
                selectedColorValue: _colorValue,
                onIconChanged: (icon) => setState(() => _icon = icon),
                onColorChanged: (color) => setState(() => _colorValue = color),
              ),
              const SizedBox(height: 24),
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
      ),
    );
  }
}
