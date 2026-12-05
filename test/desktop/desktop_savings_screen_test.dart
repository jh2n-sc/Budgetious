import 'package:budgetious/app/theme.dart';
import 'package:budgetious/core/platform/app_layout_mode.dart';
import 'package:budgetious/core/widgets/desktop/desktop_page_header.dart';
import 'package:budgetious/core/widgets/desktop/desktop_side_drawer.dart';
import 'package:budgetious/features/budgets/domain/budget.dart';
import 'package:budgetious/features/budgets/presentation/providers.dart';
import 'package:budgetious/features/savings/domain/savings_pot.dart';
import 'package:budgetious/features/savings/domain/savings_transaction.dart';
import 'package:budgetious/features/savings/presentation/desktop_savings_screen.dart';
import 'package:budgetious/features/savings/presentation/providers.dart';
import 'package:budgetious/features/savings/presentation/savings_screen.dart';
import 'package:budgetious/core/widgets/amount_prompt_form.dart';
import 'package:budgetious/features/savings/presentation/widgets/move_from_pot_form.dart';
import 'package:budgetious/features/savings/presentation/widgets/move_leftover_sheet.dart';
import 'package:budgetious/features/savings/presentation/widgets/savings_pot_card.dart';
import 'package:budgetious/features/savings/presentation/widgets/savings_pot_form.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockSavingsController extends Mock implements SavingsController {}

