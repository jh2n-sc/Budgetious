import 'package:flutter/material.dart';

import '../platform/app_layout_mode.dart';
import 'app_button.dart';
import 'app_text_field.dart';
import 'desktop/adaptive_modal.dart';

/// Borderless single-amount form shared by every "add money", "goal amount" and
/// "amount to add" prompt in the app.
///
/// The mobile shells render it in a bottom sheet and the desktop shells render
/// the exact same widget in a centered dialog through [showAdaptiveFormModal],
/// so validation, labels and button layout cannot drift between the two.
class AmountPromptForm extends StatefulWidget {
  const AmountPromptForm({
    super.key,
    required this.title,
    required this.label,
    required this.submitLabel,
    required this.onSubmit,
    this.onCancel,
    this.onClear,
    this.subtitle,
    this.hintText = '0.00',
    this.initialAmount,
    this.maxAmount,
    this.maxAmountMessage = 'Amount is too large.',
    this.validator,
  });

  /// Heading shown above the amount field.
  final String title;

  /// Optional supporting line under [title].
  final String? subtitle;

  /// Label of the amount field.
  final String label;

  /// Placeholder hint for the amount field, e.g. the `0.00` placeholder.
  final String hintText;

  /// Pre-fills the field with the two-decimal form of this value.
  final double? initialAmount;

  /// Label of the confirming button.
  final String submitLabel;

  /// Upper bound the entered amount may not exceed.
  final double? maxAmount;

  /// Error shown when the amount exceeds [maxAmount].
  final String maxAmountMessage;

  /// Extra validation run after the built-in parse/positive checks. Returns the
  /// error to display, or `null` when the amount is acceptable.
  final String? Function(double amount)? validator;

  /// Dismisses the prompt without submitting. Defaults to popping the route.
  final VoidCallback? onCancel;

  /// Shows a leading `Clear` action when provided.
  final VoidCallback? onClear;

  /// Called with the validated amount. Callers usually pop with the value.
  final ValueChanged<double> onSubmit;

  @override
  State<AmountPromptForm> createState() => _AmountPromptFormState();
}

class _AmountPromptFormState extends State<AmountPromptForm> {
  late final TextEditingController _controller;
  String? _error;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialAmount;
    _controller = TextEditingController(
      text: initial == null ? '' : initial.toStringAsFixed(2),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final parsed = double.tryParse(_controller.text.trim());
    if (parsed == null) {
      setState(() => _error = 'Enter a valid amount.');
      return;
    }
    if (parsed <= 0) {
      setState(() => _error = 'Enter an amount greater than zero.');
      return;
    }
    final max = widget.maxAmount;
    if (max != null && parsed > max) {
      setState(() => _error = widget.maxAmountMessage);
      return;
    }
    final invalid = widget.validator?.call(parsed);
    if (invalid != null) {
      setState(() => _error = invalid);
      return;
    }
    widget.onSubmit(parsed);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final subtitle = widget.subtitle;
    final onClear = widget.onClear;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(widget.title, style: theme.textTheme.titleMedium),
        if (subtitle != null) ...[
          const SizedBox(height: 6),
          Text(
            subtitle,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
        const SizedBox(height: 16),
        AppTextField(
          label: widget.label,
          controller: _controller,
          hintText: widget.hintText,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          errorText: _error,
          onChanged: (_) {
            if (_error != null) {
              setState(() => _error = null);
            }
          },
        ),
        const SizedBox(height: 20),
        LayoutBuilder(
          builder: (context, constraints) {
            final submit = AppButton(
              label: widget.submitLabel,
              expanded: true,
              onPressed: _submit,
            );
            final cancel = AppButton(
              label: 'Cancel',
              variant: AppButtonVariant.tertiary,
              expanded: true,
              onPressed: widget.onCancel ?? () => Navigator.of(context).pop(),
            );

            // Three buttons in one row stop fitting narrow sheets once the
            // text scale grows, which used to ellipsize `Cancel` to `Canc…`.
            // Below [_stackedActionsBreakpoint] the primary action takes its
            // own full-width line and the two dismissive actions share the row.
            if (onClear != null &&
                constraints.maxWidth < _stackedActionsBreakpoint) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  submit,
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: AppButton(
                          label: 'Clear',
                          variant: AppButtonVariant.tertiary,
                          expanded: true,
                          onPressed: onClear,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(child: cancel),
                    ],
                  ),
                ],
              );
            }

            return Row(
              children: [
                if (onClear != null) ...[
                  Expanded(
                    child: AppButton(
                      label: 'Clear',
                      variant: AppButtonVariant.tertiary,
                      expanded: true,
                      onPressed: onClear,
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(child: cancel),
                const SizedBox(width: 12),
                Expanded(child: submit),
              ],
            );
          },
        ),
      ],
    );
  }
}

/// Width below which the three action buttons stack instead of sharing a row.
const double _stackedActionsBreakpoint = 340;

/// Opens an [AmountPromptForm] in an adaptive container: a bottom sheet on
/// mobile and a centered dialog on desktop. Resolves to the submitted amount,
/// or `null` when the prompt was dismissed or cleared.
Future<double?> showAmountPromptModal({
  required BuildContext context,
  required String title,
  required String label,
  required String submitLabel,
  String? subtitle,
  String hintText = '0.00',
  double? initialAmount,
  double? maxAmount,
  String maxAmountMessage = 'Amount is too large.',
  String? Function(double amount)? validator,
  VoidCallback? onClear,
  AppLayoutMode? layoutMode,
  double maxWidth = 480,
}) {
  return showAdaptiveFormModal<double>(
    context: context,
    layoutMode: layoutMode,
    maxWidth: maxWidth,
    builder: (modalContext) => AmountPromptForm(
      title: title,
      label: label,
      submitLabel: submitLabel,
      subtitle: subtitle,
      hintText: hintText,
      initialAmount: initialAmount,
      maxAmount: maxAmount,
      maxAmountMessage: maxAmountMessage,
      validator: validator,
      onClear: onClear == null
          ? null
          : () {
              onClear();
              Navigator.of(modalContext).pop();
            },
      onCancel: () => Navigator.of(modalContext).pop(),
      onSubmit: (amount) => Navigator.of(modalContext).pop(amount),
    ),
  );
}
