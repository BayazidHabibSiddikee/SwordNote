import 'package:file_selector/file_selector.dart' as file_selector;
import 'package:flutter/foundation.dart';

import 'platform_capabilities.dart';
import 'native_file_save_stub.dart'
    if (dart.library.io) 'native_file_save_io.dart' as native;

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
      final saved = await native.saveNativeFile(
        platform: capabilities.platform,
        fileName: fileName,
        bytes: bytes,
        mimeType: mimeType,
      );
      if (saved != null) return saved;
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
