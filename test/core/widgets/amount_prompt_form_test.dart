import 'package:budgetious/app/theme.dart';
import 'package:budgetious/core/platform/app_layout_mode.dart';
import 'package:budgetious/core/widgets/amount_prompt_form.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Hosts an [AmountPromptForm] in a plain scaffold, the way the mobile sheets
/// and desktop dialogs embed it, and records the submitted amount.
class _FormHost extends StatefulWidget {
  const _FormHost({
    required this.onSubmit,
    this.initialAmount,
    this.maxAmount,
    this.maxAmountMessage = 'Amount is too large.',
    this.onClear,
    this.subtitle,
    this.validator,
  });

  final ValueChanged<double> onSubmit;
  final double? initialAmount;
  final double? maxAmount;
  final String maxAmountMessage;
  final VoidCallback? onClear;
  final String? subtitle;
  final String? Function(double amount)? validator;

  @override
  State<_FormHost> createState() => _FormHostState();
}

class _FormHostState extends State<_FormHost> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: AmountPromptForm(
            title: 'Add money to "Vacation"',
            subtitle: widget.subtitle,
            label: 'Amount',
            submitLabel: 'Add',
            initialAmount: widget.initialAmount,
            maxAmount: widget.maxAmount,
            maxAmountMessage: widget.maxAmountMessage,
            validator: widget.validator,
            onClear: widget.onClear,
            onCancel: () => Navigator.of(context).maybePop(),
            onSubmit: widget.onSubmit,
          ),
        ),
      ),
    );
  }
}

/// Opens [showAmountPromptModal] from a real button so the adaptive container
/// (bottom sheet vs centered dialog) is exercised end to end.
class _ModalHost extends StatefulWidget {
  const _ModalHost({
    this.layoutMode,
    this.initialAmount,
    this.maxAmount,
    this.onClear,
  });

  final AppLayoutMode? layoutMode;
  final double? initialAmount;
  final double? maxAmount;
  final VoidCallback? onClear;

  @override
  State<_ModalHost> createState() => _ModalHostState();
}

class _ModalHostState extends State<_ModalHost> {
  double? result;
  bool resolved = false;

