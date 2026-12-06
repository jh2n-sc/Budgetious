import 'package:budgetious/features/sync/domain/sync_status.dart';
import 'package:budgetious/features/sync/presentation/widgets/sync_status_badge.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pumpBadge(WidgetTester tester, SyncStatus status) {
    return tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(child: SyncStatusBadge(status: status)),
        ),
      ),
    );
  }

  testWidgets('idle badge renders Not synced', (tester) async {
    await pumpBadge(tester, SyncStatus.idle);
    expect(find.text('Not synced'), findsOneWidget);
  });

  testWidgets('syncing badge renders Syncing', (tester) async {
    await pumpBadge(tester, SyncStatus.syncing);
    expect(find.text('Syncing'), findsOneWidget);
    expect(find.byIcon(Icons.cloud_sync_outlined), findsOneWidget);
  });

  testWidgets('synced badge renders Synced', (tester) async {
    await pumpBadge(tester, SyncStatus.synced);
    expect(find.text('Synced'), findsOneWidget);
    expect(find.byIcon(Icons.cloud_done_outlined), findsOneWidget);
  });

  testWidgets('offline badge renders Offline', (tester) async {
    await pumpBadge(tester, SyncStatus.offline);
    expect(find.text('Offline'), findsOneWidget);
    expect(find.byIcon(Icons.cloud_off_outlined), findsOneWidget);
  });

  testWidgets('error badge renders Sync error', (tester) async {
    await pumpBadge(tester, SyncStatus.error);
    expect(find.text('Sync error'), findsOneWidget);
    expect(find.byIcon(Icons.error_outline), findsOneWidget);
  });
}
