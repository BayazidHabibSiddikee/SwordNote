import 'study_source.dart';

/// An immutable citation snapshot and the student's explicitly reviewed draft.
/// Source IDs are deliberately not serialized: restored archives remap IDs.
class SavedSourceQuestion {
  SavedSourceQuestion._({
    required this.sourceTitle,
    required this.origin,
    required this.digest,
    required this.start,
    required this.end,
    required this.quote,
    required this.reviewed,
  }) {
    final page = RegExp(
      r'^PDF page ([0-9]+) of ([0-9]+); PDF SHA-256: [0-9a-f]{64}; (.+)$',
    ).firstMatch(origin);
    final number = int.tryParse(page?.group(1) ?? '');
    final count = int.tryParse(page?.group(2) ?? '');
    if (sourceTitle.trim().isEmpty ||
        sourceTitle.length > 120 ||
        origin.length > 160 ||
        number == null ||
        count == null ||
        number < 1 ||
        count < number ||
        count > 300 ||
        (!RegExp(r'\.pdf$', caseSensitive: false).hasMatch(page!.group(3)!) &&
            !page.group(3)!.endsWith('…')) ||
        RegExp(r'[\x00-\x1f\x7f]').hasMatch(sourceTitle) ||
        RegExp(r'[\x00-\x1f\x7f]').hasMatch(origin) ||
        quote.contains('\r') ||
        !RegExp(r'^[0-9a-f]{64}$').hasMatch(digest) ||
        start < 1 ||
        end < start ||
        end > StudySourceDraft.maxLines ||
        end - start + 1 > 20 ||
        quote.split('\n').length != end - start + 1 ||
        quote.trim().isEmpty ||
        quote.length > 4000 ||
        reviewed.trim().isEmpty ||
        reviewed.length > 4000 ||
        reviewed.contains('□') ||
        [
          sourceTitle,
          origin,
          quote,
          reviewed,
        ].any((s) => RegExp(r'[\x00-\x08\x0b\x0c\x0e-\x1f\x7f]').hasMatch(s))) {
      throw const FormatException(
        'Choose a saved PDF question and review its complete text.',
      );
    }
  }
  final String sourceTitle, origin, digest, quote, reviewed;
  final int start, end;
  String get anchor => start == end ? 'Line $start' : 'Lines $start–$end';
  String get title {
    final value = 'PDF question: $sourceTitle';
    return value.length <= 100 ? value : value.substring(0, 100);
  }

  String get text =>
      'Source: $sourceTitle\nOrigin: $origin\n$anchor (extracted PDF text)\n'
      'SHA-256: $digest\n\nExact excerpt:\n$quote\n\nReviewed question:\n$reviewed';

  factory SavedSourceQuestion.fromSource(
    StudySource source,
    SourceAnnotation excerpt,
    String reviewed,
  ) {
    if (!source.draft.isPdfPage || source.id.startsWith('temporary-')) {
      throw const FormatException(
        'Save the PDF page as a notebook source first.',
      );
    }
    excerpt.studyText(source);
    return SavedSourceQuestion._(
      sourceTitle: source.draft.title,
      origin: source.draft.origin,
      digest: source.draft.digest,
      start: excerpt.start,
      end: excerpt.end,
      quote: excerpt.quote,
      reviewed: reviewed,
    );
  }

  Map<String, Object> toJson() => {
    'sourceTitle': sourceTitle,
    'origin': origin,
    'digest': digest,
    'start': start,
    'end': end,
    'quote': quote,
    'reviewed': reviewed,
  };
  factory SavedSourceQuestion.fromJson(Object? json) {
    if (json is! Map ||
        json.length != 7 ||
        json['sourceTitle'] is! String ||
        json['origin'] is! String ||
        json['digest'] is! String ||
        json['start'] is! int ||
        json['end'] is! int ||
        json['quote'] is! String ||
        json['reviewed'] is! String) {
      throw const FormatException('Invalid saved PDF question.');
    }
    return SavedSourceQuestion._(
      sourceTitle: json['sourceTitle'] as String,
      origin: json['origin'] as String,
      digest: json['digest'] as String,
      start: json['start'] as int,
      end: json['end'] as int,
      quote: json['quote'] as String,
      reviewed: json['reviewed'] as String,
    );
  }
}
