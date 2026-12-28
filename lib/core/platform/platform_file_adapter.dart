import 'package:android_file_picker/android_file_picker.dart';
import 'package:file_picker_darwin/file_picker_darwin.dart';
import 'package:file_selector/file_selector.dart' as file_selector;
import 'package:flutter/foundation.dart';

import 'platform_capabilities.dart';

/// User initiated file access. The browser implementation uses the file input
/// and download behavior supplied by file_selector and cross_file.
class PlatformFileAdapter {
  const PlatformFileAdapter({required this.capabilities});

  factory PlatformFileAdapter.current() =>
      PlatformFileAdapter(capabilities: PlatformCapabilities.current());

  final PlatformCapabilities capabilities;

  bool get canImport => capabilities.localFileImport;
  bool get canExport => capabilities.localFileExport;

  Future<file_selector.XFile?> openFile(file_selector.XTypeGroup type) {
    if (!canImport) throw UnsupportedError('File import is unavailable.');
    return file_selector.openFile(acceptedTypeGroups: [type]);
  }

  Future<bool> saveBytes({
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
    required file_selector.XTypeGroup type,
  }) async {
    if (!canExport) throw UnsupportedError('File export is unavailable.');

    if (!capabilities.isWeb) {
      switch (capabilities.platform) {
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
          break;
      }
    }

    final destination = await file_selector.getSaveLocation(
      suggestedName: fileName,
      acceptedTypeGroups: [type],
    );
    if (destination == null) return false;
    await file_selector.XFile.fromData(
      bytes,
      mimeType: mimeType,
      name: fileName,
    ).saveTo(destination.path);
    return true;
  }
}
