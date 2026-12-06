import 'package:budgetious/app/theme.dart';
import 'package:budgetious/core/domain/category_icons.dart';
import 'package:budgetious/core/widgets/icon_color_picker.dart';
import 'package:budgetious/features/savings/presentation/widgets/savings_pot_form.dart';
import 'package:budgetious/features/settings/presentation/widgets/category_editor_form.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Phone-sized viewport the picker must fit in without overflowing.
const Size _mobileSize = Size(360, 640);

/// Width the desktop dialogs give the picker.
const double _desktopDialogWidth = 480;

void main() {
  IconColorPicker buildPicker({
    String? selectedIcon,
    int? selectedColorValue,
    ValueChanged<String>? onIconChanged,
    ValueChanged<int>? onColorChanged,
  }) {
    return IconColorPicker(
      selectedIcon: selectedIcon ?? CategoryIcons.defaultKey,
      selectedColorValue: selectedColorValue ?? CategoryIcons.colorValues.first,
      onIconChanged: onIconChanged ?? (_) {},
      onColorChanged: onColorChanged ?? (_) {},
    );
  }

  void useViewport(WidgetTester tester, Size size) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  /// Runs [body] with the semantics tree enabled, which `bySemanticsLabel`
  /// requires, and disposes the handle before the test framework checks it.
  Future<void> withSemantics(
    WidgetTester tester,
    Future<void> Function() body,
  ) async {
    final handle = tester.ensureSemantics();
    try {
      await body();
    } finally {
      handle.dispose();
    }
  }

  Future<void> pumpInBody(WidgetTester tester, Widget child) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(body: SingleChildScrollView(child: child)),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> pumpInDialog(WidgetTester tester, Widget child) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: Center(
            child: Dialog(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: _desktopDialogWidth,
                ),
                child: SingleChildScrollView(child: child),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('renders every icon and color on a compact mobile viewport', (
    tester,
  ) async {
    useViewport(tester, _mobileSize);
    await pumpInBody(tester, buildPicker());

    expect(tester.takeException(), isNull);
    expect(_iconOptions(), findsNWidgets(CategoryIcons.keys.length));
    expect(_colorOptions(), findsNWidgets(CategoryIcons.colorValues.length));
  });

  testWidgets('renders every icon and color inside a desktop dialog', (
    tester,
  ) async {
    useViewport(tester, const Size(_desktopDialogWidth, 700));
    await pumpInDialog(tester, buildPicker());

    expect(tester.takeException(), isNull);
    expect(_iconOptions(), findsNWidgets(CategoryIcons.keys.length));
    expect(_colorOptions(), findsNWidgets(CategoryIcons.colorValues.length));
  });

  testWidgets('selecting a newly added icon invokes onIconChanged', (
    tester,
  ) async {
    useViewport(tester, _mobileSize);

    await withSemantics(tester, () async {
      final changes = <String>[];
      await pumpInBody(tester, buildPicker(onIconChanged: changes.add));

      final coffee = find.bySemanticsLabel('Icon coffee');
      expect(coffee, findsOneWidget);
      await tester.ensureVisible(coffee);
      await tester.pumpAndSettle();
      await tester.tap(coffee);
      await tester.pumpAndSettle();

      expect(changes, <String>['coffee']);
    });
  });

  testWidgets('selecting the last color invokes onColorChanged', (
    tester,
  ) async {
    useViewport(tester, _mobileSize);

    await withSemantics(tester, () async {
      final lastColor = CategoryIcons.colorValues.last;
      final changes = <int>[];
      await pumpInBody(tester, buildPicker(onColorChanged: changes.add));

      final option = find.bySemanticsLabel('Color $lastColor');
      expect(option, findsOneWidget);
      await tester.ensureVisible(option);
      await tester.pumpAndSettle();
      await tester.tap(option);
      await tester.pumpAndSettle();

      expect(changes, <int>[lastColor]);
    });
  });

  testWidgets('selected icon and color expose selected semantics and a check', (
    tester,
  ) async {
    useViewport(tester, _mobileSize);

    await withSemantics(tester, () async {
      final selectedIcon = CategoryIcons.keys.last;
      final selectedColor = CategoryIcons.colorValues.last;
      await pumpInBody(
        tester,
        buildPicker(
          selectedIcon: selectedIcon,
          selectedColorValue: selectedColor,
        ),
      );

      expect(find.byIcon(Icons.check), findsOneWidget);

      final iconNode = tester.getSemantics(
        find.bySemanticsLabel('Icon $selectedIcon'),
      );
      final colorNode = tester.getSemantics(
        find.bySemanticsLabel('Color $selectedColor'),
      );

      expect(iconNode, isSemantics(isSelected: true));
      expect(colorNode, isSemantics(isSelected: true));
    });
  });

  testWidgets('category and savings-pot forms fit a mobile viewport', (
    tester,
  ) async {
    useViewport(tester, _mobileSize);

    await pumpInBody(
      tester,
      CategoryEditorForm(onSubmit: (_) {}, onCancel: () {}),
    );

    expect(find.byType(IconColorPicker), findsOneWidget);
    expect(find.text('Create'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await pumpInBody(
      tester,
      SavingsPotForm(onSubmit: (_, __, ___, ____) {}, onCancel: () {}),
    );

    expect(find.byType(IconColorPicker), findsOneWidget);
    expect(find.text('Create'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('every option paints its fill from a Material surface', (
    tester,
  ) async {
    useViewport(tester, _mobileSize);

    await withSemantics(tester, () async {
      final selectedIcon = CategoryIcons.keys.last;
      final selectedColor = CategoryIcons.colorValues.last;
      await pumpInBody(
        tester,
        buildPicker(
          selectedIcon: selectedIcon,
          selectedColorValue: selectedColor,
        ),
      );

      final iconSurface = _surfaceOf(
        tester,
        find.bySemanticsLabel('Icon $selectedIcon'),
      );
      final colorSurface = _surfaceOf(
        tester,
        find.bySemanticsLabel('Color $selectedColor'),
      );

      // A ripple needs a Material of its own whose fill sits under the ink;
      // without it the splash is painted behind the option and never shows.
      expect(iconSurface.clipBehavior, Clip.antiAlias);
      expect(iconSurface.color, AppTheme.light.colorScheme.primaryContainer);
      expect(colorSurface.clipBehavior, Clip.antiAlias);
      expect(colorSurface.color, CategoryIcons.colorFor(selectedColor));
    });
  });

  testWidgets('the icon grid clamps its scroll instead of chaining it', (
    tester,
  ) async {
    useViewport(tester, _mobileSize);
    await pumpInBody(tester, buildPicker());

    final grid = tester.widget<SingleChildScrollView>(
      find
          .descendant(
            of: find.byType(Scrollbar),
            matching: find.byType(SingleChildScrollView),
          )
          .first,
    );
    expect(grid.physics, isA<ClampingScrollPhysics>());
  });
}

/// Nearest [Material] above an option: the surface its [InkWell] paints on.
Material _surfaceOf(WidgetTester tester, Finder option) {
  final inkWell = find.descendant(of: option, matching: find.byType(InkWell));
  final surface = find.ancestor(of: inkWell, matching: find.byType(Material));
  return tester.widget<Material>(surface.first);
}

/// The picker tags each option with a semantics label, so matching on the
/// `Semantics` widget itself keeps these counts independent of the semantics
/// tree being enabled.
Finder _iconOptions() {
  return find.byWidgetPredicate(
    (widget) =>
        widget is Semantics &&
        (widget.properties.label?.startsWith('Icon ') ?? false),
    description: 'icon option',
  );
}

Finder _colorOptions() {
  return find.byWidgetPredicate(
    (widget) =>
        widget is Semantics &&
        (widget.properties.label?.startsWith('Color ') ?? false),
    description: 'color option',
  );
}
