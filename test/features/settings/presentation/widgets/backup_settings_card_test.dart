import 'dart:io';

import 'package:budgetious/core/platform/app_layout_mode.dart';
import 'package:budgetious/core/platform/directory_picker.dart';
import 'package:budgetious/features/settings/data/backup_service.dart';
import 'package:budgetious/features/settings/data/settings_repository.dart';
import 'package:budgetious/features/settings/domain/app_settings.dart';
import 'package:budgetious/features/settings/presentation/providers.dart';
import 'package:budgetious/features/settings/presentation/widgets/backup_settings_card.dart';
import 'package:budgetious/features/sync/data/csv_archive_service.dart';
import 'package:budgetious/features/sync/presentation/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockBackupService extends Mock implements BackupService {}

class MockAppDataArchiveService extends Mock implements AppDataArchiveService {}

class MockDirectoryPicker extends Mock implements DirectoryPicker {}

class _InMemorySettingsRepository extends SettingsRepository {
  _InMemorySettingsRepository([this.stored = const AppSettings()]);

  AppSettings stored;

  @override
  Future<AppSettings> load() async => stored;

  @override
  Future<void> save(AppSettings settings) async {
    stored = settings;
  }
}

void main() {
  setUpAll(() {
    registerFallbackValue(
      BackupSnapshot(
        directory: Directory('/tmp/backups/fallback'),
        createdAt: DateTime.utc(2026),
      ),
    );
    registerFallbackValue(BackupStrategy.timestamped);
  });

  BackupSnapshot snapshot(String name, {int fileCount = 3}) {
    return BackupSnapshot(
      directory: Directory('/tmp/backups/$name'),
      createdAt: DateTime.utc(2026, 5, 1, 12),
      fileCount: fileCount,
    );
  }

  Future<List<BackupSnapshot>> Function() snapshotsOf(
    List<BackupSnapshot> list,
  ) {
    return () async => list;
  }

  Future<void> pumpCard(
    WidgetTester tester, {
    required MockBackupService backupService,
    required MockAppDataArchiveService archiveService,
    required Future<List<BackupSnapshot>> Function() snapshots,
    AppLayoutMode layoutMode = AppLayoutMode.mobile,
    AppSettings initial = const AppSettings(),
    DirectoryPicker? picker,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          settingsRepositoryProvider.overrideWithValue(
            _InMemorySettingsRepository(initial),
          ),
          backupServiceProvider.overrideWithValue(backupService),
          backupSnapshotsProvider.overrideWith((ref) => snapshots()),
          appDataArchiveServiceProvider.overrideWithValue(archiveService),
          appLayoutModeProvider.overrideWithValue(layoutMode),
          if (picker != null) directoryPickerProvider.overrideWithValue(picker),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(child: BackupSettingsCard()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('empty snapshot list shows the guidance text', (tester) async {
    await pumpCard(
      tester,
      backupService: MockBackupService(),
      archiveService: MockAppDataArchiveService(),
      snapshots: snapshotsOf(const []),
    );

    expect(find.text('Saved snapshots'), findsOneWidget);
    expect(find.textContaining('No snapshots yet.'), findsOneWidget);
  });

  testWidgets('a load failure shows a quiet caption instead of an error', (
    tester,
  ) async {
    await pumpCard(
      tester,
      backupService: MockBackupService(),
      archiveService: MockAppDataArchiveService(),
      snapshots: () async => throw StateError('no path_provider'),
    );

    expect(find.text('Could not load snapshots.'), findsOneWidget);
  });

  testWidgets('snapshots render newest first with an export action each', (
    tester,
  ) async {
    final newest = snapshot('20260501-120000-000000000');
    final oldest = snapshot('20260401-090000-000000000', fileCount: 0);
    await pumpCard(
      tester,
      backupService: MockBackupService(),
      archiveService: MockAppDataArchiveService(),
      snapshots: snapshotsOf([newest, oldest]),
    );

    expect(
      find.byKey(const ValueKey('snapshot-20260501-120000-000000000')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('snapshot-20260401-090000-000000000')),
      findsOneWidget,
    );

    // Newest first: the 2026-05-01 snapshot is rendered above the older one.
    final newestY = tester
        .getTopLeft(
          find.byKey(const ValueKey('snapshot-20260501-120000-000000000')),
        )
        .dy;
    final oldestY = tester
        .getTopLeft(
          find.byKey(const ValueKey('snapshot-20260401-090000-000000000')),
        )
        .dy;
    expect(newestY, lessThan(oldestY));

    expect(find.byTooltip('Export snapshot'), findsNWidgets(2));
    expect(find.byTooltip('Delete snapshot'), findsNWidgets(2));
    expect(
      find.byKey(const ValueKey('snapshot-delete-20260501-120000-000000000')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('snapshot-delete-20260401-090000-000000000')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('snapshot-export-20260501-120000-000000000')),
      findsOneWidget,
    );
    expect(find.text('3 table(s)'), findsOneWidget);
    // A snapshot whose folder could not be counted falls back to its name.
    expect(find.text('20260401-090000-000000000'), findsOneWidget);
  });

  testWidgets('tapping Export exports that snapshot and confirms the path', (
    tester,
  ) async {
    final newest = snapshot('20260501-120000-000000000');
    final archiveService = MockAppDataArchiveService();
    when(() => archiveService.exportSnapshot(any())).thenAnswer(
      (_) async => '/chosen/budgetious-snapshot-20260501-120000-000000000.zip',
    );

    await pumpCard(
      tester,
      backupService: MockBackupService(),
      archiveService: archiveService,
      snapshots: snapshotsOf([newest]),
    );

    await tester.tap(find.byTooltip('Export snapshot'));
    await tester.pumpAndSettle();

    verify(() => archiveService.exportSnapshot(newest)).called(1);
    expect(find.textContaining('Exported snapshot to '), findsOneWidget);
  });

  testWidgets('a cancelled export reports the cancellation', (tester) async {
    final archiveService = MockAppDataArchiveService();
    when(() => archiveService.exportSnapshot(any()))
        .thenAnswer((_) async => null);

    await pumpCard(
      tester,
      backupService: MockBackupService(),
      archiveService: archiveService,
      snapshots: snapshotsOf([snapshot('20260501-120000-000000000')]),
    );

    await tester.tap(find.byTooltip('Export snapshot'));
    await tester.pumpAndSettle();

    expect(find.text('Export cancelled.'), findsOneWidget);
  });

  testWidgets('a failing export surfaces the error', (tester) async {
    final archiveService = MockAppDataArchiveService();
    when(() => archiveService.exportSnapshot(any()))
        .thenThrow(const FileSystemException('disk full'));

    await pumpCard(
      tester,
      backupService: MockBackupService(),
      archiveService: archiveService,
      snapshots: snapshotsOf([snapshot('20260501-120000-000000000')]),
    );

    await tester.tap(find.byTooltip('Export snapshot'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Export failed:'), findsOneWidget);
  });

  testWidgets('Snapshot now creates a snapshot and refreshes the list', (
    tester,
  ) async {
    final created = snapshot('20260502-080000-000000000', fileCount: 2);
    var calls = 0;
    final backupService = MockBackupService();
    when(
      () => backupService.createSnapshot(
        strategy: any(named: 'strategy'),
        maxCount: any(named: 'maxCount'),
      ),
    ).thenAnswer((_) async {
      calls++;
      return created;
    });

    await pumpCard(
      tester,
      backupService: backupService,
      archiveService: MockAppDataArchiveService(),
      // The provider is re-read after invalidation, so the list grows.
      snapshots: () async => calls == 0 ? const [] : [created],
    );

    expect(find.textContaining('No snapshots yet.'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('settings-snapshot-now')));
    await tester.pumpAndSettle();

    verify(
      () => backupService.createSnapshot(
        strategy: BackupStrategy.timestamped,
        maxCount: defaultBackupCount,
      ),
    ).called(1);
    expect(find.text('Snapshot created.'), findsOneWidget);
    expect(find.text('2 table(s)'), findsOneWidget);
    expect(find.textContaining('No snapshots yet.'), findsNothing);
  });

  testWidgets('Snapshot now reports when there is nothing to snapshot', (
    tester,
  ) async {
    final backupService = MockBackupService();
    when(
      () => backupService.createSnapshot(
        strategy: any(named: 'strategy'),
        maxCount: any(named: 'maxCount'),
      ),
    ).thenAnswer((_) async => null);

    await pumpCard(
      tester,
      backupService: backupService,
      archiveService: MockAppDataArchiveService(),
      snapshots: snapshotsOf(const []),
    );

    await tester.tap(find.byKey(const ValueKey('settings-snapshot-now')));
    await tester.pumpAndSettle();

    expect(find.text('No local data to snapshot yet.'), findsOneWidget);
  });

  testWidgets('confirming Delete removes the snapshot and refreshes the list', (
    tester,
  ) async {
    final newest = snapshot('20260501-120000-000000000');
    final backupService = MockBackupService();
    when(() => backupService.deleteSnapshot(any()))
        .thenAnswer((_) async => true);

    var loads = 0;
    await pumpCard(
      tester,
      backupService: backupService,
      archiveService: MockAppDataArchiveService(),
      snapshots: () async {
        loads++;
        return loads == 1 ? [newest] : const [];
      },
    );

    expect(
      find.byKey(const ValueKey('snapshot-20260501-120000-000000000')),
      findsOneWidget,
    );

    await tester.tap(
      find.byKey(const ValueKey('snapshot-delete-20260501-120000-000000000')),
    );
    await tester.pumpAndSettle();

    // The confirmation dialog explains what is about to happen.
    expect(find.text('Delete snapshot?'), findsOneWidget);
    expect(find.textContaining('This cannot be undone.'), findsOneWidget);

    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    verify(() => backupService.deleteSnapshot(newest)).called(1);
    // Invalidating the provider re-runs it, so the deleted row is gone.
    expect(loads, greaterThan(1));
    expect(
      find.byKey(const ValueKey('snapshot-20260501-120000-000000000')),
      findsNothing,
    );
    expect(find.text('Snapshot deleted.'), findsOneWidget);
  });

  testWidgets('cancelling Delete keeps the snapshot and touches nothing', (
    tester,
  ) async {
    final newest = snapshot('20260501-120000-000000000');
    final backupService = MockBackupService();
    when(() => backupService.deleteSnapshot(any()))
        .thenAnswer((_) async => true);

    await pumpCard(
      tester,
      backupService: backupService,
      archiveService: MockAppDataArchiveService(),
      snapshots: snapshotsOf([newest]),
    );

    await tester.tap(
      find.byKey(const ValueKey('snapshot-delete-20260501-120000-000000000')),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    verifyNever(() => backupService.deleteSnapshot(any()));
    expect(find.text('Snapshot deleted.'), findsNothing);
    expect(
      find.byKey(const ValueKey('snapshot-20260501-120000-000000000')),
      findsOneWidget,
    );
  });

  testWidgets('a failing delete surfaces the error', (tester) async {
    final newest = snapshot('20260501-120000-000000000');
    final backupService = MockBackupService();
    when(() => backupService.deleteSnapshot(any()))
        .thenThrow(const FileSystemException('permission denied'));

    await pumpCard(
      tester,
      backupService: backupService,
      archiveService: MockAppDataArchiveService(),
      snapshots: snapshotsOf([newest]),
    );

    await tester.tap(
      find.byKey(const ValueKey('snapshot-delete-20260501-120000-000000000')),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    verify(() => backupService.deleteSnapshot(newest)).called(1);
    expect(find.textContaining('Delete failed:'), findsOneWidget);
    // The list still shows the snapshot because nothing was removed.
    expect(
      find.byKey(const ValueKey('snapshot-20260501-120000-000000000')),
      findsOneWidget,
    );
  });

  /// Reads the live settings state the card writes through.
  AppSettings currentSettings(WidgetTester tester) {
    final container = ProviderScope.containerOf(
      tester.element(find.byType(BackupSettingsCard)),
    );
    return container.read(settingsControllerProvider);
  }

  MockDirectoryPicker folderPicker({String? result}) {
    final picker = MockDirectoryPicker();
    when(
      () => picker.pickDirectory(
        dialogTitle: any(named: 'dialogTitle'),
        initialDirectory: any(named: 'initialDirectory'),
      ),
    ).thenAnswer((_) async => result);
    return picker;
  }

  testWidgets('desktop renders the backup folder controls', (tester) async {
    await pumpCard(
      tester,
      backupService: MockBackupService(),
      archiveService: MockAppDataArchiveService(),
      snapshots: snapshotsOf(const []),
      layoutMode: AppLayoutMode.desktop,
      picker: folderPicker(),
      initial: const AppSettings(customBackupDir: '/home/me/backups'),
    );

    expect(find.text('Backup folder'), findsOneWidget);
    expect(find.text('/home/me/backups'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('settings-backup-choose-folder')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('settings-backup-reset-folder')),
      findsOneWidget,
    );
  });

  testWidgets('mobile keeps the backup folder controls hidden', (tester) async {
    await pumpCard(
      tester,
      backupService: MockBackupService(),
      archiveService: MockAppDataArchiveService(),
      snapshots: snapshotsOf(const []),
    );

    expect(find.text('Backup folder'), findsNothing);
    expect(
      find.byKey(const ValueKey('settings-backup-choose-folder')),
      findsNothing,
    );
  });

  testWidgets(
    'Choose folder stores the picked directory and drops the banner',
    (tester) async {
      final picker = folderPicker(result: '/home/me/budget-snapshots');

      await pumpCard(
        tester,
        backupService: MockBackupService(),
        archiveService: MockAppDataArchiveService(),
        snapshots: snapshotsOf(const []),
        layoutMode: AppLayoutMode.desktop,
        picker: picker,
      );

      expect(
        find.text('Not chosen yet (will ask when backing up)'),
        findsOneWidget,
      );

      await tester.tap(
        find.byKey(const ValueKey('settings-backup-choose-folder')),
      );
      await tester.pumpAndSettle();

      verify(
        () => picker.pickDirectory(
          dialogTitle: 'Choose backup folder',
          initialDirectory: null,
        ),
      ).called(1);
      expect(
        currentSettings(tester).customBackupDir,
        '/home/me/budget-snapshots',
      );
      expect(find.text('/home/me/budget-snapshots'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('settings-backup-reset-folder')),
        findsOneWidget,
      );
    },
  );

  testWidgets('Reset clears the custom folder back to the default', (
    tester,
  ) async {
    await pumpCard(
      tester,
      backupService: MockBackupService(),
      archiveService: MockAppDataArchiveService(),
      snapshots: snapshotsOf(const []),
      layoutMode: AppLayoutMode.desktop,
      picker: folderPicker(),
      initial: const AppSettings(customBackupDir: '/home/me/backups'),
    );

    await tester.tap(
      find.byKey(const ValueKey('settings-backup-reset-folder')),
    );
    await tester.pumpAndSettle();

    expect(currentSettings(tester).customBackupDir, isNull);
    expect(
      find.text('Not chosen yet (will ask when backing up)'),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('settings-backup-reset-folder')),
      findsNothing,
    );
  });

  testWidgets(
    'desktop Snapshot now cancels when the folder prompt is dismissed',
    (tester) async {
      final backupService = MockBackupService();
      await pumpCard(
        tester,
        backupService: backupService,
        archiveService: MockAppDataArchiveService(),
        snapshots: snapshotsOf(const []),
        layoutMode: AppLayoutMode.desktop,
        picker: folderPicker(),
      );

      await tester.tap(find.byKey(const ValueKey('settings-snapshot-now')));
      await tester.pumpAndSettle();

      expect(find.text('Backup cancelled.'), findsOneWidget);
      verifyNever(
        () => backupService.createSnapshot(
          strategy: any(named: 'strategy'),
          maxCount: any(named: 'maxCount'),
        ),
      );
      expect(currentSettings(tester).customBackupDir, isNull);
    },
  );

  testWidgets(
    'desktop Snapshot now remembers the picked folder and snapshots',
    (tester) async {
      final picker = folderPicker(result: '/home/me/first-run-backups');
      final backupService = MockBackupService();
      when(
        () => backupService.createSnapshot(
          strategy: any(named: 'strategy'),
          maxCount: any(named: 'maxCount'),
        ),
      ).thenAnswer((_) async => snapshot('20260502-080000-000000000'));

      await pumpCard(
        tester,
        backupService: backupService,
        archiveService: MockAppDataArchiveService(),
        snapshots: snapshotsOf(const []),
        layoutMode: AppLayoutMode.desktop,
        picker: picker,
      );

      await tester.tap(find.byKey(const ValueKey('settings-snapshot-now')));
      await tester.pumpAndSettle();

      verify(
        () => picker.pickDirectory(
          dialogTitle: 'Choose backup folder',
          initialDirectory: null,
        ),
      ).called(1);
      expect(
        currentSettings(tester).customBackupDir,
        '/home/me/first-run-backups',
      );
      verify(
        () => backupService.createSnapshot(
          strategy: BackupStrategy.timestamped,
          maxCount: defaultBackupCount,
        ),
      ).called(1);
      expect(find.text('Snapshot created.'), findsOneWidget);
    },
  );

  testWidgets('desktop Snapshot now skips the prompt when a folder is set', (
    tester,
  ) async {
    final picker = folderPicker(result: '/should/not/be/used');
    final backupService = MockBackupService();
    when(
      () => backupService.createSnapshot(
        strategy: any(named: 'strategy'),
        maxCount: any(named: 'maxCount'),
      ),
    ).thenAnswer((_) async => snapshot('20260502-080000-000000000'));

    await pumpCard(
      tester,
      backupService: backupService,
      archiveService: MockAppDataArchiveService(),
      snapshots: snapshotsOf(const []),
      layoutMode: AppLayoutMode.desktop,
      picker: picker,
      initial: const AppSettings(customBackupDir: '/home/me/backups'),
    );

    await tester.tap(find.byKey(const ValueKey('settings-snapshot-now')));
    await tester.pumpAndSettle();

    verifyNever(
      () => picker.pickDirectory(
        dialogTitle: any(named: 'dialogTitle'),
        initialDirectory: any(named: 'initialDirectory'),
      ),
    );
    verify(
      () => backupService.createSnapshot(
        strategy: any(named: 'strategy'),
        maxCount: any(named: 'maxCount'),
      ),
    ).called(1);
  });
}