void main() {
  final timestamp = DateTime(2026, 1, 1, 9, 30);

  final vacationPot = SavingsPot(
    id: 'savings-1',
    name: 'Vacation',
    amount: 250,
    createdAt: timestamp,
    updatedAt: timestamp,
  );
  final laptopPot = SavingsPot(
    id: 'savings-2',
    name: 'Laptop',
    amount: 400,
    createdAt: timestamp,
    updatedAt: timestamp,
  );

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

  final transactions = [
    SavingsTransaction(
      id: 't-1',
      potId: 'savings-1',
      amount: 250,
      note: 'Leftover transfer',
      createdAt: timestamp,
    ),
    SavingsTransaction(
      id: 't-2',
      potId: 'savings-2',
      amount: -50,
      note: 'Withdrawal',
      createdAt: timestamp,
    ),
  ];

  /// Pumps the desktop savings workspace at a wide desktop window size.
  Future<void> pumpDesktop(
    WidgetTester tester, {
    required List<SavingsPot> pots,
    double leftover = 120,
    List<SavingsTransaction> history = const <SavingsTransaction>[],
    SavingsController? controller,
    List<Budget> budgets = const <Budget>[],
    bool mobileGate = false,
    double width = 1280,
    double height = 800,
  }) async {
    tester.view.physicalSize = Size(width, height);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appLayoutModeProvider.overrideWithValue(AppLayoutMode.desktop),
          savingsPotsProvider.overrideWith((ref) => pots),
          availableLeftoverProvider.overrideWith((ref) async => leftover),
          savingsTransactionsProvider.overrideWith((ref) async => history),
          budgetListProvider.overrideWith((ref) => budgets),
          if (controller != null)
            savingsControllerProvider.overrideWithValue(controller),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home:
              mobileGate ? const SavingsScreen() : const DesktopSavingsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('SavingsScreen gates to the desktop workspace', (tester) async {
    await pumpDesktop(
      tester,
      pots: [vacationPot],
      history: transactions,
      mobileGate: true,
    );

    expect(find.byType(DesktopSavingsScreen), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsNothing);
  });

  testWidgets('renders the desktop header, hero row, pot grid and history',
      (tester) async {
    await pumpDesktop(
      tester,
      pots: [vacationPot, laptopPot],
      history: transactions,
    );

    final vacationCardLabel = find.descendant(
      of: find.byType(SavingsPotCard),
      matching: find.text('Vacation'),
    );
    final laptopCardLabel = find.descendant(
      of: find.byType(SavingsPotCard),
      matching: find.text('Laptop'),
    );

    // Desktop header instead of mobile AppBar chrome.
    expect(find.byType(DesktopPageHeader), findsOneWidget);
    expect(find.byType(AppBar), findsNothing);
    expect(find.byType(FloatingActionButton), findsNothing);
    expect(find.text('Savings'), findsOneWidget);

    // Two-column hero row.
    expect(find.text('Total savings'), findsOneWidget);
    expect(find.text('Available leftover'), findsOneWidget);
    // Side by side: the leftover card sits to the right of the total card.
    expect(
      tester.getTopLeft(find.text('Available leftover')).dx,
      greaterThan(tester.getTopRight(find.text('Total savings')).dx),
    );
    expect(
      tester.getTopLeft(find.text('Available leftover')).dy,
      lessThan(tester.getTopLeft(vacationCardLabel).dy),
    );

    // Multi-column pot grid.
    expect(find.byType(SavingsPotCard), findsNWidgets(2));
    // Multi-column: the second pot card sits to the right of the first.
    expect(
      tester.getTopLeft(laptopCardLabel).dx,
      greaterThan(tester.getTopRight(vacationCardLabel).dx),
    );

    // Persistent right-side history panel.
    expect(find.byType(DesktopSideDrawer), findsOneWidget);
    expect(find.text('Savings history'), findsOneWidget);
    expect(find.text('Vacation'), findsNWidgets(2));
    expect(find.textContaining('Leftover transfer'), findsOneWidget);
    expect(find.textContaining('Withdrawal'), findsOneWidget);
  });

  testWidgets('docks the history panel without a toggle on wide workspaces',
      (tester) async {
    await pumpDesktop(
      tester,
      pots: [vacationPot],
      history: transactions,
    );

    // Workspace >= 1100px: the panel is docked, always visible, and neither
    // the header toggle nor the panel close button is offered.
    expect(
      find.byKey(const ValueKey('desktop-savings-history-panel')),
      findsOneWidget,
    );
    expect(find.byType(DesktopSideDrawer), findsOneWidget);
    expect(find.text('Savings history'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('desktop-savings-history-toggle')),
      findsNothing,
    );
    expect(find.byTooltip('Close panel'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('opens the history in a dialog on narrow workspaces', (
    tester,
  ) async {
    await pumpDesktop(
      tester,
      pots: [vacationPot],
      history: transactions,
      width: 584,
    );

    // Narrow workspace: no docked panel, the header toggle takes over.
    expect(find.byType(DesktopSideDrawer), findsNothing);
    expect(
      find.byKey(const ValueKey('desktop-savings-history-panel')),
      findsNothing,
    );
    final toggle = find.byKey(
      const ValueKey('desktop-savings-history-toggle'),
    );
    expect(toggle, findsOneWidget);
    expect(find.byTooltip('History'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(toggle);
    await tester.pumpAndSettle();

    final dialog = find.byKey(
      const ValueKey('desktop-savings-history-dialog'),
    );
    expect(dialog, findsOneWidget);
    expect(find.byType(Dialog), findsOneWidget);
    expect(find.text('Savings history'), findsOneWidget);
    expect(find.textContaining('Leftover transfer'), findsOneWidget);
    expect(find.textContaining('Withdrawal'), findsOneWidget);
    expect(find.byType(DesktopSideDrawer), findsNothing);
    expect(tester.takeException(), isNull);

    // Barrier tap dismisses the dialog and leaves the workspace usable.
    await tester.tapAt(const Offset(4, 4));
    await tester.pumpAndSettle();
    expect(dialog, findsNothing);
    expect(find.byType(SavingsPotCard), findsOneWidget);
  });

  testWidgets('narrow header collapses Add pot to an icon button', (
    tester,
  ) async {
    await pumpDesktop(tester, pots: [vacationPot], width: 584);

    expect(find.text('Add pot'), findsNothing);
    final addPot = find.byKey(const ValueKey('desktop-add-pot'));
    expect(addPot, findsOneWidget);
    expect(find.byTooltip('Add pot'), findsOneWidget);

    await tester.tap(addPot);
    await tester.pumpAndSettle();
    expect(find.byType(SavingsPotForm), findsOneWidget);
    expect(find.byType(Dialog), findsOneWidget);
  });

  testWidgets('hero cards and pot grid never overflow on narrow workspaces', (
    tester,
  ) async {
    for (final width in <double>[584, 460, 320, 300]) {
      await pumpDesktop(
        tester,
        pots: [vacationPot, laptopPot],
        leftover: 1234.56,
        history: transactions,
        budgets: [monthlyBudget],
        width: width,
        height: 720,
      );

      expect(tester.takeException(), isNull, reason: 'overflowed at $width');
      expect(find.text('Total savings'), findsOneWidget);
      expect(find.text('Available leftover'), findsOneWidget);
      expect(find.byType(SavingsPotCard), findsNWidgets(2));
      // Hero cards stack vertically at these widths.
      expect(
        tester.getTopLeft(find.text('Available leftover')).dy,
        greaterThan(tester.getTopLeft(find.text('Total savings')).dy),
      );
    }
  });

  testWidgets('stacks the Move action under the amount on narrow cards', (
    tester,
  ) async {
    await pumpDesktop(
      tester,
      pots: [vacationPot],
      leftover: 1234.56,
      width: 320,
      height: 720,
    );

    final amountBottom = tester.getBottomLeft(find.text(r'$1,234.56')).dy;
    final move = find.byKey(const ValueKey('desktop-move-leftover'));
    expect(move, findsOneWidget);
    expect(tester.getTopLeft(move).dy, greaterThanOrEqualTo(amountBottom));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Add pot opens a centered dialog form', (tester) async {
    await pumpDesktop(tester, pots: [vacationPot]);

    await tester.tap(find.byKey(const ValueKey('desktop-add-pot')));
    await tester.pumpAndSettle();

    expect(find.byType(SavingsPotForm), findsOneWidget);
    expect(find.byType(Dialog), findsOneWidget);
    expect(find.byType(BottomSheet), findsNothing);
  });

  testWidgets('Move on Available leftover opens a centered dialog',
      (tester) async {
    await pumpDesktop(
      tester,
      pots: [vacationPot],
      leftover: 120,
      budgets: [monthlyBudget],
    );

    await tester.tap(find.byKey(const ValueKey('desktop-move-leftover')));
    await tester.pumpAndSettle();

    expect(find.byType(MoveLeftoverSheet), findsOneWidget);
    expect(find.byType(Dialog), findsOneWidget);
    expect(find.byType(BottomSheet), findsNothing);
  });

  testWidgets('pot actions open centered dialogs and call the controller',
      (tester) async {
    final controller = _MockSavingsController();
    when(() => controller.addMoney(any(), any())).thenAnswer((_) async {});
    when(
      () => controller.withdraw(any(), any(), note: any(named: 'note')),
    ).thenAnswer((_) async {});
    when(
      () => controller.transferToBudget(
        potId: any(named: 'potId'),
        budgetId: any(named: 'budgetId'),
        amount: any(named: 'amount'),
        budgetName: any(named: 'budgetName'),
      ),
    ).thenAnswer((_) async {});

    await pumpDesktop(
      tester,
      pots: [vacationPot],
      budgets: [monthlyBudget],
      controller: controller,
    );

    // Add money -> centered dialog -> controller.addMoney.
    await tester.tap(find.byTooltip('Add money'));
    await tester.pumpAndSettle();
    expect(find.text('Add money to "Vacation"'), findsOneWidget);
    expect(find.byType(Dialog), findsOneWidget);
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.byType(AmountPromptForm), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, 'Amount'), '75');
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    verify(() => controller.addMoney('savings-1', 75)).called(1);

    // Move money -> centered dialog -> controller.withdraw.
    await tester.tap(find.byTooltip('Move money'));
    await tester.pumpAndSettle();
    expect(find.text('Move money from "Vacation"'), findsOneWidget);
    expect(find.byType(Dialog), findsOneWidget);
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.byType(MoveFromPotForm), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, 'Amount'), '50');
    await tester.tap(find.text('Deduct').last);
    await tester.pumpAndSettle();
    verify(() => controller.withdraw('savings-1', 50, note: 'Withdrawal'))
        .called(1);

    // Move money -> transfer to a monthly budget.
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

  testWidgets('shows a desktop empty state when there are no pots',
      (tester) async {
    await pumpDesktop(
      tester,
      pots: const <SavingsPot>[],
      leftover: 0,
      history: transactions,
    );

    expect(find.text('No savings pots yet'), findsOneWidget);
    expect(
        find.text('Add a pot to start setting money aside.'), findsOneWidget);
    expect(find.byType(SavingsPotCard), findsNothing);
    // The inline empty-state action opens the same centered dialog.
    await tester.tap(find.widgetWithText(FilledButton, 'Add pot').last);
    await tester.pumpAndSettle();
    expect(find.byType(SavingsPotForm), findsOneWidget);
  });

  testWidgets('shows the history empty state without transactions',
      (tester) async {
    await pumpDesktop(tester, pots: [vacationPot]);

    expect(find.byType(DesktopSideDrawer), findsOneWidget);
    expect(find.text('No transactions yet'), findsOneWidget);
  });
}
