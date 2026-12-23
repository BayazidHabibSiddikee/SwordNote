import 'dart:typed_data';

import 'package:android_file_picker/android_file_picker.dart';
import 'package:file_picker_darwin/file_picker_darwin.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';

import '../domain/study_archive.dart';

/// Explicit OS-chosen destinations only; never writes an arbitrary archive path.
class ArchiveFiles {
  const ArchiveFiles();
  static const jsonType = XTypeGroup(
    label: 'SwordNote study archive',
    extensions: ['json'],
    uniformTypeIdentifiers: ['public.json'],
    mimeTypes: ['application/json'],
  );

  bool get canSave =>
      !kIsWeb && defaultTargetPlatform != TargetPlatform.fuchsia;

  Future<StudyArchive?> chooseAndRead() async {
    final file = await openFile(acceptedTypeGroups: [jsonType]);
    if (file == null) return null;
    return readFile(file);
  }

  static Future<StudyArchive> readFile(XFile file) async {
    if (!file.name.toLowerCase().endsWith('.json')) {
      throw const FormatException('Select a SwordNote JSON archive.');
    }
    final length = await file.length();
    if (length <= 0 || length > StudyArchive.maxBytes) {
      throw const FormatException('Archive is empty or exceeds 16 MiB.');
    }
    final out = BytesBuilder(copy: false);
    await for (final piece in file.openRead()) {
      if (out.length + piece.length > StudyArchive.maxBytes) {
        throw const FormatException('Archive exceeds 16 MiB.');
      }
      out.add(piece);
    }
    if (out.length != length) {
      throw const FormatException('File changed during reading.');
    }
    return compute(StudyArchive.parse, out.takeBytes());
  }

  Future<bool> save(StudyArchive archive, String name) async {
    if (!canSave)
      throw UnsupportedError('Export not supported on this platform.');
    final bytes = archive.bytes;
    // Direct platform implementations avoid changing the validated maths
    // parser dependencies to satisfy an unrelated Linux D-Bus constraint.
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        final selected = await FilePickerAndroid().saveFile(
          fileName: name,
          bytes: bytes,
          mimeType: 'application/json',
        );
        return selected != null;
      case TargetPlatform.iOS:
      case TargetPlatform.macOS:
        final selected = await FilePickerDarwin().saveFile(
          fileName: name,
          bytes: bytes,
          mimeType: 'application/json',
        );
        return selected != null;
      case TargetPlatform.windows:
      case TargetPlatform.linux:
        final selected = await getSaveLocation(
          suggestedName: name,
          acceptedTypeGroups: [jsonType],
        );
        if (selected == null) return false;
        await XFile.fromData(
          bytes,
          mimeType: 'application/json',
          name: name,
        ).saveTo(selected.path);
        return true;
      case TargetPlatform.fuchsia:
        throw UnsupportedError('Export not supported on this platform.');
    }
  }
}
