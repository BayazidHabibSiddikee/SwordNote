import 'dart:convert';

import '../../sources/domain/saved_source_question.dart';

class StudySection {
  const StudySection({required this.title, required this.text})
    : question = null;
  StudySection.savedQuestion(SavedSourceQuestion value)
    : title = value.title,
      text = value.text,
      question = value;
  final String title, text;
  final SavedSourceQuestion? question;
}

/// A whole-editor save was based on an older local notebook snapshot.
/// The actual saved version remains intact and can be reviewed explicitly.
class StudyContentConflict extends StateError {
  StudyContentConflict(this.current)
    : super('Study content changed in another editor.');
  final StudyContent current;
}

class StudyContent {
  const StudyContent.empty()
    : sections = const [],
      subjects = const [],
      unavailable = false;
  const StudyContent._unavailable()
    : sections = const [],
      subjects = const [],
      unavailable = true;
  StudyContent._(this.sections, this.subjects) : unavailable = false;

  static const maxSections = 20,
      maxTitle = 100,
      maxSectionText = 10000,
      maxTotalText = 40000,
      maxSubjects = 12,
      maxSubjectLength = 32,
      maxPayload = 280000;

  final List<StudySection> sections;
  final List<String> subjects;
  final bool unavailable;

  factory StudyContent.create(
    List<StudySection> sections,
    List<String> subjects,
  ) {
    if (sections.length > maxSections ||
        sections.any(
          (s) => s.title.length > maxTitle || s.text.length > maxSectionText,
        ) ||
        sections.fold<int>(
              0,
              (sum, s) => sum + s.title.length + s.text.length,
            ) >
            maxTotalText) {
      throw const FormatException(
        'Study sections exceed the local storage limit.',
      );
    }
    final labels = <String>[];
    final keys = <String>{};
    for (final raw in subjects) {
      final value = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
      if (value.isEmpty || value.length > maxSubjectLength) {
        throw const FormatException(
          'Subject labels must contain 1–32 characters.',
        );
      }
      if (keys.add(value.toLowerCase())) labels.add(value);
    }
    if (labels.length > maxSubjects)
      throw const FormatException('Choose up to 12 subjects.');
    return StudyContent._(
      List.unmodifiable(sections),
      List.unmodifiable(labels),
    );
  }

  String get searchableText =>
      sections.map((s) => '${s.title}\n${s.text}').join('\n');
  String encode() {
    if (unavailable)
      throw const FormatException('Saved study content is unavailable.');
    final payload = jsonEncode({
      'version': sections.any((s) => s.question != null) ? 2 : 1,
      'sections': [
        for (final s in sections)
          {
            'title': s.title,
            'text': s.text,
            if (s.question != null) 'question': s.question!.toJson(),
          },
      ],
      'subjects': subjects,
    });
    if (payload.length > maxPayload)
      throw const FormatException('Study content is too large.');
    return payload;
  }

  static StudyContent decode(Object? payload) {
    if (payload == null) return const StudyContent.empty();
    try {
      if (payload is! String || payload.length > maxPayload)
        throw const FormatException('Invalid content');
      final data = jsonDecode(payload);
      if (data is! Map<String, dynamic> ||
          (data['version'] != 1 && data['version'] != 2) ||
          data['sections'] is! List ||
          data['subjects'] is! List) {
        throw const FormatException('Unsupported content');
      }
      final sections = <StudySection>[];
      for (final item in data['sections'] as List) {
        if (item is! Map ||
            item['title'] is! String ||
            item['text'] is! String) {
          throw const FormatException('Invalid section');
        }
        if (item.containsKey('question')) {
          if (data['version'] != 2 || item.length != 3) {
            throw const FormatException('Invalid saved question section.');
          }
          final question = SavedSourceQuestion.fromJson(item['question']);
          if (item['title'] != question.title ||
              item['text'] != question.text) {
            throw const FormatException('Saved question citation has changed.');
          }
          sections.add(StudySection.savedQuestion(question));
        } else {
          sections.add(
            StudySection(
              title: item['title'] as String,
              text: item['text'] as String,
            ),
          );
        }
      }
      if (data['version'] == 2 && !sections.any((s) => s.question != null)) {
        throw const FormatException('Unsupported content');
      }
      final subjects = <String>[];
      for (final item in data['subjects'] as List) {
        if (item is! String) throw const FormatException('Invalid subject');
        subjects.add(item);
      }
      return StudyContent.create(sections, subjects);
    } on FormatException {
      return const StudyContent._unavailable();
    }
  }
}
