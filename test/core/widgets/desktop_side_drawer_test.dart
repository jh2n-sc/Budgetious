import 'package:budgetious/app/theme.dart';
import 'package:budgetious/core/widgets/desktop/desktop_side_drawer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final scheme = AppTheme.light.colorScheme;

  Future<void> pumpDrawer(
    WidgetTester tester, {
    VoidCallback? onClose = _noop,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: DesktopSideDrawer(
            title: 'History',
            onClose: onClose,
            child: ListTile(title: const Text('row'), onTap: () {}),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Nearest [Material] above [finder] — the surface that paints ink features.
  Material surfaceAbove(WidgetTester tester, Finder finder) {
    final ancestors = find.ancestor(
      of: finder,
      matching: find.byType(Material),
    );
    return tester.widget<Material>(ancestors.first);
  }

  testWidgets('the panel surface is a Material so ink paints above it', (
    tester,
  ) async {
    await pumpDrawer(tester);

    final surface = surfaceAbove(tester, find.text('History'));
    expect(surface.color, scheme.surfaceContainerLow);

    // The fill must come from the Material, not from an opaque DecoratedBox
    // that would cover the ink splashes drawn underneath it.
    final decoratedBox = tester.widget<DecoratedBox>(
      find
          .descendant(
            of: find.byType(DesktopSideDrawer),
            matching: find.byType(DecoratedBox),
          )
          .first,
    );
    expect((decoratedBox.decoration as BoxDecoration).color, isNull);
  });

  testWidgets('the close button finds an ink surface inside the panel', (
    tester,
  ) async {
    await pumpDrawer(tester);

    final surface = surfaceAbove(tester, find.byType(IconButton));
    expect(surface.color, scheme.surfaceContainerLow);
    expect(find.byTooltip('Close panel'), findsOneWidget);
  });

  testWidgets('the outer start border and inner divider use one hairline', (
    tester,
  ) async {
    await pumpDrawer(tester);

    final decoratedBox = tester.widget<DecoratedBox>(
      find
          .descendant(
            of: find.byType(DesktopSideDrawer),
            matching: find.byType(DecoratedBox),
          )
          .first,
    );
    final border =
        (decoratedBox.decoration as BoxDecoration).border! as BorderDirectional;
    expect(
      border.start.color,
      scheme.outlineVariant.withValues(alpha: 0.45),
    );

    final divider = tester.widget<Divider>(find.byType(Divider));
    expect(
      divider.color,
      scheme.outlineVariant.withValues(alpha: 0.25),
    );
  });
}

void _noop() {}
