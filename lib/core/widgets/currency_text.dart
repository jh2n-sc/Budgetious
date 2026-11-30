import 'package:budgetious/features/settings/presentation/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

/// Display symbol for a supported currency code. Unknown codes are shown
/// verbatim so the app never silently substitutes the wrong currency.
String currencySymbol(String code) {
  switch (code) {
    case 'USD':
      return r'$';
    case 'EUR':
      return '€';
    case 'GBP':
      return '£';
    case 'PHP':
      return '₱';
    case 'JPY':
      return '¥';
    default:
      return code;
  }
}

class CurrencyText extends ConsumerWidget {
  const CurrencyText({
    super.key,
    required this.amount,
    this.currencyCode,
    this.style,
    this.compact = false,
  });

  final double amount;

  /// Overrides the currency selected in settings when provided.
  final String? currencyCode;
  final TextStyle? style;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final String selectedCode = ref.watch(
      settingsControllerProvider.select((settings) => settings.currencyCode),
    );
    final String code = currencyCode ?? selectedCode;
    final symbol = currencySymbol(code);

    final text = compact
        ? NumberFormat.compactCurrency(
            locale: 'en_US',
            symbol: symbol,
          ).format(amount)
        : NumberFormat.currency(
            locale: 'en_US',
            symbol: symbol,
            decimalDigits: 2,
          ).format(amount);

    return Text(text, style: style ?? Theme.of(context).textTheme.titleMedium);
  }
}
