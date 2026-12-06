import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Which presentation shell the app renders.
///
/// Desktop (Linux / Windows) gets the Yubico-style sidebar workspace, mobile
/// (iOS / Android) keeps the existing bottom-navigation shell. Only the
/// presentation layer branches; every provider, repository and CSV file is
/// shared by both modes.
enum AppLayoutMode {
  mobile,
  desktop;

  bool get isDesktop => this == AppLayoutMode.desktop;
  bool get isMobile => this == AppLayoutMode.mobile;
}

/// Optional compile-time override (`--dart-define=BUDGETIOUS_LAYOUT_MODE=mobile`).
const String _compileTimeLayoutModeOverride = String.fromEnvironment(
  'BUDGETIOUS_LAYOUT_MODE',
);

/// Reads the layout-mode override from `--dart-define` or the process
/// environment (`BUDGETIOUS_LAYOUT_MODE=mobile|desktop`).
String? readAppLayoutModeOverride() {
  if (_compileTimeLayoutModeOverride.isNotEmpty) {
    return _compileTimeLayoutModeOverride;
  }
  if (kIsWeb) {
    return null;
  }
  return Platform.environment['BUDGETIOUS_LAYOUT_MODE'];
}

/// Maps a target platform to its layout mode, respecting an explicit
/// [override] (`mobile` or `desktop`) when supplied for local previews.
///
/// `flutter test` reports [TargetPlatform.android] as [defaultTargetPlatform],
/// so existing mobile tests stay on [AppLayoutMode.mobile] automatically.
AppLayoutMode resolveAppLayoutMode(
  TargetPlatform platform, {
  String? override,
}) {
  final normalized = override?.trim().toLowerCase();
  if (normalized == 'mobile') {
    return AppLayoutMode.mobile;
  }
  if (normalized == 'desktop') {
    return AppLayoutMode.desktop;
  }
  return switch (platform) {
    TargetPlatform.linux || TargetPlatform.windows => AppLayoutMode.desktop,
    _ => AppLayoutMode.mobile,
  };
}

/// The layout mode for the running platform, overridable in tests and previews.
final appLayoutModeProvider = Provider<AppLayoutMode>(
  (ref) => resolveAppLayoutMode(
    defaultTargetPlatform,
    override: readAppLayoutModeOverride(),
  ),
);
