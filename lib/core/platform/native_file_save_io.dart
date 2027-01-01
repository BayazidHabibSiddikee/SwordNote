import 'dart:typed_data';

import 'package:android_file_picker/android_file_picker.dart';
import 'package:file_picker_darwin/file_picker_darwin.dart';
import 'package:flutter/foundation.dart';

/// Android and Apple save panels are isolated from browser compilation.
Future<bool?> saveNativeFile({
  required TargetPlatform platform,
  required String fileName,
  required Uint8List bytes,
  required String mimeType,
}) async {
  switch (platform) {
    case TargetPlatform.android:
      return await FilePickerAndroid().saveFile(
            fileName: fileName,
            bytes: bytes,
            mimeType: mimeType,
          ) !=
          null;
    case TargetPlatform.iOS:
    case TargetPlatform.macOS:
      return await FilePickerDarwin().saveFile(
            fileName: fileName,
            bytes: bytes,
            mimeType: mimeType,
          ) !=
          null;
    case TargetPlatform.windows:
    case TargetPlatform.linux:
    case TargetPlatform.fuchsia:
      return null;
  }
}

