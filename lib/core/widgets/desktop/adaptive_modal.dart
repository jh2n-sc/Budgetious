import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../platform/app_layout_mode.dart';

/// Opens [builder] as a platform-appropriate form container.
///
/// Mobile keeps the familiar scroll-controlled bottom sheet; desktop opens a
/// centered, width-constrained dialog (`Esc` dismisses it) so forms read like a
/// web-app modal instead of a phone sheet.
Future<T?> showAdaptiveFormModal<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  AppLayoutMode? layoutMode,
  double maxWidth = 480,
}) {
  final mode = layoutMode ?? _readLayoutMode(context);

  if (mode.isDesktop) {
    return showDialog<T>(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) => Dialog(
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        clipBehavior: Clip.antiAlias,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: SingleChildScrollView(
            physics: const ClampingScrollPhysics(),
            padding: const EdgeInsets.all(24),
            child: builder(dialogContext),
          ),
        ),
      ),
    );
  }

  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (sheetContext) => SafeArea(
      // The top inset is already applied by `useSafeArea: true`.
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          0,
          16,
          MediaQuery.viewInsetsOf(sheetContext).bottom + 16,
        ),
        child: SingleChildScrollView(
          physics: const ClampingScrollPhysics(),
          child: builder(sheetContext),
        ),
      ),
    ),
  );
}

/// Reads [appLayoutModeProvider] from the nearest [ProviderScope], falling back
/// to the platform default when the widget subtree has no scope ancestor.
AppLayoutMode _readLayoutMode(BuildContext context) {
  try {
    final container = ProviderScope.containerOf(context, listen: false);
    return container.read(appLayoutModeProvider);
  } on StateError {
    return resolveAppLayoutMode(defaultTargetPlatform);
  }
}