  Future<void> _open() async {
    final value = await showAmountPromptModal(
      context: context,
      title: 'Add money to "Vacation"',
      label: 'Amount',
      submitLabel: 'Add',
      initialAmount: widget.initialAmount,
      maxAmount: widget.maxAmount,
      onClear: widget.onClear,
      layoutMode: widget.layoutMode,
    );
    if (mounted) {
      setState(() {
        result = value;
        resolved = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: FilledButton(
          onPressed: _open,
          child: const Text('open prompt'),
        ),
      ),
    );
  }
}

void main() {
  Widget app(Widget home, {AppLayoutMode? layoutMode}) {
    return ProviderScope(
      overrides: [
        if (layoutMode != null)
          appLayoutModeProvider.overrideWithValue(layoutMode),
      ],
      child: MaterialApp(theme: AppTheme.light, home: home),
    );
  }

  testWidgets('submits a valid amount', (tester) async {
    final submitted = <double>[];
    await tester.pumpWidget(app(_FormHost(onSubmit: submitted.add)));

    await tester.enterText(find.widgetWithText(TextField, 'Amount'), '42.50');
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();

    expect(submitted, [42.5]);
    expect(find.text('Enter a valid amount.'), findsNothing);
  });

  testWidgets('rejects an empty field', (tester) async {
    final submitted = <double>[];
    await tester.pumpWidget(app(_FormHost(onSubmit: submitted.add)));

    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();

    expect(submitted, isEmpty);
    expect(find.text('Enter a valid amount.'), findsOneWidget);
  });

  testWidgets('rejects a non-numeric value', (tester) async {
    final submitted = <double>[];
    await tester.pumpWidget(app(_FormHost(onSubmit: submitted.add)));

    await tester.enterText(find.widgetWithText(TextField, 'Amount'), 'abc');
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();

    expect(submitted, isEmpty);
    expect(find.text('Enter a valid amount.'), findsOneWidget);
  });

  testWidgets('rejects zero and clears the error once edited', (tester) async {
    final submitted = <double>[];
    await tester.pumpWidget(app(_FormHost(onSubmit: submitted.add)));

    await tester.enterText(find.widgetWithText(TextField, 'Amount'), '0');
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();

    expect(submitted, isEmpty);
    expect(find.text('Enter an amount greater than zero.'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, 'Amount'), '5');
    await tester.pumpAndSettle();
    expect(find.text('Enter an amount greater than zero.'), findsNothing);
  });

  testWidgets('enforces the optional max amount', (tester) async {
    final submitted = <double>[];
    await tester.pumpWidget(
      app(_FormHost(onSubmit: submitted.add, maxAmount: 100)),
    );

    await tester.enterText(find.widgetWithText(TextField, 'Amount'), '150');
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();

    expect(submitted, isEmpty);
    expect(find.text('Amount is too large.'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, 'Amount'), '100');
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();

    expect(submitted, [100]);
  });

  testWidgets('uses a custom max amount message and validator', (tester) async {
    final submitted = <double>[];
    await tester.pumpWidget(
      app(
        _FormHost(
          onSubmit: submitted.add,
          maxAmount: 10,
          maxAmountMessage: 'Too much for this pot.',
          validator: (amount) => amount == 3 ? 'Three is not allowed.' : null,
        ),
      ),
    );

    await tester.enterText(find.widgetWithText(TextField, 'Amount'), '11');
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    expect(find.text('Too much for this pot.'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, 'Amount'), '3');
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    expect(find.text('Three is not allowed.'), findsOneWidget);
    expect(submitted, isEmpty);
  });

  testWidgets('pre-fills the initial amount and shows an optional subtitle', (
    tester,
  ) async {
    await tester.pumpWidget(
      app(
        _FormHost(
          onSubmit: (_) {},
          initialAmount: 250,
          subtitle: 'Available: 250.00',
        ),
      ),
    );

    expect(
      tester.widget<TextField>(find.byType(TextField)).controller?.text,
      '250.00',
    );
    expect(find.text('Available: 250.00'), findsOneWidget);
  });

  testWidgets('offers Clear only when a clear callback is provided', (
    tester,
  ) async {
    var cleared = 0;
    await tester.pumpWidget(
      app(_FormHost(onSubmit: (_) {}, onClear: () => cleared++)),
    );
    expect(find.text('Clear'), findsOneWidget);

    await tester.tap(find.text('Clear'));
    await tester.pumpAndSettle();
    expect(cleared, 1);

    await tester.pumpWidget(app(_FormHost(onSubmit: (_) {})));
    expect(find.text('Clear'), findsNothing);
  });

  testWidgets('opens as a bottom sheet on mobile', (tester) async {
    await tester.pumpWidget(
      app(const _ModalHost(layoutMode: AppLayoutMode.mobile)),
    );
    final host = tester.state<_ModalHostState>(find.byType(_ModalHost));

    await tester.tap(find.text('open prompt'));
    await tester.pumpAndSettle();

    expect(find.byType(AmountPromptForm), findsOneWidget);
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.byType(Dialog), findsNothing);
    expect(find.text('Add money to "Vacation"'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, 'Amount'), '75');
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();

    expect(host.resolved, isTrue);
    expect(host.result, 75);
    expect(find.byType(AmountPromptForm), findsNothing);
  });

  testWidgets('opens as a centered dialog on desktop', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      app(
        const _ModalHost(
          layoutMode: AppLayoutMode.desktop,
          initialAmount: 250,
          maxAmount: 1000,
        ),
      ),
    );
    final host = tester.state<_ModalHostState>(find.byType(_ModalHost));

    await tester.tap(find.text('open prompt'));
    await tester.pumpAndSettle();

    expect(find.byType(AmountPromptForm), findsOneWidget);
    expect(find.byType(Dialog), findsOneWidget);
    expect(find.byType(BottomSheet), findsNothing);
    // The helper forwards the initial value and the max bound to the form.
    expect(find.text('250.00'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, 'Amount'), '1500');
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    expect(find.text('Amount is too large.'), findsOneWidget);
    expect(host.result, isNull);

    await tester.enterText(find.widgetWithText(TextField, 'Amount'), '125');
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();

    expect(host.result, 125);
    expect(find.byType(AmountPromptForm), findsNothing);
  });

  testWidgets('resolves to null when dismissed or cleared', (tester) async {
    var cleared = 0;
    await tester.pumpWidget(
      app(
        _ModalHost(onClear: () => cleared++),
        layoutMode: AppLayoutMode.desktop,
      ),
    );
    final host = tester.state<_ModalHostState>(find.byType(_ModalHost));

    await tester.tap(find.text('open prompt'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(host.resolved, isTrue);
    expect(host.result, isNull);

    host.resolved = false;
    await tester.pumpAndSettle();
    await tester.tap(find.text('open prompt'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Clear'));
    await tester.pumpAndSettle();

    expect(cleared, 1);
    expect(host.resolved, isTrue);
    expect(host.result, isNull);
  });
}
