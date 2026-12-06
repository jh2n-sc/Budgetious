import 'package:budgetious/app/theme.dart';
import 'package:budgetious/core/platform/app_layout_mode.dart';
import 'package:budgetious/core/widgets/desktop/adaptive_modal.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Host page with a single button that opens the adaptive form modal.
class _ModalHost extends StatelessWidget {
  const _ModalHost({this.layoutMode, this.withScope = true});

  final AppLayoutMode? layoutMode;
  final bool withScope;

  @override
  Widget build(BuildContext context) {
    final page = Scaffold(
      body: Builder(
        builder: (buttonContext) => Center(
          child: ElevatedButton(
            onPressed: () => showAdaptiveFormModal<void>(
              context: buttonContext,
              layoutMode: layoutMode,
              builder: (modalContext) => const SizedBox(
                height: 120,
                child: Text('form body'),
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );

    if (!withScope) {
      return MaterialApp(theme: AppTheme.light, home: page);
    }
    return ProviderScope(
      child: MaterialApp(theme: AppTheme.light, home: page),
    );
  }
}

Future<void> _open(WidgetTester tester, _ModalHost host) async {
  await tester.pumpWidget(host);
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('mobile layout opens a bottom sheet', (tester) async {
    await _open(tester, const _ModalHost(layoutMode: AppLayoutMode.mobile));

    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.byType(Dialog), findsNothing);
    expect(find.text('form body'), findsOneWidget);
  });

  testWidgets('desktop layout opens a centered constrained dialog', (
    tester,
  ) async {
    await _open(tester, const _ModalHost(layoutMode: AppLayoutMode.desktop));

    expect(find.byType(Dialog), findsOneWidget);
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('form body'), findsOneWidget);

    final boxes = tester.widgetList<ConstrainedBox>(
      find.descendant(
        of: find.byType(Dialog),
        matching: find.byType(ConstrainedBox),
      ),
    );
    expect(boxes.any((box) => box.constraints.maxWidth == 480), isTrue);

    // Centered on the window, like a web-app modal.
    final screenWidth = tester.getSize(find.byType(MaterialApp)).width;
    expect(
      tester.getCenter(find.byType(Dialog)).dx,
      moreOrLessEquals(screenWidth / 2, epsilon: 1),
    );
  });

  testWidgets('the desktop dialog matches the app dialog theme', (
    tester,
  ) async {
    await _open(tester, const _ModalHost(layoutMode: AppLayoutMode.desktop));

    final dialog = tester.widget<Dialog>(find.byType(Dialog));
    final shape = dialog.shape! as RoundedRectangleBorder;
    expect(shape.borderRadius, BorderRadius.circular(24));
    expect(dialog.elevation, 2);
    final themedShape =
        AppTheme.light.dialogTheme.shape! as RoundedRectangleBorder;
    expect(themedShape.borderRadius, shape.borderRadius);
    expect(AppTheme.light.dialogTheme.elevation, dialog.elevation);
  });

  testWidgets('the desktop dialog scrolls with clamped physics',
      (tester) async {
    await _open(tester, const _ModalHost(layoutMode: AppLayoutMode.desktop));

    final scroller = tester.widget<SingleChildScrollView>(
      find.descendant(
        of: find.byType(Dialog),
        matching: find.byType(SingleChildScrollView),
      ),
    );
    expect(scroller.physics, isA<ClampingScrollPhysics>());
  });

  testWidgets('the mobile sheet scrolls with clamped physics', (tester) async {
    await _open(tester, const _ModalHost(layoutMode: AppLayoutMode.mobile));

    final scroller = tester.widget<SingleChildScrollView>(
      find.descendant(
        of: find.byType(BottomSheet),
        matching: find.byType(SingleChildScrollView),
      ),
    );
    expect(scroller.physics, isA<ClampingScrollPhysics>());
  });

  testWidgets('Esc dismisses the desktop dialog', (tester) async {
    await _open(tester, const _ModalHost(layoutMode: AppLayoutMode.desktop));
    expect(find.byType(Dialog), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();

    expect(find.byType(Dialog), findsNothing);
    expect(find.text('form body'), findsNothing);
  });

  testWidgets('reads the layout mode from the ambient ProviderScope', (
    tester,
  ) async {
    // `flutter test` runs as TargetPlatform.android, so the provider default
    // resolves to the mobile sheet.
    await _open(tester, const _ModalHost());

    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.byType(Dialog), findsNothing);
  });

  testWidgets('falls back to the platform default without a ProviderScope', (
    tester,
  ) async {
    await _open(tester, const _ModalHost(withScope: false));

    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.byType(Dialog), findsNothing);
  });

  test('resolveAppLayoutMode maps linux and windows to desktop', () {
    expect(resolveAppLayoutMode(TargetPlatform.linux), AppLayoutMode.desktop);
    expect(resolveAppLayoutMode(TargetPlatform.windows), AppLayoutMode.desktop);
    expect(resolveAppLayoutMode(TargetPlatform.android), AppLayoutMode.mobile);
    expect(resolveAppLayoutMode(TargetPlatform.iOS), AppLayoutMode.mobile);
    expect(AppLayoutMode.desktop.isDesktop, isTrue);
    expect(AppLayoutMode.desktop.isMobile, isFalse);
  });
}
