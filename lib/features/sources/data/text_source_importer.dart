import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';

import '../../../core/platform/platform_file_adapter.dart';
import '../domain/study_source.dart';

/// Only opens a user-selected text file. Reads are bounded and never uploaded.
Future<StudySourceDraft?> pickLocalStudyText() async {
  const group = XTypeGroup(
    label: 'Study text',
    extensions: ['txt', 'md'],
    mimeTypes: ['text/plain', 'text/markdown'],
    uniformTypeIdentifiers: [
      'public.plain-text',
      'net.daringfireball.markdown',
    ],
  );
  final file = await PlatformFileAdapter.current().openFile(group);
  if (file == null) return null;
  return readLocalStudyText(file);
}

Future<StudySourceDraft> readLocalStudyText(XFile file) async {
  final length = await file.length();
  if (length <= 0 || length > StudySourceDraft.maxBytes)
    throw const FormatException('Text file is empty or too large.');
  final data = BytesBuilder(copy: false);
  await for (final bytes in file.openRead(0, length)) {
    if (data.length + bytes.length > StudySourceDraft.maxBytes)
      throw const FormatException('Text file exceeds size limit.');
    data.add(bytes);
  }
  if (data.length != length || await file.length() != length) {
    throw const FormatException(
      'Text changed while importing. Select the file again.',
    );
  }
  return StudySourceDraft.fromFile(
    filename: file.name,
    bytes: data.takeBytes(),
  );
}
