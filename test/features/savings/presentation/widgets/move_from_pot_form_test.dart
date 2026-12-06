import 'package:budgetious/app/theme.dart';
import 'package:budgetious/features/budgets/domain/budget.dart';
import 'package:budgetious/features/savings/domain/savings_pot.dart';
import 'package:budgetious/features/savings/presentation/widgets/move_from_pot_form.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final timestamp = DateTime(2026, 1, 1);
  final pot = SavingsPot(
    id: 'savings-1',
    name: 'Vacation',
    amount: 250,
    createdAt: timestamp,
    updatedAt: timestamp,
  );
  final groceries = Budget(
    id: 'b-1',
    name: 'Groceries',
    categoryId: 'cat-1',
    amount: 500,
    periodStart: DateTime(2026, 1, 1),
    periodEnd: DateTime(2026, 1, 31),
    createdAt: timestamp,
    updatedAt: timestamp,
  );
  final travel = Budget(
    id: 'b-2',
    name: 'Travel',
    categoryId: 'cat-1',
    amount: 400,
    periodStart: DateTime(2026, 1, 1),
    periodEnd: DateTime(2026, 1, 31),
    createdAt: timestamp,
    updatedAt: timestamp,
  );

  Future<void> pumpForm(
    WidgetTester tester, {
    required List<Budget> budgets,
    required Future<void> Function(double amount, String note) onWithdraw,
    required Future<void> Function(Budget budget, double amount) onTransfer,
    VoidCallback? onCancel,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: SingleChildScrollView(
                  child: MoveFromPotForm(
                    pot: pot,
                    budgets: budgets,
                    onCancel: onCancel ?? () {},
                    onWithdraw: onWithdraw,
                    onTransfer: onTransfer,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('defaults to withdraw mode and withdraws with a custom note', (
    tester,
  ) async {
    final withdrawals = <(double, String)>[];
    final transfers = <(Budget, double)>[];
    await pumpForm(
      tester,
      budgets: [groceries],
      onWithdraw: (amount, note) async => withdrawals.add((amount, note)),
      onTransfer: (budget, amount) async => transfers.add((budget, amount)),
    );

    expect(find.text('Move money from "Vacation"'), findsOneWidget);
    expect(find.text('Available: '), findsOneWidget);
    // Withdraw mode shows the optional note and no budget picker.
    expect(find.text('Note (optional)'), findsOneWidget);
    expect(find.text('Target budget'), findsNothing);
    expect(find.widgetWithText(TextButton, 'Cancel'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, 'Amount'), '40');
    await tester.enterText(
      find.widgetWithText(TextField, 'Note (optional)'),
      'Rent',
    );
    await tester.tap(find.text('Deduct').last);
    await tester.pumpAndSettle();

    expect(withdrawals, [(40.0, 'Rent')]);
    expect(transfers, isEmpty);
  });

  testWidgets('falls back to the Withdrawal note when the note is empty', (
    tester,
  ) async {
    final withdrawals = <(double, String)>[];
    await pumpForm(
      tester,
      budgets: [groceries],
      onWithdraw: (amount, note) async => withdrawals.add((amount, note)),
      onTransfer: (budget, amount) async {},
    );

    await tester.enterText(find.widgetWithText(TextField, 'Amount'), '25');
    await tester.tap(find.text('Deduct').last);
    await tester.pumpAndSettle();

    expect(withdrawals, [(25.0, 'Withdrawal')]);
  });

  testWidgets('switching to transfer mode swaps the note for budget targets', (
    tester,
  ) async {
    final transfers = <(Budget, double)>[];
    await pumpForm(
      tester,
      budgets: [groceries, travel],
      onWithdraw: (amount, note) async {},
      onTransfer: (budget, amount) async => transfers.add((budget, amount)),
    );

    await tester.tap(find.text('To budget'));
    await tester.pumpAndSettle();

    expect(find.text('Target budget'), findsOneWidget);
    expect(find.text('Note (optional)'), findsNothing);
    expect(find.widgetWithText(TextButton, 'Cancel'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, 'Amount'), '80');
    await tester.tap(find.text('Transfer'));
    await tester.pumpAndSettle();

    // The first monthly budget is preselected.
    expect(transfers, [(groceries, 80.0)]);
  });

  testWidgets('the target budget picker retargets the transfer', (
    tester,
  ) async {
    final transfers = <(Budget, double)>[];
    await pumpForm(
      tester,
      budgets: [groceries, travel],
      onWithdraw: (amount, note) async {},
      onTransfer: (budget, amount) async => transfers.add((budget, amount)),
    );

    await tester.tap(find.text('To budget'));
    await tester.pumpAndSettle();

    // The picker shows the preselected budget and lists every monthly budget.
    expect(find.text('Groceries'), findsOneWidget);
    await tester.tap(find.text('Groceries'));
    await tester.pumpAndSettle();
    expect(find.text('Travel'), findsOneWidget);
    await tester.tap(find.text('Travel'));
    await tester.pumpAndSettle();

    await tester.enterText(find.widgetWithText(TextField, 'Amount'), '60');
    await tester.tap(find.text('Transfer'));
    await tester.pumpAndSettle();

    expect(transfers, [(travel, 60.0)]);
  });

  testWidgets('blocks transfer mode when there are no monthly budgets', (
    tester,
  ) async {
    var submitted = false;
    await pumpForm(
      tester,
      budgets: const <Budget>[],
      onWithdraw: (amount, note) async => submitted = true,
      onTransfer: (budget, amount) async => submitted = true,
    );

    await tester.tap(find.text('To budget'));
    await tester.pumpAndSettle();

    expect(find.text('Create a monthly budget first.'), findsOneWidget);
    expect(find.text('Target budget'), findsNothing);

    await tester.enterText(find.widgetWithText(TextField, 'Amount'), '10');
    await tester.tap(find.text('Transfer'));
    await tester.pumpAndSettle();

    expect(submitted, isFalse);
  });

  testWidgets('rejects amounts above the pot balance', (tester) async {
    var submitted = false;
    await pumpForm(
      tester,
      budgets: [groceries],
      onWithdraw: (amount, note) async => submitted = true,
      onTransfer: (budget, amount) async => submitted = true,
    );

    await tester.enterText(find.widgetWithText(TextField, 'Amount'), '300');
    await tester.tap(find.text('Deduct').last);
    await tester.pumpAndSettle();

    expect(find.text('Amount exceeds pot balance.'), findsOneWidget);
    expect(submitted, isFalse);

    await tester.enterText(find.widgetWithText(TextField, 'Amount'), '250');
    await tester.pumpAndSettle();
    expect(find.text('Amount exceeds pot balance.'), findsNothing);
  });

  testWidgets('rejects empty and zero amounts', (tester) async {
    var submitted = false;
    await pumpForm(
      tester,
      budgets: [groceries],
      onWithdraw: (amount, note) async => submitted = true,
      onTransfer: (budget, amount) async => submitted = true,
    );

    await tester.tap(find.text('Deduct').last);
    await tester.pumpAndSettle();
    expect(find.text('Enter an amount greater than zero.'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, 'Amount'), '0');
    await tester.tap(find.text('Deduct').last);
    await tester.pumpAndSettle();
    expect(find.text('Enter an amount greater than zero.'), findsOneWidget);
    expect(submitted, isFalse);
  });

  testWidgets('surfaces a controller failure inline and stays open', (
    tester,
  ) async {
    await pumpForm(
      tester,
      budgets: [groceries],
      onWithdraw: (amount, note) async => throw StateError('disk unavailable'),
      onTransfer: (budget, amount) async {},
    );

    await tester.enterText(find.widgetWithText(TextField, 'Amount'), '30');
    await tester.tap(find.text('Deduct').last);
    await tester.pumpAndSettle();

    expect(find.textContaining('disk unavailable'), findsOneWidget);
    expect(find.text('Deduct'), findsNWidgets(2));
  });

  testWidgets('Cancel invokes the dismiss callback', (tester) async {
    var cancelled = 0;
    await pumpForm(
      tester,
      budgets: [groceries],
      onWithdraw: (amount, note) async {},
      onTransfer: (budget, amount) async {},
      onCancel: () => cancelled++,
    );

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(cancelled, 1);
  });

  testWidgets('lays out at 320px with 200% text without overflowing', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(2.0)),
            child: child ?? const SizedBox.shrink(),
          ),
          home: Scaffold(
            body: SingleChildScrollView(
              child: MoveFromPotForm(
                pot: pot,
                budgets: [groceries],
                onCancel: () {},
                onWithdraw: (amount, note) async {},
                onTransfer: (budget, amount) async {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // The Available row wraps instead of overflowing.
    expect(find.text('Available: '), findsOneWidget);

    // Compact widths drop the segment icons so the labels keep their width.
    final segmented = tester.widget<SegmentedButton<bool>>(
      find.byType(SegmentedButton<bool>),
    );
    expect(
      segmented.segments.map((segment) => segment.icon),
      everyElement(null),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('keeps segment icons on wide layouts', (tester) async {
    tester.view.physicalSize = const Size(600, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await pumpForm(
      tester,
      budgets: [groceries],
      onWithdraw: (amount, note) async {},
      onTransfer: (budget, amount) async {},
    );

    final segmented = tester.widget<SegmentedButton<bool>>(
      find.byType(SegmentedButton<bool>),
    );
    expect(
      segmented.segments.map((segment) => segment.icon),
      everyElement(isNotNull),
    );
  });
}
