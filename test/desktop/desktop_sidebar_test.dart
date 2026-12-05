import 'package:budgetious/app/desktop_shell.dart';
import 'package:budgetious/app/desktop_sidebar_state.dart';
import 'package:budgetious/app/router.dart';
import 'package:budgetious/app/theme.dart';
import 'package:budgetious/core/platform/app_layout_mode.dart';
import 'package:budgetious/features/settings/data/settings_repository.dart';
import 'package:budgetious/features/settings/domain/app_settings.dart';
import 'package:budgetious/features/settings/presentation/providers.dart';
import 'package:budgetious/features/sync/domain/cloud_provider.dart';
import 'package:budgetious/features/sync/presentation/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _paths = <String>['/', '/budgets', '/expenses', '/savings', '/settings'];

const _navLabels = <String>[
  'Home',
  'Budgets',
  'Expenses',
  'Savings',
  'Settings',
];

const _toggleKey = ValueKey('desktop-sidebar-toggle');

GoRouter _testRouter() {
  return GoRouter(
    initialLocation: '/',
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            AdaptiveAppShell(navigationShell: navigationShell),
        branches: [
          for (final path in _paths)
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: path,
                  builder: (context, state) =>
                      Scaffold(body: Text('body $path')),
                ),
              ],
            ),
        ],
      ),
    ],
  );
}

/// A sync controller that never touches the network.
class _FakeSyncController extends SyncController {
  @override
  SyncState build() => const SyncState();

  @override
  Future<void> syncNow() async {}

  @override
  Future<void> syncOnStartup() async {}
}

List<Override> _overrides({bool localFolderConnected = false}) {
  return [
    appLayoutModeProvider.overrideWithValue(AppLayoutMode.desktop),
    cloudConnectionProvider(CloudProvider.googleDrive)
        .overrideWith((ref) async => false),
    cloudConnectionProvider(CloudProvider.dropbox)
        .overrideWith((ref) async => false),
    cloudConnectionProvider(CloudProvider.localFolder)
        .overrideWith((ref) async => localFolderConnected),
    settingsRepositoryProvider.overrideWithValue(SettingsRepository()),
    syncControllerProvider.overrideWith(_FakeSyncController.new),
  ];
}

Widget _app({bool localFolderConnected = false}) {
  return ProviderScope(
    overrides: _overrides(localFolderConnected: localFolderConnected),
    child: MaterialApp.router(
      theme: AppTheme.light,
      routerConfig: _testRouter(),
    ),
  );
}

/// Pumps the desktop shell in a *fresh* [ProviderScope] at [size].
///
/// Callers seed `SharedPreferences` themselves with
/// `SharedPreferences.setMockInitialValues`.
Future<void> _pumpShell(
  WidgetTester tester, {
  Size size = const Size(1280, 800),
  bool localFolderConnected = false,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    _app(localFolderConnected: localFolderConnected),
  );
  await tester.pumpAndSettle();
}

double _sidebarWidth(WidgetTester tester) =>
    tester.getSize(find.byType(DesktopSidebar)).width;

