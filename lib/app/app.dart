import 'package:budgetious/core/platform/app_layout_mode.dart';
import 'package:budgetious/core/platform/desktop_window_service.dart';
import 'package:budgetious/features/settings/domain/app_settings.dart';
import 'package:budgetious/features/settings/presentation/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'router.dart';
import 'theme.dart';

class BudgetiousApp extends ConsumerWidget {
  const BudgetiousApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(
      settingsControllerProvider.select((settings) => settings.themeMode),
    );
    final uiScale = ref.watch(
      settingsControllerProvider.select((settings) => settings.uiScale),
    );
    final isDesktop = ref.watch(appLayoutModeProvider).isDesktop;

    // Preferences load asynchronously, so a persisted window preset arrives
    // after the first frame. Re-apply it natively whenever it changes; the
    // `auto` default needs no native call.
    if (isDesktop) {
      ref.listen(
        settingsControllerProvider.select(
          (settings) => settings.windowSizePreset,
        ),
        (previous, next) {
          if (next == DesktopWindowSizePreset.auto || next == previous) {
            return;
          }
          ref.read(desktopWindowServiceProvider).applyPreset(next);
        },
      );
    }

    return MaterialApp.router(
      title: 'Budgetious',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeMode,
      routerConfig: router,
      builder: (context, child) =>
          _scaleViewport(context, child, uiScale: uiScale),
    );
  }

  /// Wraps the app in the global UI zoom.
  ///
  /// At the neutral [defaultUiScale] the tree keeps the historical
  /// text-scale-only clamp so nothing is transformed or measured twice. Any
  /// other scale shrinks the logical viewport and paints it scaled, so text,
  /// icons, cards and hit-testing zoom together.
  Widget _scaleViewport(
    BuildContext context,
    Widget? child, {
    required double uiScale,
  }) {
    final content = child ?? const SizedBox.shrink();

    if (uiScale == defaultUiScale) {
      return MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.2,
        child: content,
      );
    }

    final media = MediaQuery.of(context);
    final scaledSize = Size(
      media.size.width / uiScale,
      media.size.height / uiScale,
    );

    return Align(
      alignment: Alignment.topLeft,
      child: Transform.scale(
        scale: uiScale,
        alignment: Alignment.topLeft,
        child: OverflowBox(
          alignment: Alignment.topLeft,
          minWidth: scaledSize.width,
          maxWidth: scaledSize.width,
          minHeight: scaledSize.height,
          maxHeight: scaledSize.height,
          child: MediaQuery(
            data: media.copyWith(
              size: scaledSize,
              devicePixelRatio: media.devicePixelRatio * uiScale,
              padding: media.padding / uiScale,
              viewInsets: media.viewInsets / uiScale,
              viewPadding: media.viewPadding / uiScale,
              textScaler: media.textScaler.clamp(maxScaleFactor: 1.2),
            ),
            child: content,
          ),
        ),
      ),
    );
  }
}
