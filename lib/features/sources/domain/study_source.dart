import 'dart:convert';

import 'package:crypto/crypto.dart';

class StudySourceDraft {
  StudySourceDraft._(this.title, this.origin, this.body, this.digest);
  final String title, origin, body, digest;
  bool get isPdfPage =>
      RegExp(r'^PDF page [0-9]+ of [0-9]+; PDF SHA-256: [0-9a-f]{64}; ')
          .hasMatch(origin);
  bool get isPdfImageOcr => isPdfPage && origin.contains('; OCR: ');
  static const maxText = 120000,
      maxLines = 5000,
      maxLine = 12000,
      maxBytes = 480000;

  factory StudySourceDraft.create({
    required String title,
    required String origin,
    required String body,
  }) {
    final name = title.trim();
    final from = origin.trim();
    final text = body.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    if (name.isEmpty ||
        name.length > 120 ||
        from.isEmpty ||
        from.length > 160 ||
        RegExp(r'[\x00-\x1f\x7f]').hasMatch(name) ||
        RegExp(r'[\x00-\x1f\x7f]').hasMatch(from)) {
      throw const FormatException(
        'Use a source title (1–120 characters) and origin (1–160).',
      );
    }
    if (text.trim().isEmpty ||
        text.length > maxText ||
        RegExp(r'[\x00-\x08\x0b\x0c\x0e-\x1f\x7f]').hasMatch(text)) {
      throw const FormatException(
        'Choose nonempty, bounded plain text without binary controls.',
      );
    }
    final lines = text.split('\n');
    if (lines.length > maxLines || lines.any((line) => line.length > maxLine)) {
      throw const FormatException(
        'Use at most 5000 lines and 12000 characters per line.',
      );
    }
    return StudySourceDraft._(
      name,
      from,
      text,
      sha256.convert(utf8.encode(text)).toString(),
    );
  }

  /// A separately saved page from a real PDF extraction. Keep original file
  /// provenance in the existing immutable origin string; the body digest
  /// remains the digest of the extracted line text, not the PDF file.
  static StudySourceDraft fromPdfPage({
    required String filename,
    required int page,
    required int pageCount,
    required String pdfDigest,
    required String extractedText,
  }) {
    if (page < 1 ||
        pageCount < page ||
        pageCount > 300 ||
        !RegExp(r'^[0-9a-f]{64}$').hasMatch(pdfDigest)) {
      throw const FormatException('Invalid PDF page provenance.');
    }
    final name = filename.split(RegExp(r'[/\\]')).last;
    if (!RegExp(r'\.pdf$', caseSensitive: false).hasMatch(name) ||
        RegExp(r'[\x00-\x1f\x7f]').hasMatch(name)) {
      throw const FormatException('Select a valid PDF filename.');
    }
    final prefix = 'PDF page $page of $pageCount; PDF SHA-256: $pdfDigest; ';
    final available = 160 - prefix.length;
    final safeName = name.length > available
        ? '${name.substring(0, available - 1)}…'
        : name;
    return StudySourceDraft.create(
      title: '$safeName · page $page',
      origin: '$prefix$safeName',
      body: extractedText,
    );
  }

  /// A reviewed page-image OCR candidate with the same immutable PDF
  /// provenance as extracted page text. OCR remains explicitly labeled.
  static StudySourceDraft fromPdfImageOcr({
    required String filename,
    required int page,
    required int pageCount,
    required String pdfDigest,
    required String recognizedText,
  }) {
    if (page < 1 ||
        pageCount < page ||
        pageCount > 300 ||
        !RegExp(r'^[0-9a-f]{64}$').hasMatch(pdfDigest)) {
      throw const FormatException('Invalid PDF page provenance.');
    }
    final name = filename.split(RegExp(r'[/\\]')).last;
    if (!RegExp(r'\.pdf$', caseSensitive: false).hasMatch(name) ||
        RegExp(r'[\x00-\x1f\x7f]').hasMatch(name)) {
      throw const FormatException('Select a valid PDF filename.');
    }
    final prefix = 'PDF page $page of $pageCount; PDF SHA-256: $pdfDigest; ';
    const ocrPrefix = 'OCR: ';
    final available = 160 - prefix.length - ocrPrefix.length;
    if (available < 2) {
      throw const FormatException('PDF page provenance is too long.');
    }
    final safeName = name.length > available
        ? '${name.substring(0, available - 1)}…'
        : name;
    return StudySourceDraft.create(
      title: '$safeName · page $page OCR',
      origin: '$prefix$ocrPrefix$safeName',
      body: recognizedText,
    );
  }

