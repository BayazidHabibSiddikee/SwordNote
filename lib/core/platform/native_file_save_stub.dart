import 'dart:typed_data';

import 'package:flutter/foundation.dart';

/// Returns null when this platform uses the cross-platform file selector.
Future<bool?> saveNativeFile({
  required TargetPlatform platform,
  required String fileName,
  required Uint8List bytes,
  required String mimeType,
}) async => null;

