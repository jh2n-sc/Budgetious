import 'package:budgetious/app/theme.dart';
import 'package:budgetious/core/domain/category.dart';
import 'package:budgetious/features/expenses/presentation/providers.dart';
import 'package:budgetious/features/settings/data/settings_repository.dart';
import 'package:budgetious/features/settings/domain/app_settings.dart';
import 'package:budgetious/features/settings/presentation/providers.dart';
import 'package:budgetious/features/settings/data/backup_service.dart';
import 'package:budgetious/features/settings/presentation/settings_screen.dart';
import 'package:budgetious/features/sync/presentation/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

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
  Future<_FakeSettingsRepository> pumpSettings(
    WidgetTester tester, {
    AppSettings initial = const AppSettings(),
  }) async {
    final repository = _FakeSettingsRepository(initial);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          settingsRepositoryProvider.overrideWithValue(repository),
          expenseCategoriesProvider.overrideWith((ref) => const <Category>[]),
          // No `path_provider` in tests: keep the snapshot list resolved and
          // deterministic instead of hitting the platform channel.
          backupSnapshotsProvider.overrideWith((ref) => <BackupSnapshot>[]),
        ],
        child: MaterialApp(theme: AppTheme.light, home: const SettingsScreen()),
      ),
    );
    await tester.pumpAndSettle();
    return repository;
  }

  testWidgets('shows the stored currency and theme mode', (tester) async {
    await pumpSettings(
      tester,
      initial: const AppSettings(
        currencyCode: 'PHP',
        themeMode: ThemeMode.dark,
      ),
    );

    expect(find.textContaining('PHP'), findsWidgets);
    final selector = tester.widget<SegmentedButton<ThemeMode>>(
      find.byKey(const ValueKey('settings-theme-selector')),
    );
    expect(selector.selected, {ThemeMode.dark});
  });

  testWidgets('changing the currency persists the choice', (tester) async {
    final repository = await pumpSettings(tester);

    await tester.tap(find.byKey(const ValueKey('settings-currency-dropdown')));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('JPY').last);
    await tester.pumpAndSettle();

    expect(repository.stored.currencyCode, 'JPY');
    expect(find.textContaining('JPY'), findsWidgets);
  });

  testWidgets('changing the theme mode persists the choice', (tester) async {
    final repository = await pumpSettings(tester);

    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();

    expect(repository.stored.themeMode, ThemeMode.dark);
    final selector = tester.widget<SegmentedButton<ThemeMode>>(
      find.byKey(const ValueKey('settings-theme-selector')),
    );
    expect(selector.selected, {ThemeMode.dark});
  });
}
