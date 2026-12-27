import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/core/platform/platform_capabilities.dart';

void main() {
  test(
    'native handwriting is limited to configured mobile implementations',
    () {
      expect(
        PlatformCapabilities(
          isWeb: false,
          platform: TargetPlatform.android,
        ).nativeDigitalInk,
        isTrue,
      );
      expect(
        PlatformCapabilities(
          isWeb: false,
          platform: TargetPlatform.iOS,
        ).nativeDigitalInk,
        isTrue,
      );
      for (final platform in [
        TargetPlatform.linux,
        TargetPlatform.windows,
        TargetPlatform.macOS,
        TargetPlatform.fuchsia,
      ]) {
        expect(
          PlatformCapabilities(
            isWeb: false,
            platform: platform,
          ).nativeDigitalInk,
          isFalse,
        );
      }
      expect(
        PlatformCapabilities(
          isWeb: true,
          platform: TargetPlatform.android,
        ).nativeDigitalInk,
        isFalse,
      );
    },
  );

  test('local math, PDF and user file capabilities stay explicit', () {
    for (final target in [
      (web: true, platform: TargetPlatform.linux),
      (web: false, platform: TargetPlatform.android),
      (web: false, platform: TargetPlatform.iOS),
      (web: false, platform: TargetPlatform.windows),
      (web: false, platform: TargetPlatform.linux),
      (web: false, platform: TargetPlatform.macOS),
    ]) {
      final capabilities = PlatformCapabilities(
        isWeb: target.web,
        platform: target.platform,
      );
      expect(capabilities.localMathOcr, isTrue);
      expect(capabilities.localPdfImport, isTrue);
      expect(capabilities.localFileImport, isTrue);
      expect(capabilities.localFileExport, isTrue);
    }
    final unsupported = PlatformCapabilities(
      isWeb: false,
      platform: TargetPlatform.fuchsia,
    );
    expect(unsupported.localPdfImport, isFalse);
    expect(unsupported.localFileImport, isFalse);
    expect(unsupported.localFileExport, isFalse);
  });
}