  static StudySourceDraft fromFile({
    required String filename,
    required List<int> bytes,
  }) {
    // Keep just the visible file name, never an absolute path.
    final name = filename.split(RegExp(r'[/\\]')).last;
    if (!RegExp(r'\.(txt|md)$', caseSensitive: false).hasMatch(name)) {
      throw const FormatException(
        'Only .txt and .md files are supported. PDF files are not read here.',
      );
    }
    if (bytes.isEmpty || bytes.length > maxBytes)
      throw const FormatException('Text file too large or empty.');
    var text = utf8.decode(bytes, allowMalformed: false);
    if (text.startsWith('\uFEFF')) text = text.substring(1);
    final title = name.length <= 120 ? name : name.substring(0, 120);
    if (name.length > 140)
      throw const FormatException('File name is too long.');
    return StudySourceDraft.create(
      title: title,
      origin: 'Imported file: $name',
      body: text,
    );
  }
}

class StudyLine {
  const StudyLine(this.number, this.text);
  final int number;
  final String text;
}

class StudySource {
  StudySource({required this.id, required this.noteId, required this.draft})
    : lines = List.unmodifiable(
        draft.body.split('\n').indexed.map((p) => StudyLine(p.$1 + 1, p.$2)),
      );
  final String id, noteId;
  final StudySourceDraft draft;
  final List<StudyLine> lines;

  factory StudySource.fromRow(Map<String, Object?> row) {
    final source = StudySourceDraft.create(
      title: row['title'] as String,
      origin: row['origin'] as String,
      body: row['body'] as String,
    );
    if (source.digest != row['digest'])
      throw const FormatException('Original source integrity check failed.');
    return StudySource(
      id: row['id'] as String,
      noteId: row['note_id'] as String,
      draft: source,
    );
  }

  List<StudyLine> search(String query) {
    final q = query.trim().toLowerCase();
    return q.isEmpty
        ? lines
        : lines
              .where((line) => line.text.toLowerCase().contains(q))
              .toList(growable: false);
  }

  String quote(int start, int end) {
    if (start < 1 || end < start || end > lines.length || end - start + 1 > 20)
      throw const FormatException('Choose 1–20 valid source lines.');
    final quote = lines
        .sublist(start - 1, end)
        .map((line) => line.text)
        .join('\n');
    if (quote.length > 4000 || quote.trim().isEmpty)
      throw const FormatException(
        'Choose a nonempty excerpt of at most 4000 characters.',
      );
    return quote;
  }
}

class SourceAnnotation {
  const SourceAnnotation({
    required this.id,
    required this.sourceId,
    required this.digest,
    required this.start,
    required this.end,
    required this.quote,
    required this.comment,
  });
  final String id, sourceId, digest, quote, comment;
  final int start, end;

  static SourceAnnotation create(
    StudySource source, {
    required String id,
    required int start,
    required int end,
    required String comment,
  }) {
    if (comment.length > 2000)
      throw const FormatException(
        'Annotation commentary is limited to 2000 characters.',
      );
    return SourceAnnotation(
      id: id,
      sourceId: source.id,
      digest: source.draft.digest,
      start: start,
      end: end,
      quote: source.quote(start, end),
      comment: comment,
    );
  }

  factory SourceAnnotation.fromRow(
    Map<String, Object?> row,
    StudySource source,
  ) {
    final annotation = SourceAnnotation.create(
      source,
      id: row['id'] as String,
      start: row['start_line'] as int,
      end: row['end_line'] as int,
      comment: row['comment'] as String,
    );
    if (annotation.sourceId != row['source_id'] ||
        annotation.digest != row['digest'] ||
        annotation.quote != row['quote']) {
      throw const FormatException(
        'Annotation no longer matches original source.',
      );
    }
    return annotation;
  }

  String get anchor => start == end ? 'Line $start' : 'Lines $start–$end';
  String studyText(StudySource source) {
    if (source.id != sourceId ||
        source.draft.digest != digest ||
        source.quote(start, end) != quote) {
      throw const FormatException('Annotation does not match source.');
    }
    final provenance = source.draft.isPdfImageOcr
        ? ' (OCR text)'
        : source.draft.isPdfPage
        ? ' (extracted PDF text)'
        : '';
    return 'Source: ${source.draft.title}\nOrigin: ${source.draft.origin}\n$anchor$provenance · Source ID: $sourceId\nSHA-256: $digest\n\nExact excerpt:\n$quote\n\nMy annotation:\n$comment';
  }
}
