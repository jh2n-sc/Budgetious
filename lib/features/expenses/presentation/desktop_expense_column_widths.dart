import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The user-resizable columns of the desktop expenses table, in display order.
///
/// Each column carries the width it opens with and the smallest width the user
/// may drag it down to, so the table always stays readable.
enum DesktopExpenseColumn {
  title(defaultWidth: 220, minWidth: 160),
  category(defaultWidth: 160, minWidth: 120),
  budget(defaultWidth: 160, minWidth: 120),
  date(defaultWidth: 130, minWidth: 120),
  note(defaultWidth: 180, minWidth: 120),
  amount(defaultWidth: 120, minWidth: 100);

  const DesktopExpenseColumn({
    required this.defaultWidth,
    required this.minWidth,
  });

  /// The width the column opens with, before any user resize.
  final double defaultWidth;

  /// The narrowest the column may become, however far the user drags.
  final double minWidth;

  /// The widest the column may become, so one column cannot swallow the table.
  static const double maxWidth = 640;

  /// The persisted width key of this column, which is also its enum name.
  String get storageName => name;
}

/// `shared_preferences` key holding the JSON map of column name -> width.
const String desktopExpenseColumnWidthsStorageKey =
    'desktop.expenses.columnWidths';

/// Clamps [width] into the `[column.minWidth, column.maxWidth]` range.
double clampDesktopExpenseColumnWidth(
  DesktopExpenseColumn column,
  double width,
) {
  if (!width.isFinite) {
    return column.defaultWidth;
  }
  return width.clamp(column.minWidth, DesktopExpenseColumn.maxWidth).toDouble();
}

/// The widths every column opens with, keyed by column.
Map<DesktopExpenseColumn, double> defaultDesktopExpenseColumnWidths() {
  return <DesktopExpenseColumn, double>{
    for (final column in DesktopExpenseColumn.values)
      column: column.defaultWidth,
  };
}

/// Persisted, user-adjustable column widths of the desktop expenses table.
///
/// Widths live in `shared_preferences` so a resize survives an app restart. The
/// controller never throws when preferences are unavailable (unit tests, locked
/// desktop keyrings): the defaults simply stay in effect.
class DesktopExpenseColumnWidthsController
    extends Notifier<Map<DesktopExpenseColumn, double>> {
  bool _edited = false;

  @override
  Map<DesktopExpenseColumn, double> build() {
    unawaited(_restore());
    return defaultDesktopExpenseColumnWidths();
  }

  Future<void> _restore() async {
    final Map<String, Object?> stored;
    try {
      final preferences = await SharedPreferences.getInstance();
      final raw = preferences.getString(desktopExpenseColumnWidthsStorageKey);
      if (raw == null || raw.isEmpty) {
        return;
      }
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, Object?>) {
        return;
      }
      stored = decoded;
    } catch (_) {
      // Preferences may be unavailable; defaults from build() stay in effect.
      return;
    }

    final restored = defaultDesktopExpenseColumnWidths();
    for (final column in DesktopExpenseColumn.values) {
      final value = stored[column.storageName];
      if (value is num) {
        restored[column] = clampDesktopExpenseColumnWidth(
          column,
          value.toDouble(),
        );
      }
    }
    // A resize made while preferences were loading must not be overwritten.
    if (!_edited) {
      state = restored;
    }
  }

  /// Widens or narrows [column] to [width], clamped to its allowed range.
  Future<void> setWidth(DesktopExpenseColumn column, double width) async {
    _edited = true;
    state = <DesktopExpenseColumn, double>{
      ...state,
      column: clampDesktopExpenseColumnWidth(column, width),
    };
    await _persist();
  }

  /// Restores [column] to the width it opens with.
  Future<void> reset(DesktopExpenseColumn column) async {
    _edited = true;
    state = <DesktopExpenseColumn, double>{
      ...state,
      column: column.defaultWidth,
    };
    await _persist();
  }

  /// Restores every column to the width it opens with.
  Future<void> resetAll() async {
    _edited = true;
    state = defaultDesktopExpenseColumnWidths();
    await _persist();
  }

  Future<void> _persist() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setString(
        desktopExpenseColumnWidthsStorageKey,
        jsonEncode(<String, double>{
          for (final entry in state.entries) entry.key.storageName: entry.value,
        }),
      );
    } catch (_) {
      // Persisting is best-effort; the in-memory widths stay usable.
    }
  }
}

/// The current desktop expenses column widths, keyed by column.
final desktopExpenseColumnWidthsProvider = NotifierProvider<
        DesktopExpenseColumnWidthsController,
        Map<DesktopExpenseColumn, double>>(
    DesktopExpenseColumnWidthsController.new);
