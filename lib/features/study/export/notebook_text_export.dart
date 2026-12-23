import 'dart:convert';
import 'dart:typed_data';

import '../../canvas/models/study_content.dart';

/// A plain-text, student-selected extract, not a backup or executable document.
class NotebookTextExport {
  const NotebookTextExport._(this.text);
  final String text;

  Uint8List get bytes => Uint8List.fromList(utf8.encode(text));

  static NotebookTextExport create({
    required String noteTitle,
    required StudyContent content,
    required Set<int> selected,
    required bool includeTitle,
    required bool includeSubjects,
  }) {
    if (content.unavailable ||
        selected.isEmpty ||
        selected.any((i) => i < 0 || i >= content.sections.length)) {
      throw const FormatException('Choose valid typed study sections.');
    }
    final out = StringBuffer('SwordNote study extract\n');
    if (includeTitle) out.writeln('Notebook: $noteTitle');
    if (includeSubjects && content.subjects.isNotEmpty) {
      out.writeln('Subjects: ${content.subjects.join(', ')}');
    }
    for (var i = 0; i < content.sections.length; i++) {
      if (!selected.contains(i)) continue;
      final section = content.sections[i];
      out.writeln(
        '\n--- ${section.title.isEmpty ? 'Untitled section' : section.title} ---',
      );
      out.writeln(section.text);
    }
    return NotebookTextExport._(out.toString());
  }

  /// A fixed, path-safe filename that does not disclose the notebook title.
  static String filename(DateTime now) {
    final stamp = now
        .toUtc()
        .toIso8601String()
        .replaceAll(':', '')
        .replaceAll('-', '')
        .split('.')
        .first;
    return 'SwordNote-study-$stamp-UTC.txt';
  }
}
