import 'package:budgetious/core/widgets/currency_text.dart';
import 'package:budgetious/features/settings/data/settings_repository.dart';
import 'package:budgetious/features/settings/domain/app_settings.dart';
import 'package:budgetious/features/settings/presentation/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeSettingsRepository extends SettingsRepository {
  _FakeSettingsRepository(this.stored);

  final AppSettings stored;

  @override
  Future<AppSettings> load() async => stored;

  @override
  Future<void> save(AppSettings settings) async {}
}

Widget _wrap(String currencyCode, Widget child) {
  return ProviderScope(
    overrides: [
      settingsRepositoryProvider.overrideWithValue(
        _FakeSettingsRepository(AppSettings(currencyCode: currencyCode)),
      ),
    ],
    child: MaterialApp(home: Scaffold(body: child)),
  );
}

void main() {
  test('currencySymbol maps every supported currency', () {
    expect(currencySymbol('USD'), r'$');
    expect(currencySymbol('EUR'), '€');
    expect(currencySymbol('GBP'), '£');
    expect(currencySymbol('PHP'), '₱');
    expect(currencySymbol('JPY'), '¥');
  });

  test('currencySymbol shows unknown codes verbatim', () {
    expect(currencySymbol('XYZ'), 'XYZ');
  });

  testWidgets('renders the currency selected in settings', (tester) async {
    await tester.pumpWidget(_wrap('PHP', const CurrencyText(amount: 1234.5)));
    await tester.pumpAndSettle();

    expect(find.text('₱1,234.50'), findsOneWidget);
  });

  testWidgets('renders JPY from settings', (tester) async {
    await tester.pumpWidget(_wrap('JPY', const CurrencyText(amount: 500)));
    await tester.pumpAndSettle();

    expect(find.text('¥500.00'), findsOneWidget);
  });

  testWidgets('compact rendering uses the selected symbol', (tester) async {
    await tester.pumpWidget(
      _wrap('EUR', const CurrencyText(amount: 1500000, compact: true)),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('€'), findsOneWidget);
  });

  testWidgets('an explicit currencyCode overrides settings', (tester) async {
    await tester.pumpWidget(
      _wrap('PHP', const CurrencyText(amount: 10, currencyCode: 'GBP')),
    );
    await tester.pumpAndSettle();

    expect(find.text('£10.00'), findsOneWidget);
  });
}
