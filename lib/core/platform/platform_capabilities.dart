import 'package:flutter/foundation.dart';

/// Platform facts used to keep optional native features honest in the UI.
class PlatformCapabilities {
  const PlatformCapabilities({required this.isWeb, required this.platform});

  factory PlatformCapabilities.current() =>
      PlatformCapabilities(isWeb: kIsWeb, platform: defaultTargetPlatform);

  final bool isWeb;
  final TargetPlatform platform;

  bool get nativeDigitalInk =>
      !isWeb &&
      (platform == TargetPlatform.android || platform == TargetPlatform.iOS);

  bool get localMathOcr => true;

  bool get localPdfImport => platform != TargetPlatform.fuchsia;

  bool get localFileImport => platform != TargetPlatform.fuchsia;

  bool get localFileExport => platform != TargetPlatform.fuchsia;

  String get handwritingFallback =>
      'On-device handwriting recognition is available on Android and iOS. '
      'Saved ink, typed equations, local math recognition, graphs and exam '
      'practice remain available here.';
}
