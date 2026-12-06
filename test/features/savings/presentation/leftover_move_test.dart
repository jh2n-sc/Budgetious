import 'package:budgetious/features/budgets/domain/budget_credit.dart';
import 'package:budgetious/features/budgets/presentation/providers.dart';
import 'package:budgetious/features/savings/data/leftover_repository.dart';
import 'package:budgetious/features/savings/domain/leftover_pool.dart';
import 'package:budgetious/features/savings/presentation/providers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockLeftoverRepository extends Mock implements LeftoverRepository {}

class MockSavingsController extends Mock implements SavingsController {}

class MockBudgetCreditController extends Mock
    implements BudgetCreditController {}

void main() {
  final timestamp = DateTime.utc(2026, 1, 1);
  final pool = LeftoverPool(
    id: 'pool',
    lastClosedMonth: DateTime(2025, 12),
    available: 500,
    createdAt: timestamp,
    updatedAt: timestamp,
  );

  late MockLeftoverRepository repository;
  late MockSavingsController savings;
  late MockBudgetCreditController credits;
  late int changes;

  setUpAll(() {
    registerFallbackValue(pool);
  });

  setUp(() {
    repository = MockLeftoverRepository();
    savings = MockSavingsController();
    credits = MockBudgetCreditController();
    changes = 0;

    when(() => repository.fetch()).thenAnswer((_) async => pool);
    when(() => repository.save(any())).thenAnswer((_) async {});
    when(
      () => savings.addMoney(any(), any(), note: any(named: 'note')),
    ).thenAnswer((_) async {});
    when(
      () => credits.addCredit(
        budgetId: any(named: 'budgetId'),
        month: any(named: 'month'),
        amount: any(named: 'amount'),
      ),
    ).thenAnswer(
      (_) async => BudgetCredit(
        id: 'credit',
        budgetId: 'food',
        month: timestamp,
        amount: 1,
        createdAt: timestamp,
      ),
    );
  });

  LeftoverController buildController() => LeftoverController(
        repository: repository,
        savings: savings,
        budgetCredits: credits,
        onChanged: () => changes++,
      );

  test('non-positive allocations are dropped before the total is summed',
      () async {
    await buildController().moveLeftover(const [
      LeftoverAllocation(
        targetType: LeftoverTargetType.pot,
        targetId: 'pot-1',
        amount: 100,
      ),
      LeftoverAllocation(
        targetType: LeftoverTargetType.budget,
        targetId: 'food',
        amount: 0,
      ),
      LeftoverAllocation(
        targetType: LeftoverTargetType.pot,
        targetId: 'pot-2',
        amount: -50,
      ),
    ]);

    final saved = verify(() => repository.save(captureAny())).captured.single
        as LeftoverPool;
    expect(saved.available, 400, reason: 'only the 100 was moved');
    verify(() => savings.addMoney('pot-1', 100, note: any(named: 'note')))
        .called(1);
    verifyNever(
        () => savings.addMoney('pot-2', any(), note: any(named: 'note')));
    verifyNever(
      () => credits.addCredit(
        budgetId: 'food',
        month: any(named: 'month'),
        amount: any(named: 'amount'),
      ),
    );
    expect(changes, 1);
  });

  test('an empty move is ignored', () async {
    await buildController().moveLeftover(const []);

    verifyNever(() => repository.fetch());
    verifyNever(() => repository.save(any()));
    expect(changes, 0);
  });

  test('a move larger than the pool is rejected before any target changes',
      () async {
    await expectLater(
      buildController().moveLeftover(const [
        LeftoverAllocation(
          targetType: LeftoverTargetType.pot,
          targetId: 'pot-1',
          amount: 600,
        ),
      ]),
      throwsStateError,
    );

    verifyNever(() => repository.save(any()));
    verifyNever(() => savings.addMoney(any(), any(), note: any(named: 'note')));
  });
}
