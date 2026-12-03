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

/// Maps a target platform to its layout mode.
///
/// `flutter test` reports [TargetPlatform.android] as [defaultTargetPlatform],
/// so existing mobile tests stay on [AppLayoutMode.mobile] automatically.
AppLayoutMode resolveAppLayoutMode(TargetPlatform platform) {
  return switch (platform) {
    TargetPlatform.linux || TargetPlatform.windows => AppLayoutMode.desktop,
    _ => AppLayoutMode.mobile,
  };
}

/// The layout mode for the running platform, overridable in tests and previews.
final appLayoutModeProvider = Provider<AppLayoutMode>(
  (ref) => resolveAppLayoutMode(defaultTargetPlatform),
);
