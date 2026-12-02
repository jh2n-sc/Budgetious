import 'package:budgetious/app/theme.dart';
import 'package:budgetious/core/domain/category.dart';
import 'package:budgetious/features/budgets/domain/budget.dart';
import 'package:budgetious/features/budgets/domain/budget_math.dart';
import 'package:budgetious/features/budgets/presentation/budgets_screen.dart';
import 'package:budgetious/features/budgets/presentation/providers.dart';
import 'package:budgetious/features/expenses/domain/expense.dart';
import 'package:budgetious/features/expenses/presentation/expenses_screen.dart';
import 'package:budgetious/features/expenses/presentation/providers.dart';
import 'package:budgetious/features/home/presentation/home_dashboard_screen.dart';
import 'package:budgetious/features/home/presentation/providers.dart';
import 'package:budgetious/features/savings/domain/savings_pot.dart';
import 'package:budgetious/features/savings/presentation/providers.dart';
import 'package:budgetious/features/savings/presentation/savings_screen.dart';
import 'package:budgetious/features/settings/data/settings_repository.dart';
import 'package:budgetious/features/settings/domain/app_settings.dart';
import 'package:budgetious/features/settings/presentation/providers.dart';
import 'package:budgetious/features/settings/presentation/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// In-memory settings store so the Settings screen never touches the device.
class _FakeSettingsRepository extends SettingsRepository {
  _FakeSettingsRepository(this.stored);

  AppSettings stored;

  @override
  Future<AppSettings> load() async => stored;

  @override
  Future<void> save(AppSettings settings) async {
    stored = settings;
  }
}

void main() {
  final now = DateTime(2026, 3, 15);
  final timestamp = DateTime(2026, 1, 1);

  Widget wrap(Widget child, List<Override> overrides) {
    return ProviderScope(
      overrides: [homeNowProvider.overrideWithValue(now), ...overrides],
      child: MaterialApp(theme: AppTheme.light, home: child),
    );
  }

  /// The single circular add-expense FAB on the current screen.
  void expectAddExpenseFab(WidgetTester tester) {
    final fab = tester.widget<FloatingActionButton>(
      find.byType(FloatingActionButton),
    );
    expect(fab.tooltip, 'Add expense');
    expect(fab.shape, isA<CircleBorder>());
    expect(
      find.descendant(
        of: find.byType(FloatingActionButton),
        matching: find.byIcon(Icons.add),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byType(FloatingActionButton),
        matching: find.text('Add expense'),
      ),
      findsNothing,
    );
  }

  testWidgets('home shows the circular add-expense FAB', (tester) async {
    await tester.pumpWidget(
      wrap(const HomeDashboardScreen(), [
        budgetListProvider.overrideWith((ref) => const <Budget>[]),
        expenseListProvider.overrideWith((ref) => const <Expense>[]),
        categoryListProvider.overrideWith((ref) => const <Category>[]),
      ]),
    );
    await tester.pumpAndSettle();

    expectAddExpenseFab(tester);
  });

  testWidgets('budgets shows the circular add-expense FAB and Add budget', (
    tester,
  ) async {
    await tester.pumpWidget(
      wrap(const BudgetsScreen(), [
        budgetSummariesProvider.overrideWith(
          (ref) => const <BudgetSummary>[],
        ),
        categoryListProvider.overrideWith((ref) => const <Category>[]),
      ]),
    );
    await tester.pumpAndSettle();

    expectAddExpenseFab(tester);
    // Inline button at the top of the page, never in the app bar.
    expect(find.text('Add budget'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.text('Add budget'),
      ),
      findsNothing,
    );
  });

  testWidgets('expenses shows the circular add-expense FAB', (tester) async {
    await tester.pumpWidget(
      wrap(const ExpensesScreen(), [
        filteredExpensesProvider.overrideWithValue(
          const AsyncData<List<Expense>>([]),
        ),
        filteredTotalProvider.overrideWithValue(const AsyncData<double>(0)),
        expenseCategoriesProvider.overrideWith((ref) => const <Category>[]),
        expenseBudgetLabelsProvider.overrideWith(
          (ref) => const <String, String>{},
        ),
      ]),
    );
    await tester.pumpAndSettle();

    expectAddExpenseFab(tester);
  });

  testWidgets('savings shows the circular add-expense FAB and Add pot', (
    tester,
  ) async {
    await tester.pumpWidget(
      wrap(const SavingsScreen(), [
        savingsPotsProvider.overrideWith(
          (ref) => <SavingsPot>[
            SavingsPot(
              id: 'savings-1',
              name: 'Vacation',
              amount: 100,
              createdAt: timestamp,
              updatedAt: timestamp,
            ),
          ],
        ),
        availableLeftoverProvider.overrideWith((ref) async => 0.0),
        budgetListProvider.overrideWith((ref) => const <Budget>[]),
      ]),
    );
    await tester.pumpAndSettle();

    expectAddExpenseFab(tester);
    // Inline button at the top of the page, never in the app bar.
    expect(find.text('Add pot'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.text('Add pot'),
      ),
      findsNothing,
    );
  });

  testWidgets('settings has no floating action button', (tester) async {
    await tester.pumpWidget(
      wrap(const SettingsScreen(), [
        settingsRepositoryProvider.overrideWithValue(
          _FakeSettingsRepository(const AppSettings()),
        ),
        expenseCategoriesProvider.overrideWith((ref) => const <Category>[]),
      ]),
    );
    await tester.pumpAndSettle();

    expect(find.byType(FloatingActionButton), findsNothing);
    expect(find.byTooltip('Add expense'), findsNothing);
  });
}
