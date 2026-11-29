import 'package:budgetious/features/sync/domain/sync_status.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('exposes the visible status values', () {
    expect(SyncStatus.values, [
      SyncStatus.idle,
      SyncStatus.syncing,
      SyncStatus.synced,
      SyncStatus.offline,
      SyncStatus.error,
    ]);
  });

  test('isBusy only while syncing', () {
    for (final status in SyncStatus.values) {
      expect(status.isBusy, status == SyncStatus.syncing);
    }
  });

  test('hasFailed covers offline and error', () {
    expect(SyncStatus.offline.hasFailed, isTrue);
    expect(SyncStatus.error.hasFailed, isTrue);
    expect(SyncStatus.idle.hasFailed, isFalse);
    expect(SyncStatus.synced.hasFailed, isFalse);
  });
}
