import 'package:budgetious/core/domain/category.dart';
import 'package:budgetious/core/domain/category_icons.dart';
import 'package:budgetious/core/widgets/app_button.dart';
import 'package:budgetious/core/widgets/app_text_field.dart';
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

/// Colors offered by the category color picker, drawn from the palette in
/// COLORS.md so custom categories stay on-brand.
const List<int> categoryColorValues = [
  0xFF2A6E47,
  0xFF3B6FA8,
  0xFFC4483A,
  0xFFE0A400,
  0xFF6B5B95,
  0xFF2F8F8F,
  0xFF8A5A44,
  0xFF5F6E62,
];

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
    _colorValue = initial?.colorValue ?? categoryColorValues.first;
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

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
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
          Text('Icon', style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final key in CategoryIcons.keys)
                _IconOption(
                  iconKey: key,
                  selected: key == _icon,
                  onTap: () => setState(() => _icon = key),
                ),
            ],
          ),
          const SizedBox(height: 20),
          Text('Color', style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final value in categoryColorValues)
                _ColorOption(
                  value: value,
                  selected: value == _colorValue,
                  onTap: () => setState(() => _colorValue = value),
                ),
            ],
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
    );
  }
}

class _IconOption extends StatelessWidget {
  const _IconOption({
    required this.iconKey,
    required this.selected,
    required this.onTap,
  });

  final String iconKey;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Semantics(
      selected: selected,
      label: 'Icon $iconKey',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: selected
                ? scheme.primaryContainer
                : scheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? scheme.primary : scheme.outlineVariant,
              width: selected ? 2 : 1,
            ),
          ),
          child: Icon(
            CategoryIcons.iconFor(iconKey),
            color:
                selected ? scheme.onPrimaryContainer : scheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

class _ColorOption extends StatelessWidget {
  const _ColorOption({
    required this.value,
    required this.selected,
    required this.onTap,
  });

  final int value;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = CategoryIcons.colorFor(value);
    final scheme = Theme.of(context).colorScheme;

    return Semantics(
      selected: selected,
      label: 'Color $value',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: Border.all(
              color: selected ? scheme.onSurface : Colors.transparent,
              width: 2,
            ),
          ),
          child: selected
              ? Icon(Icons.check, size: 18, color: CategoryIcons.onColor(color))
              : null,
        ),
      ),
    );
  }
}
