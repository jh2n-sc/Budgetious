import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Width of the Yubico-style rail when the user has it expanded.
const double kSidebarExpandedWidth = 256;

/// Width of the rail when the user has it collapsed to icons only.
const double kSidebarCollapsedWidth = 72;

/// `shared_preferences` key holding the user's explicit collapse choice.
const String kSidebarCollapsedPreferenceKey = 'desktop.sidebar.collapsed';

/// Window width below which the rail auto-collapses while the user has not
/// made an explicit choice yet.
const double kSidebarAutoCollapseWidth = 1000;

/// Resolves the *effective* collapse state of the desktop sidebar.
///
/// An explicit [userChoice] always wins; without one the rail collapses on
/// narrow windows so the workspace keeps a usable canvas.
bool resolveSidebarCollapsed({
  required bool? userChoice,
  required double windowWidth,
}) {
  return userChoice ?? (windowWidth < kSidebarAutoCollapseWidth);
}

/// Holds the user's explicit sidebar collapse choice.
///
/// `null` means "no explicit choice yet": the rail then follows the window
/// width through [resolveSidebarCollapsed]. The choice is restored from
/// `shared_preferences` asynchronously after the first build and written back
/// on every toggle; when preferences are unavailable the rail keeps working
/// with the window-width default.
class DesktopSidebarChoiceController extends Notifier<bool?> {
  var _disposed = false;

  @override
  bool? build() {
    ref.onDispose(() => _disposed = true);
    unawaited(_restore());
    return null;
  }

  Future<void> _restore() async {
    final stored = await _read();
    if (stored != null && !_disposed) {
      state = stored;
    }
  }

  Future<bool?> _read() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      return preferences.getBool(kSidebarCollapsedPreferenceKey);
    } catch (_) {
      // Preferences are unavailable (e.g. a locked keychain) — keep the
      // window-width default instead of crashing the shell.
      return null;
    }
  }

  Future<void> _write(bool collapsed) async {
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setBool(kSidebarCollapsedPreferenceKey, collapsed);
    } catch (_) {
      // Persisting is best effort; the in-memory choice still applies.
    }
  }

  /// Records an explicit collapse state and persists it.
  Future<void> setCollapsed({required bool collapsed}) async {
    if (!_disposed) {
      state = collapsed;
    }
    await _write(collapsed);
  }

  /// Flips the *effective* state for a window of [windowWidth] and records the
  /// result as the user's explicit choice.
  Future<void> toggle({required double windowWidth}) {
    final effective = resolveSidebarCollapsed(
      userChoice: state,
      windowWidth: windowWidth,
    );
    return setCollapsed(collapsed: !effective);
  }
}

/// The user's explicit sidebar collapse choice (`null` = follow window width).
final desktopSidebarChoiceProvider =
    NotifierProvider<DesktopSidebarChoiceController, bool?>(
  DesktopSidebarChoiceController.new,
);
