import 'package:budgetious/app/app.dart';
import 'package:budgetious/app/home_screen.dart';
import 'package:budgetious/app/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

const _paths = <String>['/', '/budgets', '/expenses', '/savings', '/settings'];

GoRouter _testRouter() {
  return GoRouter(
    initialLocation: '/',
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            HomeScreen(navigationShell: navigationShell),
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
  testWidgets('active destination paints a box covering icon and label', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp.router(theme: AppTheme.light, routerConfig: _testRouter()),
    );
    await tester.pumpAndSettle();

    final scheme = AppTheme.light.colorScheme;

    final active = _destinationBox(tester, 'Home');
    final activeDecoration = active.decoration! as BoxDecoration;
    expect(activeDecoration.color, scheme.secondaryContainer);
    expect(activeDecoration.borderRadius, BorderRadius.circular(12));

    // The highlight is a real box: it contains both the icon and the label.
    final boxRect = tester.getRect(
      find
          .ancestor(
            of: find.text('Home'),
            matching: find.byType(AnimatedContainer),
          )
          .first,
    );
    final iconRect = tester.getRect(find.byIcon(Icons.home));
    final labelRect = tester.getRect(find.text('Home'));
    expect(boxRect.contains(iconRect.topLeft), isTrue);
    expect(boxRect.contains(iconRect.bottomRight), isTrue);
    expect(boxRect.contains(labelRect.topLeft), isTrue);
    expect(boxRect.contains(labelRect.bottomRight), isTrue);
    expect(boxRect.top, lessThan(iconRect.top));
    expect(boxRect.bottom, greaterThan(labelRect.bottom));

    // Selected icon and label use the matching "on" colour for contrast.
    expect(tester.widget<Icon>(find.byIcon(Icons.home)).color,
        scheme.onSecondaryContainer);
    expect(
      tester.widget<Text>(find.text('Home')).style?.color,
      scheme.onSecondaryContainer,
    );

    // Unselected destinations stay transparent with muted content.
    final inactive = _destinationBox(tester, 'Budgets');
    expect((inactive.decoration! as BoxDecoration).color, Colors.transparent);
    expect(
        tester
            .widget<Icon>(find.byIcon(Icons.account_balance_wallet_outlined))
            .color,
        scheme.onSurfaceVariant);
    expect(
      tester.widget<Text>(find.text('Budgets')).style?.color,
      scheme.onSurfaceVariant,
    );
  });

  testWidgets('tapping another destination moves the highlight box', (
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

    await tester.tap(find.text('Budgets'));
    await tester.pumpAndSettle();

    expect(
      (_destinationBox(tester, 'Budgets').decoration! as BoxDecoration).color,
      scheme.secondaryContainer,
    );
    expect(
      (_destinationBox(tester, 'Home').decoration! as BoxDecoration).color,
      Colors.transparent,
    );
  });

  testWidgets('BudgetiousApp clamps the system text scale to 1.2', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(3)),
        child: ProviderScope(child: BudgetiousApp()),
      ),
    );
    // The shell shows pending async providers, so settle only a couple of
    // frames instead of waiting for every animation to finish.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    final context = tester.element(find.byType(Scaffold).first);
    final scaler = MediaQuery.textScalerOf(context);
    expect(scaler.scale(10), moreOrLessEquals(12));
    expect(scaler.scale(100), moreOrLessEquals(120));
  });
}
