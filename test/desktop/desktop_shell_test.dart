import 'package:budgetious/app/desktop_shell.dart';
import 'package:budgetious/app/desktop_sidebar_state.dart';
import 'package:budgetious/app/home_screen.dart';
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

/// Pumps the desktop shell with every sync target disconnected unless
/// [googleDriveConnected] / [dropboxConnected] / [localFolderConnected] say
/// otherwise.
///
/// The window defaults to 1280x800 with an explicit *expanded* sidebar choice
/// so these cases keep exercising the full-width rail; pass [collapsedChoice]
/// as `null` to leave the sidebar following the window width instead.
///
/// [textDirection] and [textScale] override the ambient directionality and text
/// scaler so mirrored and large-text layouts can be exercised.
Future<void> _pumpShell(
  WidgetTester tester, {
  bool googleDriveConnected = false,
  bool dropboxConnected = false,
  bool localFolderConnected = false,
  AppLayoutMode layoutMode = AppLayoutMode.desktop,
  ThemeData? theme,
  Size size = const Size(1280, 800),
  bool? collapsedChoice = false,
  TextDirection textDirection = TextDirection.ltr,
  double textScale = 1,
}) async {
  SharedPreferences.setMockInitialValues(
    collapsedChoice == null
        ? <String, Object>{}
        : <String, Object>{kSidebarCollapsedPreferenceKey: collapsedChoice},
  );
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appLayoutModeProvider.overrideWithValue(layoutMode),
        cloudConnectionProvider(CloudProvider.googleDrive)
            .overrideWith((ref) async => googleDriveConnected),
        cloudConnectionProvider(CloudProvider.dropbox)
            .overrideWith((ref) async => dropboxConnected),
        cloudConnectionProvider(CloudProvider.localFolder)
            .overrideWith((ref) async => localFolderConnected),
        syncControllerProvider.overrideWith(_FakeSyncController.new),
      ],
      child: MaterialApp.router(
        theme: theme ?? AppTheme.light,
        routerConfig: _testRouter(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
          ),
          child: Directionality(
            textDirection: textDirection,
            child: child!,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// A sync controller that never touches the network.
class _FakeSyncController extends SyncController {
  static int syncNowCalls = 0;

  @override
  SyncState build() => const SyncState();

  @override
  Future<void> syncNow() async {
    syncNowCalls++;
  }

  @override
  Future<void> syncOnStartup() async {}
}

/// The highlight surface of the navigation item at [index].
Material _navSurface(WidgetTester tester, int index) {
  return tester.widget<Material>(find.byKey(ValueKey('desktop-nav-$index')));
}

void main() {
  testWidgets('shell lays out at the 840x560 minimum window size', (
    tester,
  ) async {
    // The rail would auto-collapse at this width; the explicit expanded choice
    // below keeps this case about the minimum-size layout of the full rail.
    await _pumpShell(tester, size: const Size(840, 560));

    expect(tester.takeException(), isNull);
    expect(
      find.byKey(const ValueKey('desktop-sync-status-pill')),
      findsOneWidget,
    );
    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('body /'), findsOneWidget);
  });

  testWidgets('sidebar shows the wordmark, sync pill and nav rail', (
    tester,
  ) async {
    await _pumpShell(tester);

    expect(
      find.byKey(const ValueKey('desktop-brand-wordmark')),
      findsOneWidget,
    );
    expect(find.text('budgetious'), findsOneWidget);

    final pill = find.byKey(const ValueKey('desktop-sync-status-pill'));
    expect(pill, findsOneWidget);
    expect(
      find.descendant(of: pill, matching: find.text('Local CSV')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: pill, matching: find.text('Offline · Local storage')),
      findsOneWidget,
    );

    for (final label in [
      'Home',
      'Budgets',
      'Expenses',
      'Savings',
      'Settings',
    ]) {
      expect(find.text(label), findsOneWidget);
    }
  });

  testWidgets('sync pill follows the connected provider and sync status', (
    tester,
  ) async {
    await _pumpShell(tester, googleDriveConnected: true);

    final pill = find.byKey(const ValueKey('desktop-sync-status-pill'));
    expect(
      find.descendant(of: pill, matching: find.text('Google Drive')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: pill, matching: find.text('Ready to sync')),
      findsOneWidget,
    );
  });

  testWidgets('sync pill labels a local folder target as Local Folder', (
    tester,
  ) async {
    await _pumpShell(tester, localFolderConnected: true);

    final pill = find.byKey(const ValueKey('desktop-sync-status-pill'));
    expect(
      find.descendant(of: pill, matching: find.text('Local Folder')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: pill, matching: find.text('Ready to sync')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: pill,
        matching: find.byIcon(Icons.folder_copy_outlined),
      ),
      findsOneWidget,
    );
  });

  testWidgets('both themes register the desktop surface tokens', (
    tester,
  ) async {
    const light = DesktopSurfaceTokens.light;
    expect(AppTheme.light.extension<DesktopSurfaceTokens>(), light);
    expect(
      AppTheme.dark.extension<DesktopSurfaceTokens>(),
      DesktopSurfaceTokens.dark,
    );
    expect(light.canvasBackground, const Color(0xFFF3F6F3));
    expect(DesktopSurfaceTokens.dark.canvasBackground, const Color(0xFF101210));
    expect(light.navHoverBackground, const Color(0x1412341F));

    // `lerp` and `copyWith` back animated theme transitions.
    final mid = light.lerp(DesktopSurfaceTokens.dark, 0.5);
    expect(mid.canvasBackground, isNot(light.canvasBackground));
    expect(
      mid.canvasBackground,
      isNot(DesktopSurfaceTokens.dark.canvasBackground),
    );
    expect(
      light
          .copyWith(sidebarBackground: const Color(0xFF000000))
          .sidebarBackground,
      const Color(0xFF000000),
    );
    expect(light.copyWith().sidebarBackground, light.sidebarBackground);
  });

  testWidgets('canvas and status pill use the desktop tokens', (tester) async {
    await _pumpShell(tester);

    const tokens = DesktopSurfaceTokens.light;
    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
    expect(scaffold.backgroundColor, tokens.canvasBackground);

    final pill = tester.widget<Material>(
      find.byKey(const ValueKey('desktop-sync-status-pill')),
    );
    expect(pill.color, tokens.statusPillBackground);
    // Directional radii so the pill's stadium rounds toward the text side.
    expect(
      pill.borderRadius,
      const BorderRadiusDirectional.horizontal(end: Radius.circular(999)),
    );

    final sidebar = tester.widget<Material>(
      find
          .descendant(
            of: find.byType(DesktopSidebar),
            matching: find.byType(Material),
          )
          .first,
    );
    expect(sidebar.color, tokens.sidebarBackground);
    expect(
      sidebar.borderRadius,
      const BorderRadiusDirectional.horizontal(end: Radius.circular(16)),
    );
  });

  testWidgets('unconnected pill opens the cloud sync settings', (tester) async {
    await _pumpShell(tester);

    await tester.tap(find.byKey(const ValueKey('desktop-sync-status-pill')));
    await tester.pumpAndSettle();

    expect(find.text('body /settings'), findsOneWidget);
    expect(_FakeSyncController.syncNowCalls, 0);
  });

  testWidgets('connected pill triggers a sync', (tester) async {
    _FakeSyncController.syncNowCalls = 0;
    addTearDown(() => _FakeSyncController.syncNowCalls = 0);
    await _pumpShell(tester, googleDriveConnected: true);

    await tester.tap(find.byKey(const ValueKey('desktop-sync-status-pill')));
    await tester.pumpAndSettle();

    expect(_FakeSyncController.syncNowCalls, 1);
    expect(find.text('body /'), findsOneWidget);
  });

  testWidgets('active nav item is a flush-left stadium highlight', (
    tester,
  ) async {
    await _pumpShell(tester);

    const tokens = DesktopSurfaceTokens.light;
    final active = _navSurface(tester, 0);
    expect(active.color, tokens.navActiveBackground);
    expect(
      active.borderRadius,
      const BorderRadiusDirectional.horizontal(end: Radius.circular(28)),
    );

    // Flush-left: the highlight starts at the sidebar's left edge, not inset.
    expect(
      tester.getTopLeft(find.byKey(const ValueKey('desktop-nav-0'))).dx,
      0,
    );

    // Inactive rows are transparent and sit inside the same geometry.
    expect(_navSurface(tester, 1).color, Colors.transparent);

    final activeLabel = tester.widget<Text>(find.text('Home'));
    expect(activeLabel.style?.color, tokens.navActiveForeground);
    expect(activeLabel.style?.fontWeight, FontWeight.w600);
    expect(find.byIcon(Icons.home), findsOneWidget);
    expect(find.byIcon(Icons.account_balance_wallet_outlined), findsOneWidget);
  });

  testWidgets('Settings is pinned below the daily tabs', (tester) async {
    await _pumpShell(tester);

    final settings = tester.getTopLeft(find.text('Settings')).dy;
    final savings = tester.getTopLeft(find.text('Savings')).dy;
    expect(settings, greaterThan(savings));
    // Pinned near the bottom of the sidebar rather than right under Savings.
    expect(
      settings,
      greaterThan(tester.getSize(find.byType(DesktopSidebar)).height / 2),
    );
  });

  testWidgets('tapping a nav item switches the branch', (tester) async {
    await _pumpShell(tester);
    expect(find.text('body /'), findsOneWidget);

    await tester.tap(find.text('Budgets'));
    await tester.pumpAndSettle();
    expect(find.text('body /budgets'), findsOneWidget);
    expect(
      _navSurface(tester, 1).color,
      DesktopSurfaceTokens.light.navActiveBackground,
    );
    expect(_navSurface(tester, 0).color, Colors.transparent);
  });

  testWidgets('Ctrl+2 navigates to Budgets and Ctrl+, to Settings', (
    tester,
  ) async {
    await _pumpShell(tester);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.control);
    await tester.sendKeyEvent(LogicalKeyboardKey.digit2);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.control);
    await tester.pumpAndSettle();
    expect(find.text('body /budgets'), findsOneWidget);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.control);
    await tester.sendKeyEvent(LogicalKeyboardKey.comma);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.control);
    await tester.pumpAndSettle();
    expect(find.text('body /settings'), findsOneWidget);
  });

  testWidgets('lays out right-to-left with directional surfaces', (
    tester,
  ) async {
    await _pumpShell(tester, textDirection: TextDirection.rtl);

    // The rail mirrors instead of overflowing: every label still renders and
    // no RenderFlex asserts.
    expect(tester.takeException(), isNull);
    for (final label in [
      'Home',
      'Budgets',
      'Expenses',
      'Savings',
      'Settings'
    ]) {
      expect(find.text(label), findsOneWidget);
    }

    // Stadium highlight and status pill round toward the end (left) edge once
    // mirrored, which only directional radii can express.
    final nav = _navSurface(tester, 0);
    final navRadius = (nav.borderRadius! as BorderRadiusDirectional)
        .resolve(TextDirection.rtl);
    expect(navRadius.topLeft, const Radius.circular(28));
    expect(navRadius.topRight, Radius.zero);

    final pill = tester.widget<Material>(
      find.byKey(const ValueKey('desktop-sync-status-pill')),
    );
    final pillRadius = (pill.borderRadius! as BorderRadiusDirectional)
        .resolve(TextDirection.rtl);
    expect(pillRadius.topLeft, const Radius.circular(999));
    expect(pillRadius.topRight, Radius.zero);

    // The row inset follows the direction too, so the highlight reaches the
    // rail's trailing edge rather than keeping a stale right-hand gap.
    final sidebarRect = tester.getRect(find.byType(DesktopSidebar));
    final navRect = tester.getRect(find.byKey(const ValueKey('desktop-nav-0')));
    expect(navRect.right, moreOrLessEquals(sidebarRect.right, epsilon: 0.5));
    expect(navRect.left, greaterThan(sidebarRect.left));
  });

  testWidgets('expanded sync pill exposes its full label as a tooltip', (
    tester,
  ) async {
    await _pumpShell(tester, googleDriveConnected: true);

    // The pill ellipsizes in the 240px rail, so the tooltip carries the text.
    expect(
      find.byTooltip('Google Drive — Ready to sync'),
      findsOneWidget,
    );
  });

  testWidgets('nav items grow with the text scale instead of clipping', (
    tester,
  ) async {
    await _pumpShell(tester, textScale: 2);

    expect(tester.takeException(), isNull);

    // A fixed 48px row clipped 200% text; the minimum height lets it grow.
    final rowHeight =
        tester.getRect(find.byKey(const ValueKey('desktop-nav-0'))).height;
    expect(rowHeight, greaterThan(48));
    expect(find.text('Home'), findsOneWidget);
  });

  testWidgets('AdaptiveAppShell renders the mobile shell on mobile', (
    tester,
  ) async {
    await _pumpShell(tester, layoutMode: AppLayoutMode.mobile);

    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.byType(DesktopShell), findsNothing);
    expect(find.byType(DesktopSidebar), findsNothing);
    expect(find.text('body /'), findsOneWidget);
  });

  testWidgets('AdaptiveAppShell renders DesktopShell on desktop', (
    tester,
  ) async {
    await _pumpShell(tester);

    expect(find.byType(DesktopShell), findsOneWidget);
    expect(find.byType(DesktopSidebar), findsOneWidget);
    expect(find.byType(HomeScreen), findsNothing);
  });

  group('zoom shortcuts', () {
    late ProviderContainer container;

    Future<void> pumpWithContainer(WidgetTester tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        kSidebarCollapsedPreferenceKey: false,
      });
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      container = ProviderContainer(
        overrides: [
          appLayoutModeProvider.overrideWithValue(AppLayoutMode.desktop),
          cloudConnectionProvider(CloudProvider.googleDrive)
              .overrideWith((ref) async => false),
          cloudConnectionProvider(CloudProvider.dropbox)
              .overrideWith((ref) async => false),
          cloudConnectionProvider(CloudProvider.localFolder)
              .overrideWith((ref) async => false),
          settingsRepositoryProvider.overrideWithValue(SettingsRepository()),
          syncControllerProvider.overrideWith(_FakeSyncController.new),
        ],
      );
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

    testWidgets('Ctrl+= zooms in and Ctrl+- zooms back out', (tester) async {
      await pumpWithContainer(tester);
      expect(uiScale(), defaultUiScale);

      await pressWithControl(tester, LogicalKeyboardKey.equal);
      expect(uiScale(), greaterThan(defaultUiScale));

      final zoomedIn = uiScale();
      await pressWithControl(tester, LogicalKeyboardKey.minus);
      expect(uiScale(), lessThan(zoomedIn));
    });

    testWidgets('Ctrl+0 resets the zoom to the neutral scale', (tester) async {
      await pumpWithContainer(tester);

      await pressWithControl(tester, LogicalKeyboardKey.equal);
      await pressWithControl(tester, LogicalKeyboardKey.equal);
      expect(uiScale(), isNot(defaultUiScale));

      await pressWithControl(tester, LogicalKeyboardKey.digit0);
      expect(uiScale(), defaultUiScale);
    });
  });
}
