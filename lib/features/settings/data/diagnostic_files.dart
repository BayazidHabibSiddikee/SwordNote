import 'dart:convert';
import 'dart:typed_data';

import 'package:android_file_picker/android_file_picker.dart';
import 'package:file_picker_darwin/file_picker_darwin.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final diagnosticFilesProvider = Provider<DiagnosticFiles>(
  (_) => const DiagnosticFiles(),
);

class DiagnosticFiles {
  const DiagnosticFiles();
  Future<bool> save(String json) async {
    final bytes = Uint8List.fromList(utf8.encode(json));
    const name = 'SwordNote-handwriting-diagnostics.json';
    if (kIsWeb) throw UnsupportedError('Use a supported mobile device.');
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return await FilePickerAndroid().saveFile(
              fileName: name,
              bytes: bytes,
              mimeType: 'application/json',
            ) !=
            null;
      case TargetPlatform.iOS:
        return await FilePickerDarwin().saveFile(
              fileName: name,
              bytes: bytes,
              mimeType: 'application/json',
            ) !=
            null;
      default:
        throw UnsupportedError('Use a supported mobile device.');
    }
  }
}
