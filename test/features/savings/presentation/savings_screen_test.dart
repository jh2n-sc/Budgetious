import 'package:budgetious/app/theme.dart';
import 'package:budgetious/features/budgets/domain/budget.dart';
import 'package:budgetious/features/budgets/presentation/providers.dart';
import 'package:budgetious/features/savings/domain/savings_pot.dart';
import 'package:budgetious/features/savings/presentation/providers.dart';
import 'package:budgetious/features/savings/presentation/savings_screen.dart';
import 'package:budgetious/features/savings/presentation/widgets/savings_pot_form.dart';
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
}
