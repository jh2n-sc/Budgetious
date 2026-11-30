import 'dart:io';

import 'package:budgetious/core/csv/csv_store.dart';
import 'package:budgetious/core/storage/storage_paths.dart';
import 'package:budgetious/features/goals/data/goal_repository.dart';
import 'package:budgetious/features/goals/domain/monthly_goal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockStoragePaths extends Mock implements StoragePaths {}

void main() {
  late Directory tempDir;
  late File goalsFile;
  late GoalRepository repository;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('goal_repo_test_');
    goalsFile = File('${tempDir.path}/goals.csv');
    final paths = MockStoragePaths();
    when(() => paths.goalsFile()).thenAnswer((_) async => goalsFile);
    repository = GoalRepository(store: CsvStore(), paths: paths);
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  MonthlyGoal goal(String id, DateTime month, double amount) {
    final now = DateTime(2026, 1, 1);
    return MonthlyGoal(
      id: id,
      month: month,
      amount: amount,
      createdAt: now,
      updatedAt: now,
    );
  }

  test('saves and loads a goal for its month only', () async {
    await repository.save(goal('g1', DateTime(2026, 3), 500));

    expect(await repository.fetchForMonth(DateTime(2026, 3, 20)), isNotNull);
    expect((await repository.fetchForMonth(DateTime(2026, 3)))!.amount, 500);
    expect(await repository.fetchForMonth(DateTime(2026, 4)), isNull);
  });

  test('saving the same month replaces the earlier goal', () async {
    await repository.save(goal('g1', DateTime(2026, 3), 500));
    await repository.save(goal('g2', DateTime(2026, 3), 800));

    final all = await repository.fetchAll();
    expect(all, hasLength(1));
    expect(all.single.amount, 800);
  });

  test('delete removes the goal for that month', () async {
    await repository.save(goal('g1', DateTime(2026, 3), 500));
    await repository.delete(DateTime(2026, 3));

    expect(await repository.fetchAll(), isEmpty);
  });
}
