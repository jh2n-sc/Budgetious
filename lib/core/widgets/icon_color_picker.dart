import 'package:flutter/material.dart';

import '../domain/category_icons.dart';

/// A shared icon + color picker used by category and savings-pot editors.
class IconColorPicker extends StatelessWidget {
  const IconColorPicker({
    super.key,
    required this.selectedIcon,
    required this.selectedColorValue,
    required this.onIconChanged,
    required this.onColorChanged,
    this.icons = CategoryIcons.keys,
    this.colors = CategoryIcons.colorValues,
  });

  final String selectedIcon;
  final int selectedColorValue;
  final ValueChanged<String> onIconChanged;
  final ValueChanged<int> onColorChanged;
  final List<String> icons;
  final List<int> colors;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Icon', style: theme.textTheme.titleSmall),
        const SizedBox(height: 8),
        _ScrollableIconGrid(
          icons: icons,
          selectedIcon: selectedIcon,
          onIconChanged: onIconChanged,
        ),
        const SizedBox(height: 20),
        Text('Color', style: theme.textTheme.titleSmall),
        const SizedBox(height: 8),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final value in colors)
              _ColorOption(
                value: value,
                selected: value == selectedColorValue,
                onTap: () => onColorChanged(value),
              ),
          ],
        ),
      ],
    );
  }
}

/// The browsable icon grid. It owns its [ScrollController] so the picker never
/// competes with a surrounding [SingleChildScrollView] for the primary
/// controller, and so [Scrollbar] has something to listen to.
class _ScrollableIconGrid extends StatefulWidget {
  const _ScrollableIconGrid({
    required this.icons,
    required this.selectedIcon,
    required this.onIconChanged,
  });

  final List<String> icons;
  final String selectedIcon;
  final ValueChanged<String> onIconChanged;

  @override
  State<_ScrollableIconGrid> createState() => _ScrollableIconGridState();
}

class _ScrollableIconGridState extends State<_ScrollableIconGrid> {
  final ScrollController _controller = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 196),
      child: Scrollbar(
        controller: _controller,
        child: SingleChildScrollView(
          controller: _controller,
          primary: false,
          child: Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (final iconKey in widget.icons)
                _IconOption(
                  iconKey: iconKey,
                  selected: iconKey == widget.selectedIcon,
                  onTap: () => widget.onIconChanged(iconKey),
                ),
            ],
          ),
        ),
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

    return Tooltip(
      message: CategoryIcons.labelFor(iconKey),
      child: Semantics(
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
              color: selected
                  ? scheme.onPrimaryContainer
                  : scheme.onSurfaceVariant,
            ),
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
