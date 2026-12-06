import 'package:budgetious/app/theme.dart';
import 'package:budgetious/core/widgets/app_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pumpButton(WidgetTester tester, Widget button) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(body: Center(child: button)),
      ),
    );
    await tester.pumpAndSettle();
  }

  EdgeInsetsGeometry? paddingOf(WidgetTester tester, Finder finder) {
    final button = tester.widget<ButtonStyleButton>(finder);
    return button.style?.padding?.resolve(<WidgetState>{});
  }

  testWidgets('primary icon buttons trim 2px off the leading icon side', (
    tester,
  ) async {
    await pumpButton(
      tester,
      AppButton(label: 'Add', icon: Icons.add, onPressed: () {}),
    );

    expect(
      paddingOf(tester, find.byType(FilledButton)),
      const EdgeInsetsDirectional.fromSTEB(14, 0, 16, 0),
    );
    expect(find.byIcon(Icons.add), findsOneWidget);
  });

  testWidgets('tonal icon buttons share the same optical padding', (
    tester,
  ) async {
    await pumpButton(
      tester,
      AppButton(
        label: 'Add',
        icon: Icons.add,
        variant: AppButtonVariant.secondary,
        onPressed: () {},
      ),
    );

    expect(
      paddingOf(tester, find.byType(FilledButton)),
      const EdgeInsetsDirectional.fromSTEB(14, 0, 16, 0),
    );
  });

  testWidgets('tertiary icon buttons trim 2px off the leading icon side', (
    tester,
  ) async {
    await pumpButton(
      tester,
      AppButton(
        label: 'Clear',
        icon: Icons.clear,
        variant: AppButtonVariant.tertiary,
        onPressed: () {},
      ),
    );

    expect(
      paddingOf(tester, find.byType(TextButton)),
      const EdgeInsetsDirectional.fromSTEB(10, 0, 12, 0),
    );
  });

  testWidgets('label-only buttons keep the theme padding', (tester) async {
    await pumpButton(tester, AppButton(label: 'Save', onPressed: () {}));

    expect(paddingOf(tester, find.byType(FilledButton)), isNull);
  });

  testWidgets('the trimmed side is the start side in RTL too', (tester) async {
    await pumpButton(
      tester,
      AppButton(label: 'Add', icon: Icons.add, onPressed: () {}),
    );

    final padding = paddingOf(tester, find.byType(FilledButton))!;
    expect(
      padding.resolve(TextDirection.ltr),
      const EdgeInsets.only(left: 14, right: 16),
    );
    expect(
      padding.resolve(TextDirection.rtl),
      const EdgeInsets.only(left: 16, right: 14),
    );
  });
}