/// The nearest labelled [Semantics] ancestor of the nav item at [index].
Semantics _navSemantics(WidgetTester tester, int index) {
  return tester
      .widgetList<Semantics>(
        find.ancestor(
          of: find.byKey(ValueKey('desktop-nav-$index')),
          matching: find.byType(Semantics),
        ),
      )
      .where((semantics) => semantics.properties.label != null)
      .first;
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets('expands by default at 1280x800', (tester) async {
    await _pumpShell(tester);

    expect(_sidebarWidth(tester), kSidebarExpandedWidth);
    expect(
        find.byKey(const ValueKey('desktop-brand-wordmark')), findsOneWidget);
    for (final label in _navLabels) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.byTooltip('Collapse sidebar'), findsOneWidget);
    expect(find.byTooltip('Expand sidebar'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the hamburger collapses to icons only and expands again', (
    tester,
  ) async {
    await _pumpShell(tester);

    await tester.tap(find.byKey(_toggleKey));
    await tester.pumpAndSettle();

    expect(_sidebarWidth(tester), kSidebarCollapsedWidth);
    expect(find.byKey(const ValueKey('desktop-brand-wordmark')), findsNothing);
    for (final label in _navLabels) {
      // No labels render, only tooltips and semantics carry the text.
      expect(find.text(label), findsNothing);
      expect(find.byTooltip(label), findsOneWidget);
    }

    // The status pill keeps its key, colors and tap target, icon only.
    final pill = tester.widget<Material>(
      find.byKey(const ValueKey('desktop-sync-status-pill')),
    );
    expect(pill.color, DesktopSurfaceTokens.light.statusPillBackground);
    expect(
      find.byTooltip('Local CSV · Offline · Local storage'),
      findsOneWidget,
    );

    // The selected item keeps the filled icon and semantics.
    expect(find.byIcon(Icons.home), findsOneWidget);
    final semantics = _navSemantics(tester, 0);
    expect(semantics.properties.label, 'Home');
    expect(semantics.properties.selected, isTrue);
    expect(semantics.properties.button, isTrue);

    expect(find.byTooltip('Expand sidebar'), findsOneWidget);

    await tester.tap(find.byKey(_toggleKey));
    await tester.pumpAndSettle();

    expect(_sidebarWidth(tester), kSidebarExpandedWidth);
    for (final label in _navLabels) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.byTooltip('Collapse sidebar'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('auto-collapses at 840x560 without a stored choice', (
    tester,
  ) async {
    await _pumpShell(tester, size: const Size(840, 560));

    expect(_sidebarWidth(tester), kSidebarCollapsedWidth);
    expect(find.text('Home'), findsNothing);
    expect(find.byTooltip('Home'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('an explicit expanded choice survives a narrow window', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      kSidebarCollapsedPreferenceKey: false,
    });

    await _pumpShell(tester, size: const Size(840, 560));

    expect(_sidebarWidth(tester), kSidebarExpandedWidth);
    expect(find.text('Home'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the choice is persisted and restored by a new ProviderScope', (
    tester,
  ) async {
    await _pumpShell(tester);

    await tester.tap(find.byKey(_toggleKey));
    await tester.pumpAndSettle();

    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getBool(kSidebarCollapsedPreferenceKey), isTrue);

    // A brand new provider scope restores the stored choice.
    await _pumpShell(tester);

    expect(_sidebarWidth(tester), kSidebarCollapsedWidth);
    expect(find.text('Home'), findsNothing);
  });

  testWidgets('Ctrl+B toggles the sidebar', (tester) async {
    await _pumpShell(tester);
    expect(_sidebarWidth(tester), kSidebarExpandedWidth);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.control);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyB);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.control);
    await tester.pumpAndSettle();

    expect(_sidebarWidth(tester), kSidebarCollapsedWidth);
    expect(find.text('Home'), findsNothing);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.control);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyB);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.control);
    await tester.pumpAndSettle();

    expect(_sidebarWidth(tester), kSidebarExpandedWidth);
    expect(find.text('Home'), findsOneWidget);
  });

  testWidgets('navigation still works while collapsed', (tester) async {
    await _pumpShell(tester);
    expect(find.text('body /'), findsOneWidget);

    await tester.tap(find.byKey(_toggleKey));
    await tester.pumpAndSettle();
    expect(_sidebarWidth(tester), kSidebarCollapsedWidth);

    await tester.tap(find.byKey(const ValueKey('desktop-nav-1')));
    await tester.pumpAndSettle();

    expect(find.text('body /budgets'), findsOneWidget);
    expect(
      tester
          .widget<Material>(find.byKey(const ValueKey('desktop-nav-1')))
          .color,
      DesktopSurfaceTokens.light.navActiveBackground,
    );
    expect(
      tester
          .widget<Material>(find.byKey(const ValueKey('desktop-nav-0')))
          .color,
      Colors.transparent,
    );

    // The collapsed pill still opens the sync settings when unconnected.
    await tester.tap(find.byKey(const ValueKey('desktop-sync-status-pill')));
    await tester.pumpAndSettle();
    expect(find.text('body /settings'), findsOneWidget);
  });

  testWidgets('neither state overflows at 840x560', (tester) async {
    await _pumpShell(tester, size: const Size(840, 560));
    expect(_sidebarWidth(tester), kSidebarCollapsedWidth);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(_toggleKey));
    await tester.pumpAndSettle();
    expect(_sidebarWidth(tester), kSidebarExpandedWidth);
    expect(find.text('Settings'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Mid-animation frames must not overflow either.
    await tester.tap(find.byKey(_toggleKey));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 90));
    expect(tester.takeException(), isNull);
    await tester.pumpAndSettle();
    expect(_sidebarWidth(tester), kSidebarCollapsedWidth);
    expect(tester.takeException(), isNull);
  });

  testWidgets('collapsed pill reports a connected local folder', (
    tester,
  ) async {
    await _pumpShell(tester, localFolderConnected: true);

    await tester.tap(find.byKey(_toggleKey));
    await tester.pumpAndSettle();

    expect(_sidebarWidth(tester), kSidebarCollapsedWidth);
    expect(find.byTooltip('Local Folder · Ready to sync'), findsOneWidget);
    expect(find.byIcon(Icons.folder_copy_outlined), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  group('zoom shortcuts', () {
    late ProviderContainer container;

    Future<void> pumpWithContainer(WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      container = ProviderContainer(overrides: _overrides());
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(
            theme: AppTheme.light,
            routerConfig: _testRouter(),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> pressWithControl(
      WidgetTester tester,
      LogicalKeyboardKey key,
    ) async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.control);
      await tester.sendKeyEvent(key);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.control);
      await tester.pumpAndSettle();
    }

    double uiScale() => container.read(settingsControllerProvider).uiScale;

    testWidgets('Ctrl+= and Ctrl+- step the uiScale up and down', (
      tester,
    ) async {
      await pumpWithContainer(tester);
      expect(uiScale(), defaultUiScale);

      await pressWithControl(tester, LogicalKeyboardKey.equal);
      final zoomedIn = uiScale();
      expect(zoomedIn, greaterThan(defaultUiScale));

      await pressWithControl(tester, LogicalKeyboardKey.minus);
      expect(uiScale(), lessThan(zoomedIn));
    });

    testWidgets('Ctrl+0 restores the neutral uiScale', (tester) async {
      await pumpWithContainer(tester);
      await pressWithControl(tester, LogicalKeyboardKey.minus);
      expect(uiScale(), isNot(defaultUiScale));

      await pressWithControl(tester, LogicalKeyboardKey.digit0);
      expect(uiScale(), defaultUiScale);
    });
  });

  testWidgets('resolveSidebarCollapsed prefers the user choice', (
    tester,
  ) async {
    expect(
        resolveSidebarCollapsed(userChoice: null, windowWidth: 1280), isFalse);
    expect(resolveSidebarCollapsed(userChoice: null, windowWidth: 840), isTrue);
    expect(
        resolveSidebarCollapsed(userChoice: false, windowWidth: 840), isFalse);
    expect(
        resolveSidebarCollapsed(userChoice: true, windowWidth: 1440), isTrue);
    expect(kSidebarExpandedWidth, 256);
    expect(kSidebarCollapsedWidth, 72);
  });
}
