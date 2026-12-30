import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';

import '../../../core/platform/platform_file_adapter.dart';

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

  bool get canSave => PlatformFileAdapter.current().canExport;

  Future<StudyArchive?> chooseAndRead() async {
    final file = await PlatformFileAdapter.current().openFile(jsonType);
    if (file == null) return null;
    return readFile(file);
  }

  static Future<StudyArchive> readFile(XFile file) async {
    if (!file.name.toLowerCase().endsWith('.json')) {
      throw const FormatException('Select a SwordNote JSON archive.');
    }
    final length = await file.length();
    if (length <= 0 || length > StudyArchive.maxBytes) {
      throw const FormatException('Archive is empty or exceeds 80 MiB.');
    }
    final out = BytesBuilder(copy: false);
    await for (final piece in file.openRead()) {
      if (out.length + piece.length > StudyArchive.maxBytes) {
        throw const FormatException('Archive exceeds 80 MiB.');
      }
      out.add(piece);
    }
    if (out.length != length) {
      throw const FormatException('File changed during reading.');
    }
    return compute(StudyArchive.parse, out.takeBytes());
  }

  Future<bool> save(StudyArchive archive, String name) async {
    return PlatformFileAdapter.current().saveBytes(
      fileName: name,
      bytes: archive.bytes,
      mimeType: 'application/json',
      type: jsonType,
    );
  }
}
