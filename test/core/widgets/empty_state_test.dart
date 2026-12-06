import 'package:budgetious/app/theme.dart';
import 'package:budgetious/core/widgets/app_empty_state.dart';
import 'package:budgetious/core/widgets/desktop/desktop_empty_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final scheme = AppTheme.light.colorScheme;

  Future<void> pump(WidgetTester tester, Widget child) async {
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.light, home: Scaffold(body: child)),
    );
    await tester.pumpAndSettle();
  }

  Icon emblem(WidgetTester tester) {
    return tester.widget<Icon>(find.byType(Icon));
  }

  testWidgets('the mobile emblem is a 48px muted outline', (tester) async {
    await pump(tester, const AppEmptyState(title: 'No budgets yet'));

    expect(emblem(tester).size, 48);
    expect(
        emblem(tester).color, scheme.onSurfaceVariant.withValues(alpha: 0.6));
  });

  testWidgets('the desktop emblem is a 56px muted outline', (tester) async {
    await pump(
      tester,
      const DesktopEmptyState(
        icon: Icons.savings_outlined,
        title: 'No savings pots yet',
      ),
    );

    expect(emblem(tester).size, 56);
    expect(
        emblem(tester).color, scheme.onSurfaceVariant.withValues(alpha: 0.6));
  });
}
