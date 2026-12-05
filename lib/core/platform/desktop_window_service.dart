import 'package:budgetious/features/settings/domain/app_settings.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Workarea and scaling details reported by the native desktop window host.
class DesktopDisplayInfo {
  const DesktopDisplayInfo({
    required this.workareaWidth,
    required this.workareaHeight,
    required this.scaleFactor,
    this.physicalDpi,
  });

  /// Width of the usable workarea in logical pixels.
  final int workareaWidth;

  /// Height of the usable workarea in logical pixels.
  final int workareaHeight;

  /// Monitor device pixel ratio.
  final double scaleFactor;

  /// Monitor physical DPI when the platform reports it.
  final double? physicalDpi;
}

/// Applies desktop window sizing requests to the native host.
///
/// An interface so the flows can be faked in tests and so widgets never talk to
/// the `MethodChannel` directly.
abstract interface class DesktopWindowService {
  /// Asks the native host to resize the window to [preset].
  Future<void> applyPreset(DesktopWindowSizePreset preset);

  /// Reads monitor geometry, or `null` when the platform cannot report it.
  Future<DesktopDisplayInfo?> getDisplayInfo();
}

/// [DesktopWindowService] backed by the `com.budgetious/window` channel.
///
/// The channel only exists on the Windows and Linux desktop hosts; on mobile,
/// web and in unit tests every call silently no-ops so settings screens can be
/// exercised anywhere.
class MethodChannelDesktopWindowService implements DesktopWindowService {
  const MethodChannelDesktopWindowService();

  static const MethodChannel channel = MethodChannel('com.budgetious/window');

  @override
  Future<void> applyPreset(DesktopWindowSizePreset preset) async {
    try {
      await channel.invokeMethod<void>('applyPreset', {'preset': preset.name});
    } on MissingPluginException catch (error) {
      debugPrint('Window channel unavailable, ignoring preset: $error');
    } on PlatformException catch (error) {
      debugPrint('Window preset failed: ${error.message}');
    }
  }

  @override
  Future<DesktopDisplayInfo?> getDisplayInfo() async {
    try {
      final raw = await channel.invokeMapMethod<String, dynamic>(
        'getDisplayInfo',
      );
      if (raw == null) {
        return null;
      }
      final width = raw['workareaWidth'];
      final height = raw['workareaHeight'];
      final scaleFactor = raw['scaleFactor'];
      if (width is! num || height is! num || scaleFactor is! num) {
        return null;
      }
      final physicalDpi = raw['physicalDpi'];
      return DesktopDisplayInfo(
        workareaWidth: width.toInt(),
        workareaHeight: height.toInt(),
        scaleFactor: scaleFactor.toDouble(),
        physicalDpi: physicalDpi is num ? physicalDpi.toDouble() : null,
      );
    } on MissingPluginException {
      return null;
    } on PlatformException catch (error) {
      debugPrint('Display info unavailable: ${error.message}');
      return null;
    }
  }
}

final desktopWindowServiceProvider = Provider<DesktopWindowService>(
  (ref) => const MethodChannelDesktopWindowService(),
);
