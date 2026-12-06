import 'package:budgetious/app/theme.dart';
import 'package:budgetious/features/budgets/domain/budget.dart';
import 'package:budgetious/features/budgets/presentation/providers.dart';
import 'package:budgetious/features/savings/domain/savings_pot.dart';
import 'package:budgetious/features/savings/domain/savings_transaction.dart';
import 'package:budgetious/features/savings/presentation/providers.dart';
import 'package:budgetious/features/savings/presentation/savings_screen.dart';
import 'package:budgetious/features/savings/presentation/widgets/move_from_pot_form.dart';
import 'package:budgetious/features/savings/presentation/widgets/savings_pot_form.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:mocktail/mocktail.dart';

class _MockSavingsController extends Mock implements SavingsController {}

void main() {
  final timestamp = DateTime(2026, 1, 1);
  final pot = SavingsPot(
    id: 'savings-1',
    name: 'Vacation',
    amount: 250,
    createdAt: timestamp,
    updatedAt: timestamp,
  );

  Widget wrap(List<SavingsPot> pots, double leftover) {
    return ProviderScope(
      overrides: [
        savingsPotsProvider.overrideWith((ref) => pots),
        availableLeftoverProvider.overrideWith((ref) async => leftover),
        budgetListProvider.overrideWith((ref) => const <Budget>[]),
      ],
      child: MaterialApp(theme: AppTheme.light, home: const SavingsScreen()),
    );
  }

  testWidgets('shows the total, pots, and leftover card', (tester) async {
    await tester.pumpWidget(wrap([pot], 120));
    await tester.pumpAndSettle();

    expect(find.text('Total savings'), findsOneWidget);
    expect(find.text('Vacation'), findsOneWidget);
    expect(find.text('Available leftover'), findsOneWidget);
    expect(find.text('Add pot'), findsOneWidget);
  });

  testWidgets('shows the circular add-expense FAB next to Add pot', (
    tester,
  ) async {
    await tester.pumpWidget(wrap([pot], 120));
    await tester.pumpAndSettle();

    final fab = tester.widget<FloatingActionButton>(
      find.byType(FloatingActionButton),
    );
    expect(fab.tooltip, 'Add expense');
    expect(fab.shape, isA<CircleBorder>());
    expect(find.text('Add pot'), findsOneWidget);
  });

  testWidgets('shows an empty state when there are no pots', (tester) async {
    await tester.pumpWidget(wrap(const [], 0));
    await tester.pumpAndSettle();

    expect(find.text('No savings pots yet'), findsOneWidget);
  });

  testWidgets(
      'has the add-expense FAB and an inline top-of-page "Add pot" '
      'button', (tester) async {
    await tester.pumpWidget(wrap(const [], 0));
    await tester.pumpAndSettle();

    expect(find.byType(FloatingActionButton), findsOneWidget);
    expect(
      find.descendant(of: find.byType(AppBar), matching: find.text('Add pot')),
      findsNothing,
    );

    await tester.tap(find.text('Add pot'));
    await tester.pumpAndSettle();
    expect(find.byType(SavingsPotForm), findsOneWidget);
  });

  testWidgets('history tile tooltips long notes and keeps the timestamp', (
    tester,
  ) async {
    const note =
        'Transferred a very long note that would otherwise swallow the '
        'timestamp on a narrow phone screen';
    final transaction = SavingsTransaction(
      id: 't-1',
      potId: 'savings-1',
      amount: 25,
      note: note,
      createdAt: timestamp,
    );
    final expectedTimestamp = DateFormat.yMMMd().add_jm().format(timestamp);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          savingsPotsProvider.overrideWith((ref) => [pot]),
          savingsTransactionsProvider.overrideWith(
            (ref) async => [transaction],
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(body: SavingsHistorySheet()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.byWidgetPredicate(
        (widget) => widget is Tooltip && widget.message == note,
      ),
      findsOneWidget,
    );
    expect(find.text(note), findsOneWidget);
    expect(find.text(expectedTimestamp), findsOneWidget);
    expect(find.byTooltip('Vacation'), findsOneWidget);
  });

  testWidgets('Move money sheet deducts or transfers to a budget', (
    tester,
  ) async {
    final controller = _MockSavingsController();
    when(
      () => controller.withdraw(
        any(),
        any(),
        note: any(named: 'note'),
      ),
    ).thenAnswer((_) async {});
    when(
      () => controller.transferToBudget(
        potId: any(named: 'potId'),
        budgetId: any(named: 'budgetId'),
        amount: any(named: 'amount'),
        budgetName: any(named: 'budgetName'),
      ),
    ).thenAnswer((_) async {});

    final monthlyBudget = Budget(
      id: 'b-1',
      name: 'Groceries',
      categoryId: 'cat-1',
      amount: 500,
      periodStart: DateTime(2026, 1, 1),
      periodEnd: DateTime(2026, 1, 31),
      createdAt: timestamp,
      updatedAt: timestamp,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          savingsPotsProvider.overrideWith((ref) => [pot]),
          availableLeftoverProvider.overrideWith((ref) async => 120),
          budgetListProvider.overrideWith((ref) => [monthlyBudget]),
          savingsControllerProvider.overrideWithValue(controller),
        ],
        child: MaterialApp(theme: AppTheme.light, home: const SavingsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Move money'));
    await tester.pumpAndSettle();

    expect(find.text('Move money from "Vacation"'), findsOneWidget);
    // The shared move-from-pot form opens in the mobile bottom-sheet seam.
    expect(find.byType(MoveFromPotForm), findsOneWidget);
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.byType(Dialog), findsNothing);

    // Rejects amount above pot balance ($250).
    await tester.enterText(find.widgetWithText(TextField, 'Amount'), '300');
    await tester.tap(find.text('Deduct').last);
    await tester.pumpAndSettle();
    expect(find.text('Amount exceeds pot balance.'), findsOneWidget);

    // Deducts valid amount.
    await tester.enterText(find.widgetWithText(TextField, 'Amount'), '50');
    await tester.tap(find.text('Deduct').last);
    await tester.pumpAndSettle();

    verify(
      () => controller.withdraw('savings-1', 50, note: 'Withdrawal'),
    ).called(1);

    // Re-open and transfer to budget.
    await tester.tap(find.byTooltip('Move money'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('To budget'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Amount'), '80');
    await tester.tap(find.text('Transfer'));
    await tester.pumpAndSettle();

    verify(
      () => controller.transferToBudget(
        potId: 'savings-1',
        budgetId: 'b-1',
        amount: 80,
        budgetName: 'Groceries',
      ),
    ).called(1);
  });
}
