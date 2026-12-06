import 'package:budgetious/core/platform/app_layout_mode.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('resolveAppLayoutMode', () {
    test('defaults to desktop on Linux and Windows', () {
      expect(
        resolveAppLayoutMode(TargetPlatform.linux),
        AppLayoutMode.desktop,
      );
      expect(
        resolveAppLayoutMode(TargetPlatform.windows),
        AppLayoutMode.desktop,
      );
    });

    test('defaults to mobile on Android and iOS', () {
      expect(
        resolveAppLayoutMode(TargetPlatform.android),
        AppLayoutMode.mobile,
      );
      expect(
        resolveAppLayoutMode(TargetPlatform.iOS),
        AppLayoutMode.mobile,
      );
    });

    test('honors explicit mobile and desktop overrides', () {
      expect(
        resolveAppLayoutMode(TargetPlatform.linux, override: 'mobile'),
        AppLayoutMode.mobile,
      );
      expect(
        resolveAppLayoutMode(TargetPlatform.linux, override: ' MOBILE '),
        AppLayoutMode.mobile,
      );
      expect(
        resolveAppLayoutMode(TargetPlatform.android, override: 'desktop'),
        AppLayoutMode.desktop,
      );
    });

    test('falls back to platform default for empty or unknown override', () {
      expect(
        resolveAppLayoutMode(TargetPlatform.linux, override: ''),
        AppLayoutMode.desktop,
      );
      expect(
        resolveAppLayoutMode(TargetPlatform.linux, override: 'tablet'),
        AppLayoutMode.desktop,
      );
    });
  });
}
