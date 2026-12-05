import 'package:budgetious/app/theme.dart';
import 'package:budgetious/core/domain/category.dart';
import 'package:budgetious/core/platform/app_layout_mode.dart';
import 'package:budgetious/core/platform/desktop_window_service.dart';
import 'package:budgetious/core/widgets/desktop/desktop_page_header.dart';
import 'package:budgetious/features/expenses/data/category_repository.dart';
import 'package:budgetious/features/expenses/presentation/providers.dart';
import 'package:budgetious/features/settings/data/backup_service.dart';
import 'package:budgetious/features/settings/data/settings_repository.dart';
import 'package:budgetious/features/settings/domain/app_settings.dart';
import 'package:budgetious/features/settings/presentation/desktop_settings_screen.dart';
import 'package:budgetious/features/settings/presentation/providers.dart';
import 'package:budgetious/features/settings/presentation/settings_screen.dart';
import 'package:budgetious/features/settings/presentation/widgets/backup_settings_card.dart';
import 'package:budgetious/features/settings/presentation/widgets/budget_data_card.dart';
import 'package:budgetious/features/settings/presentation/widgets/category_editor_form.dart';
import 'package:budgetious/features/settings/presentation/widgets/category_manager_card.dart';
import 'package:budgetious/features/sync/domain/cloud_provider.dart';
import 'package:budgetious/features/sync/presentation/providers.dart';
import 'package:budgetious/features/sync/presentation/widgets/sync_section.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

/// In-memory settings store so the screen never touches the device.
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

/// Records the native window-preset calls instead of using the channel.
class _MockDesktopWindowService extends Mock implements DesktopWindowService {}

/// In-memory category store for the Categories tab.
class _FakeCategoryRepository implements CategoryRepository {
  final List<Category> categories = <Category>[];

  @override
  Future<List<Category>> fetchCategories() async => List.of(categories);

  @override
  Future<void> saveCategory(Category category) async {
    categories.add(category);
  }

  @override
  Future<void> deleteCategory(String id) async {
    categories.removeWhere((category) => category.id == id);
  }
}

/// A sync controller that never touches the network.
class _FakeSyncController extends SyncController {
  @override
  SyncState build() => const SyncState();

  @override
  Future<void> syncNow() async {}

  @override
  Future<void> syncOnStartup() async {}

  @override
  Future<void> connect(CloudProvider provider) async {}

  @override
  Future<void> disconnect(CloudProvider provider) async {}
}

