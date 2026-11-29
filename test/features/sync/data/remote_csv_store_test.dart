import 'package:budgetious/features/sync/data/remote_csv_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockRemoteCsvStore extends Mock implements RemoteCsvStore {}

void main() {
  late MockRemoteCsvStore store;

  setUp(() {
    store = MockRemoteCsvStore();
  });

  test('download returns remote rows', () async {
    final rows = [
      {'id': 'a', 'updatedAt': '2024-01-01T00:00:00Z'},
    ];
    when(() => store.download('budgets.csv')).thenAnswer((_) async => rows);

    expect(await store.download('budgets.csv'), rows);
    verify(() => store.download('budgets.csv')).called(1);
  });

  test('download propagates failures', () async {
    when(
      () => store.download('expenses.csv'),
    ).thenAnswer((_) async => throw const OfflineException());

    await expectLater(
      store.download('expenses.csv'),
      throwsA(isA<OfflineException>()),
    );
  });

  test('upload forwards headers and rows', () async {
    const headers = ['id', 'updatedAt'];
    final rows = [
      {'id': 'a', 'updatedAt': '2024-01-01T00:00:00Z'},
    ];
    when(
      () => store.upload('expenses.csv', headers, rows),
    ).thenAnswer((_) async {});

    await store.upload('expenses.csv', headers, rows);

    verify(() => store.upload('expenses.csv', headers, rows)).called(1);
  });
}
