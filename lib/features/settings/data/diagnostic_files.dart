import 'dart:convert';
import 'dart:typed_data';

import 'package:android_file_picker/android_file_picker.dart';
import 'package:file_picker_darwin/file_picker_darwin.dart';
import 'package:flutter/foundation.dart';
import 'package:file_selector/file_selector.dart';

import '../domain/handwriting_diagnostics.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

final diagnosticFilesProvider = Provider<DiagnosticFiles>(
  (_) => const DiagnosticFiles(),
);

class DiagnosticFiles {
  const DiagnosticFiles();
  static const maxBytes = 16 * 1024 * 1024;
  static const jsonType = XTypeGroup(
    label: 'Handwriting diagnostics JSON',
    extensions: ['json'],
    mimeTypes: ['application/json'],
    uniformTypeIdentifiers: ['public.json'],
  );
  bool get canUseFiles =>
      !kIsWeb && defaultTargetPlatform != TargetPlatform.fuchsia;

  Future<DiagnosticSession?> chooseAndRead() async {
    if (!canUseFiles) throw UnsupportedError('File import is unavailable.');
    final file = await openFile(acceptedTypeGroups: [jsonType]);
    if (file == null) return null;
    return readFile(file);
  }

  static Future<DiagnosticSession> readFile(XFile file) async {
    if (!file.name.toLowerCase().endsWith('.json'))
      throw const FormatException('Select a diagnostics JSON file.');
    final size = await file.length();
    if (size <= 0 || size > maxBytes)
      throw const FormatException(
        'Diagnostic file is empty or exceeds 16 MiB.',
      );
    final out = BytesBuilder(copy: false);
    await for (final chunk in file.openRead()) {
      if (out.length + chunk.length > maxBytes)
        throw const FormatException('Diagnostic file exceeds 16 MiB.');
      out.add(chunk);
    }
    if (out.length != size)
      throw const FormatException('File changed while reading.');
    return DiagnosticSession.fromJson(utf8.decode(out.takeBytes()));
  }

  Future<bool> save(String json) async {
    final bytes = Uint8List.fromList(utf8.encode(json));
    const name = 'SwordNote-handwriting-diagnostics.json';
    if (!canUseFiles) throw UnsupportedError('File export is unavailable.');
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
      case TargetPlatform.linux:
      case TargetPlatform.windows:
      case TargetPlatform.macOS:
        final selected = await getSaveLocation(
          suggestedName: name,
          acceptedTypeGroups: [jsonType],
        );
        if (selected == null) return false;
        await XFile.fromData(
          bytes,
          name: name,
          mimeType: 'application/json',
        ).saveTo(selected.path);
        return true;
      case TargetPlatform.fuchsia:
        throw UnsupportedError('File export is unavailable.');
    }
  }
}
