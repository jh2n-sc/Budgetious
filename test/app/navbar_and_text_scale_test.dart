import 'package:budgetious/app/app.dart';
import 'package:budgetious/app/home_screen.dart';
import 'package:budgetious/app/theme.dart';
import 'package:budgetious/features/settings/data/settings_repository.dart';
import 'package:budgetious/features/settings/domain/app_settings.dart';
import 'package:budgetious/features/settings/presentation/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

const _paths = <String>['/', '/budgets', '/expenses', '/savings', '/settings'];

/// Preferences store that returns fixed settings without touching the device.
class _FixedSettingsRepository extends SettingsRepository {
  _FixedSettingsRepository(this.stored);

  AppSettings stored;

  @override
  Future<AppSettings> load() async => stored;

  @override
  Future<void> save(AppSettings settings) async {
    stored = settings;
  }
}

GoRouter _testRouter({TextDirection? textDirection}) {
  return GoRouter(
    initialLocation: '/',
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          final home = HomeScreen(navigationShell: navigationShell);
          if (textDirection == null) {
            return home;
          }
          return Directionality(textDirection: textDirection, child: home);
        },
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

/// The [AnimatedContainer] that paints the highlight box of the destination
/// labelled [label].
AnimatedContainer _destinationBox(WidgetTester tester, String label) {
  return tester.widget<AnimatedContainer>(
    find
        .ancestor(
          of: find.text(label),
          matching: find.byType(AnimatedContainer),
        )
        .first,
  );
}

void main() {
  testWidgets('active destination has no highlight pill but a primary tint', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp.router(theme: AppTheme.light, routerConfig: _testRouter()),
    );
    await tester.pumpAndSettle();

    final scheme = AppTheme.light.colorScheme;

    // No colored pill behind the active destination.
    final active = _destinationBox(tester, 'Home');
    final activeDecoration = active.decoration! as BoxDecoration;
    expect(activeDecoration.color, Colors.transparent);
    expect(activeDecoration.color, isNot(scheme.secondaryContainer));

    // Selected icon is filled and the label is bold, both in the primary hue.
    expect(tester.widget<Icon>(find.byIcon(Icons.home)).color, scheme.primary);
    final activeLabel = tester.widget<Text>(find.text('Home'));
    expect(activeLabel.style?.color, scheme.primary);
    expect(activeLabel.style?.fontWeight, FontWeight.bold);

    // Unselected destinations use outlined icons and muted normal-weight text.
    final inactive = _destinationBox(tester, 'Budgets');
    expect((inactive.decoration! as BoxDecoration).color, Colors.transparent);
    expect(
      tester
          .widget<Icon>(find.byIcon(Icons.account_balance_wallet_outlined))
          .color,
      scheme.onSurfaceVariant,
    );
    final inactiveLabel = tester.widget<Text>(find.text('Budgets'));
    expect(inactiveLabel.style?.color, scheme.onSurfaceVariant);
    expect(inactiveLabel.style?.fontWeight, FontWeight.normal);
  });

  testWidgets('tapping another destination moves the primary tint', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp.router(theme: AppTheme.dark, routerConfig: _testRouter()),
    );
    await tester.pumpAndSettle();

    final scheme = AppTheme.dark.colorScheme;
    expect(
      (_destinationBox(tester, 'Budgets').decoration! as BoxDecoration).color,
      Colors.transparent,
    );
    expect(
      tester
          .widget<Icon>(find.byIcon(Icons.account_balance_wallet_outlined))
          .color,
      scheme.onSurfaceVariant,
    );

    await tester.tap(find.text('Budgets'));
    await tester.pumpAndSettle();

    expect(
      (_destinationBox(tester, 'Budgets').decoration! as BoxDecoration).color,
      Colors.transparent,
    );
    expect(
      tester.widget<Icon>(find.byIcon(Icons.account_balance_wallet)).color,
      scheme.primary,
    );
    expect(
      tester.widget<Text>(find.text('Budgets')).style?.color,
      scheme.primary,
    );
    expect(
      tester.widget<Text>(find.text('Home')).style?.color,
      scheme.onSurfaceVariant,
    );
  });

  testWidgets(
    'BudgetiousApp preserves system text scale up to 2.0 without clamping',
    (tester) async {
      await tester.pumpWidget(
        const MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(2)),
          child: ProviderScope(child: BudgetiousApp()),
        ),
      );
      // The shell shows pending async providers, so settle only a couple of
      // frames instead of waiting for every animation to finish.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      final context = tester.element(find.byType(Scaffold).first);
      final scaler = MediaQuery.textScalerOf(context);
      expect(scaler.scale(10), moreOrLessEquals(20));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'HomeScreen bottom nav survives 320px width at 2.0 text scale without overflow',
    (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 640),
            textScaler: TextScaler.linear(2),
          ),
          child: MaterialApp.router(
            theme: AppTheme.light,
            routerConfig: _testRouter(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      for (final label in const [
        'Home',
        'Budgets',
        'Expenses',
        'Savings',
        'Settings',
      ]) {
        expect(find.text(label), findsOneWidget);
      }

      // Regression guard: the bottom navigation bar must stay compact and never
      // expand vertically to cover the scaffold body.
      final navBarBox = tester.renderObject<RenderBox>(
        find
            .ancestor(
              of: find.text('Home'),
              matching: find.byType(Row),
            )
            .first,
      );
      expect(navBarBox.size.height, greaterThanOrEqualTo(60));
      expect(navBarBox.size.height, lessThan(120));
      expect(find.text('body /'), findsOneWidget);
    },
  );

  testWidgets('HomeScreen renders cleanly under TextDirection.rtl', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp.router(
        theme: AppTheme.light,
        routerConfig: _testRouter(textDirection: TextDirection.rtl),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);
  });

  testWidgets('a ui scale of 1.25 shrinks the logical viewport by 1.25', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          settingsRepositoryProvider.overrideWithValue(
            _FixedSettingsRepository(const AppSettings(uiScale: 1.25)),
          ),
        ],
        child: const BudgetiousApp(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    final context = tester.element(find.byType(Scaffold).first);
    final size = MediaQuery.sizeOf(context);
    expect(size.width, moreOrLessEquals(1000 / 1.25));
    expect(size.height, moreOrLessEquals(800 / 1.25));

    // Confirm the Scaffold actually lays out at the shrunk logical size (not
    // forced to the unscaled 1000x800 tight window constraints).
    final scaffoldBox = tester.renderObject<RenderBox>(
      find.byType(Scaffold).first,
    );
    expect(scaffoldBox.size.width, moreOrLessEquals(1000 / 1.25));
    expect(scaffoldBox.size.height, moreOrLessEquals(800 / 1.25));

    // The zoom is painted back up, so content fills the real window again.
    final scale = tester.widget<Transform>(
      find
          .ancestor(
            of: find.byType(Scaffold).first,
            matching: find.byType(Transform),
          )
          .last,
    );
    expect(scale.transform.getMaxScaleOnAxis(), moreOrLessEquals(1.25));
  });
}
