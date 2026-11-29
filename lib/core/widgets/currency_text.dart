import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class CurrencyText extends StatelessWidget {
  const CurrencyText({
    super.key,
    required this.amount,
    this.currencyCode = 'USD',
    this.style,
    this.compact = false,
  });

  final double amount;
  final String currencyCode;
  final TextStyle? style;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final text = compact
        ? NumberFormat.compactCurrency(
            locale: 'en_US',
            symbol: _currencySymbol(currencyCode),
          ).format(amount)
        : NumberFormat.currency(
            locale: 'en_US',
            symbol: _currencySymbol(currencyCode),
            decimalDigits: 2,
          ).format(amount);

    return Text(text, style: style ?? Theme.of(context).textTheme.titleMedium);
  }

  String _currencySymbol(String code) {
    switch (code) {
      case 'USD':
        return r'$';
      case 'EUR':
        return '€';
      case 'GBP':
        return '£';
      default:
        return code;
    }
  }
}
