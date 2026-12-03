import 'package:budgetious/app/theme.dart';
import 'package:budgetious/core/widgets/desktop/desktop_page_header.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const title = 'Budgets and monthly planning';
  const subtitle = 'A deliberately long secondary line that has to ellipsize';

  /// Long-winded actions so the header is forced to deal with a tight row.
  List<Widget> longActions() => [
        OutlinedButton(
          key: const ValueKey('desktop-budgets-goal-button'),
          onPressed: () {},
          child: const Text('Goal: a rather long monthly goal label'),
        ),
        FilledButton.tonalIcon(
          key: const ValueKey('desktop-add-budget'),
          onPressed: () {},
          icon: const Icon(Icons.account_balance_wallet_outlined, size: 18),
          label: const Text('Add a budget with a long label'),
        ),
      ];

  Future<void> pumpHeader(
    WidgetTester tester, {
    required double width,
    bool withCenter = true,
    bool useBuilder = false,
    List<bool>? compactLog,
  }) async {
    tester.view.physicalSize = Size(width, 220);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: DesktopPageHeader(
            title: title,
            subtitle: subtitle,
            center: withCenter ? const Text('Center slot') : null,
            onRefresh: () {},
            onAddExpense: () {},
            actions: longActions(),
            actionsBuilder: useBuilder
                ? (context, compact) {
                    compactLog?.add(compact);
                    return longActions();
                  }
                : null,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  for (final width in <double>[584, 760, 1280]) {
    testWidgets('never overflows with long actions at ${width.toInt()}px', (
      tester,
    ) async {
      await pumpHeader(tester, width: width);

      expect(tester.takeException(), isNull);

      // The title stays visible instead of collapsing to zero width.
      expect(find.text(title), findsOneWidget);
      expect(tester.getSize(find.text(title)).width, greaterThan(90));
      expect(find.text(subtitle), findsOneWidget);

      // Refresh and Add expense keep their keys at every width.
      expect(
        find.byKey(const ValueKey('desktop-header-refresh')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('desktop-header-add-expense')),
        findsOneWidget,
      );

      // The `center` slot only shows when the header is not compact
      // (i.e. the 1280px case); the two narrow cases hide it.
      final compact = width - 48 < DesktopPageHeader.compactBreakpoint;
      expect(
        find.text('Center slot'),
        compact ? findsNothing : findsOneWidget,
      );

      // The label is kept once the header has 560px of usable width; the
      // 584px window leaves 536px once the 24px side paddings are removed.
      final labelFits =
          width - 48 >= DesktopPageHeader.addExpenseLabelBreakpoint;
      expect(
        find.text('Add expense'),
        labelFits ? findsOneWidget : findsNothing,
      );
      if (!labelFits) {
        expect(find.byTooltip('Add expense'), findsOneWidget);
      }
    });
  }

  testWidgets('collapses Add expense to an icon button below 560px', (
    tester,
  ) async {
    await pumpHeader(tester, width: 460);

    expect(tester.takeException(), isNull);
    expect(find.text('Add expense'), findsNothing);

    final button = find.byKey(const ValueKey('desktop-header-add-expense'));
    expect(button, findsOneWidget);
    expect(find.byTooltip('Add expense'), findsOneWidget);
    expect(
      find.descendant(of: button, matching: find.byType(Icon)),
      findsOneWidget,
    );
    expect(find.byType(TextButton), findsNothing);
    expect(find.text(title), findsOneWidget);
  });

  testWidgets('reports compact to the actions builder by header width', (
    tester,
  ) async {
    final compactLog = <bool>[];

    await pumpHeader(
      tester,
      width: 584,
      useBuilder: true,
      compactLog: compactLog,
    );
    expect(compactLog, isNotEmpty);
    expect(compactLog.last, isTrue);
    expect(tester.takeException(), isNull);

    compactLog.clear();
    await pumpHeader(
      tester,
      width: 1280,
      useBuilder: true,
      compactLog: compactLog,
    );
    expect(compactLog, isNotEmpty);
    expect(compactLog.last, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('keeps the center slot between the title and the actions', (
    tester,
  ) async {
    await pumpHeader(tester, width: 1280);

    final titleRight = tester.getTopRight(find.text(title)).dx;
    final centerLeft = tester.getTopLeft(find.text('Center slot')).dx;
    final centerRight = tester.getTopRight(find.text('Center slot')).dx;
    final refreshLeft = tester
        .getTopLeft(find.byKey(const ValueKey('desktop-header-refresh')))
        .dx;

    expect(centerLeft, greaterThan(titleRight));
    expect(refreshLeft, greaterThan(centerRight));
    expect(tester.takeException(), isNull);
  });

  testWidgets('hides the center slot entirely when it is omitted', (
    tester,
  ) async {
    await pumpHeader(tester, width: 1280, withCenter: false);

    expect(find.text('Center slot'), findsNothing);
    expect(find.text(title), findsOneWidget);
    expect(tester.getSize(find.text(title)).width, greaterThan(90));
    expect(tester.takeException(), isNull);
  });
}