void main() {
  late _FakeSettingsRepository settingsRepository;
  late _FakeCategoryRepository categoryRepository;
  late _MockDesktopWindowService windowService;

  setUpAll(() {
    registerFallbackValue(DesktopWindowSizePreset.auto);
  });

  Future<void> pumpDesktopSettings(
    WidgetTester tester, {
    AppSettings initial = const AppSettings(),
    Size size = const Size(1280, 800),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    settingsRepository = _FakeSettingsRepository(initial);
    categoryRepository = _FakeCategoryRepository();
    windowService = _MockDesktopWindowService();
    when(() => windowService.applyPreset(any())).thenAnswer((_) async {});

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appLayoutModeProvider.overrideWithValue(AppLayoutMode.desktop),
          settingsRepositoryProvider.overrideWithValue(settingsRepository),
          categoryRepositoryProvider.overrideWithValue(categoryRepository),
          expenseCategoriesProvider.overrideWith((ref) => const <Category>[]),
          // No `path_provider` in tests: keep the snapshot list deterministic
          // instead of hitting the platform channel.
          backupSnapshotsProvider.overrideWith((ref) => <BackupSnapshot>[]),
          cloudConnectionProvider(CloudProvider.googleDrive)
              .overrideWith((ref) async => false),
          cloudConnectionProvider(CloudProvider.dropbox)
              .overrideWith((ref) async => false),
          syncControllerProvider.overrideWith(_FakeSyncController.new),
          desktopWindowServiceProvider.overrideWithValue(windowService),
        ],
        child: MaterialApp(theme: AppTheme.light, home: const SettingsScreen()),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder tab(String name) => find.byKey(ValueKey('desktop-settings-tab-$name'));

  testWidgets('renders the desktop header and all four sub-navigation tabs', (
    tester,
  ) async {
    await pumpDesktopSettings(tester);

    // The route gate swaps the mobile stack for the desktop workspace.
    expect(find.byType(DesktopSettingsScreen), findsOneWidget);
    expect(find.byType(DesktopPageHeader), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);
    expect(
      find.text('Preferences, categories, cloud sync, and local CSV backups'),
      findsOneWidget,
    );

    // Settings never offers an Add expense CTA or a floating action button.
    expect(find.text('Add expense'), findsNothing);
    expect(
      find.byKey(const ValueKey('desktop-header-add-expense')),
      findsNothing,
    );
    expect(find.byType(FloatingActionButton), findsNothing);

    expect(tab('general'), findsOneWidget);
    expect(tab('categories'), findsOneWidget);
    expect(tab('sync'), findsOneWidget);
    expect(tab('backups'), findsOneWidget);

    // General is the default tab.
    expect(
      find.byKey(const ValueKey('settings-currency-dropdown')),
      findsOneWidget,
    );
  });

  testWidgets('general tab edits currency, theme mode and month start day', (
    tester,
  ) async {
    await pumpDesktopSettings(
      tester,
      initial: const AppSettings(currencyCode: 'USD'),
    );

    // Currency.
    await tester.tap(find.byKey(const ValueKey('settings-currency-dropdown')));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('JPY').last);
    await tester.pumpAndSettle();
    expect(settingsRepository.stored.currencyCode, 'JPY');

    // Appearance.
    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();
    expect(settingsRepository.stored.themeMode, ThemeMode.dark);
    final selector = tester.widget<SegmentedButton<ThemeMode>>(
      find.byKey(const ValueKey('settings-theme-selector')),
    );
    expect(selector.selected, {ThemeMode.dark});

    // Month start day. The popup lists all 31 days, so drive the same
    // callback its menu items use instead of scrolling the overlay.
    final dayDropdown = tester.widget<DropdownButton<int>>(
      find.byKey(const ValueKey('settings-month-start-day')),
    );
    dayDropdown.onChanged!(15);
    await tester.pumpAndSettle();
    expect(settingsRepository.stored.monthStartDay, 15);
    expect(find.text('15th'), findsOneWidget);
  });

  testWidgets('categories tab opens the editor in a centered dialog', (
    tester,
  ) async {
    await pumpDesktopSettings(tester);

    await tester.tap(tab('categories'));
    await tester.pumpAndSettle();
    expect(find.byType(CategoryManagerCard), findsOneWidget);

    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();

    expect(find.byType(CategoryEditorForm), findsOneWidget);
    expect(find.byType(Dialog), findsOneWidget);
    expect(find.byType(BottomSheet), findsNothing);

    final boxes = tester.widgetList<ConstrainedBox>(
      find.descendant(
        of: find.byType(Dialog),
        matching: find.byType(ConstrainedBox),
      ),
    );
    expect(boxes.any((box) => box.constraints.maxWidth == 480), isTrue);

    final screenWidth = tester.getSize(find.byType(MaterialApp)).width;
    expect(
      tester.getCenter(find.byType(Dialog)).dx,
      moreOrLessEquals(screenWidth / 2, epsilon: 1),
    );

    // The shared form still persists through the category controller.
    await tester.enterText(find.byType(TextField), 'Travel');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();

    expect(categoryRepository.categories.single.name, 'Travel');
    expect(find.byType(Dialog), findsNothing);
  });

  testWidgets('cloud sync tab renders the sync section', (tester) async {
    await pumpDesktopSettings(tester);

    await tester.tap(tab('sync'));
    await tester.pumpAndSettle();

    expect(find.byType(SyncSection), findsOneWidget);
    expect(find.text('Sync now'), findsOneWidget);
    expect(find.text('Google Drive'), findsOneWidget);
    expect(find.text('Dropbox'), findsOneWidget);
  });

  testWidgets('data and backups tab renders both data cards', (tester) async {
    await pumpDesktopSettings(tester);

    await tester.tap(tab('backups'));
    await tester.pumpAndSettle();

    expect(find.byType(BudgetDataCard), findsOneWidget);
    expect(find.byType(BackupSettingsCard), findsOneWidget);
    expect(find.text('Import ZIP'), findsOneWidget);
    expect(find.text('Export ZIP'), findsOneWidget);
    expect(find.text('Back up before sync'), findsOneWidget);
    expect(find.text('Snapshot now'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('shows icon + label tabs on a wide workspace', (tester) async {
    await pumpDesktopSettings(tester);

    for (final name in const [
      'General',
      'Categories',
      'Cloud Sync',
      'Data & Backups',
    ]) {
      expect(find.text(name), findsOneWidget, reason: name);
    }

    // Switching tabs still works with the labelled row.
    await tester.tap(tab('backups'));
    await tester.pumpAndSettle();
    expect(find.byType(BudgetDataCard), findsOneWidget);

    await tester.tap(tab('general'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('settings-currency-dropdown')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('collapses to icon-only tabs that fit a 584 wide workspace', (
    tester,
  ) async {
    await pumpDesktopSettings(tester, size: const Size(584, 800));

    // Icon-only: no tab label text, but each tab keeps its tooltip.
    for (final name in const [
      'General',
      'Categories',
      'Cloud Sync',
      'Data & Backups',
    ]) {
      expect(find.text(name), findsNothing, reason: name);
      expect(find.byTooltip(name), findsOneWidget, reason: name);
    }

    // Every tab is fully on screen — the row neither scrolls nor clips.
    final screenWidth = tester.getSize(find.byType(MaterialApp)).width;
    for (final name in const ['general', 'categories', 'sync', 'backups']) {
      final rect = tester.getRect(tab(name));
      expect(rect.left, greaterThanOrEqualTo(0), reason: name);
      expect(rect.right, lessThanOrEqualTo(screenWidth), reason: name);
    }
    expect(tester.takeException(), isNull);

    // Switching tabs works in icon-only mode too.
    await tester.tap(tab('categories'));
    await tester.pumpAndSettle();
    expect(find.byType(CategoryManagerCard), findsOneWidget);

    await tester.tap(tab('sync'));
    await tester.pumpAndSettle();
    expect(find.byType(SyncSection), findsOneWidget);

    await tester.tap(tab('general'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('settings-currency-dropdown')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('lays out at the 840x560 minimum window size', (tester) async {
    await pumpDesktopSettings(tester, size: const Size(840, 560));

    // Every tab must lay out without a RenderFlex overflow on the smallest
    // supported desktop window.
    for (final name in ['categories', 'sync', 'backups', 'general']) {
      await tester.tap(tab(name));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: name);
    }
  });

  testWidgets('general tab renders the display and accessibility card', (
    tester,
  ) async {
    await pumpDesktopSettings(tester);

    expect(find.text('Display & accessibility'), findsOneWidget);
    expect(
      find.textContaining('Scale text, icons and layout for comfort.'),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('settings-ui-scale-dropdown')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('settings-zoom-in')), findsOneWidget);
    expect(find.byKey(const ValueKey('settings-zoom-out')), findsOneWidget);
    // At the neutral scale there is nothing to reset.
    expect(find.byKey(const ValueKey('settings-zoom-reset')), findsNothing);
    expect(
      find.byKey(const ValueKey('settings-window-size-preset')),
      findsOneWidget,
    );
    expect(find.text('100% (Default)'), findsOneWidget);
    expect(find.text('Auto (Fit screen)'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('zoom controls write the ui scale and can be reset', (
    tester,
  ) async {
    await pumpDesktopSettings(tester);

    final zoomIn = find.byKey(const ValueKey('settings-zoom-in'));
    await tester.ensureVisible(zoomIn);
    await tester.tap(zoomIn);
    await tester.pumpAndSettle();

    expect(settingsRepository.stored.uiScale, 1.1);
    expect(find.byKey(const ValueKey('settings-zoom-reset')), findsOneWidget);

    final zoomOut = find.byKey(const ValueKey('settings-zoom-out'));
    await tester.ensureVisible(zoomOut);
    await tester.tap(zoomOut);
    await tester.pumpAndSettle();
    expect(settingsRepository.stored.uiScale, defaultUiScale);

    // The dropdown jumps straight to a listed scale.
    final scaleDropdown = tester.widget<DropdownButton<double>>(
      find.byKey(const ValueKey('settings-ui-scale-dropdown')),
    );
    scaleDropdown.onChanged!(1.25);
    await tester.pumpAndSettle();
    expect(settingsRepository.stored.uiScale, 1.25);

    final reset = find.byKey(const ValueKey('settings-zoom-reset'));
    await tester.ensureVisible(reset);
    await tester.tap(reset);
    await tester.pumpAndSettle();
    expect(settingsRepository.stored.uiScale, defaultUiScale);
    expect(tester.takeException(), isNull);
  });

  testWidgets('window size preset persists and applies natively', (
    tester,
  ) async {
    await pumpDesktopSettings(tester);

    final presetDropdown =
        tester.widget<DropdownButton<DesktopWindowSizePreset>>(
      find.byKey(const ValueKey('settings-window-size-preset')),
    );
    presetDropdown.onChanged!(DesktopWindowSizePreset.large);
    await tester.pumpAndSettle();

    expect(
      settingsRepository.stored.windowSizePreset,
      DesktopWindowSizePreset.large,
    );
    verify(() => windowService.applyPreset(DesktopWindowSizePreset.large))
        .called(1);
    expect(find.text('Large (1520 × 940)'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
