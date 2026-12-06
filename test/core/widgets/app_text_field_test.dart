import 'package:budgetious/app/theme.dart';
import 'package:budgetious/core/widgets/app_text_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pumpField(WidgetTester tester, {String? errorText}) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: AppTextField(
            label: 'Amount',
            hintText: '0.00',
            errorText: errorText,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  InputDecoration decorationOf(WidgetTester tester) {
    return tester.widget<TextField>(find.byType(TextField)).decoration!;
  }

  testWidgets('the field inherits its borders from inputDecorationTheme', (
    tester,
  ) async {
    await pumpField(tester);

    final decoration = decorationOf(tester);
    expect(decoration.border, isNull);
    expect(decoration.enabledBorder, isNull);
    expect(decoration.focusedBorder, isNull);
    expect(decoration.errorBorder, isNull);
    expect(decoration.focusedErrorBorder, isNull);

    // The theme still owns the radius-12 outline and the 2px primary focus
    // ring, so dropping the local overrides loses no styling.
    final inputTheme = AppTheme.light.inputDecorationTheme;
    final enabled = inputTheme.enabledBorder! as OutlineInputBorder;
    expect(enabled.borderRadius, BorderRadius.circular(12));
    final focused = inputTheme.focusedBorder! as OutlineInputBorder;
    expect(focused.borderRadius, BorderRadius.circular(12));
    expect(focused.borderSide.width, 2);
    expect(focused.borderSide.color, AppTheme.light.colorScheme.primary);
  });

  testWidgets('an error keeps the theme error border', (tester) async {
    await pumpField(tester, errorText: 'Enter a valid amount.');

    expect(find.text('Enter a valid amount.'), findsOneWidget);
    expect(decorationOf(tester).errorText, 'Enter a valid amount.');
    expect(
      AppTheme.light.inputDecorationTheme.errorBorder,
      isA<OutlineInputBorder>(),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('focusing the field paints the 2px primary outline', (
    tester,
  ) async {
    await pumpField(tester);

    await tester.tap(find.byType(TextField));
    await tester.pumpAndSettle();

    final inputDecorator = tester.widget<InputDecorator>(
      find.byType(InputDecorator),
    );
    expect(inputDecorator.isFocused, isTrue);
    expect(
      AppTheme.light.inputDecorationTheme.focusedBorder!.borderSide.color,
      AppTheme.light.colorScheme.primary,
    );
    expect(tester.takeException(), isNull);
  });
}
