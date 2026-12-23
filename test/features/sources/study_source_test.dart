import 'dart:convert';
import 'dart:typed_data';
import 'package:file_selector/file_selector.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/sources/data/text_source_importer.dart';
import 'package:swordnote/features/sources/domain/study_source.dart';

void main() {
  test('line search retains original indexes and exact range quotes', () {
    final draft = StudySourceDraft.create(
      title: 'Lecture',
      origin: 'My notes',
      body: 'Heading\r\nFirst line\r\n  F = mg\nLast',
    );
    final source = StudySource(id: 'source', noteId: 'n', draft: draft);
    expect(source.search('F = MG').single.number, 3);
    expect(source.quote(2, 3), 'First line\n  F = mg');
    final a = SourceAnnotation.create(
      source,
      id: 'a',
      start: 2,
      end: 3,
      comment: 'Explain weight.',
    );
    final text = a.studyText(source);
    expect(text, contains('Lines 2–3'));
    expect(text, contains('First line\n  F = mg'));
    expect(text, contains(draft.digest));
    expect(text, contains('My annotation:\nExplain weight.'));
    expect(() => source.quote(0, 3), throwsFormatException);
    expect(() => source.quote(4, 2), throwsFormatException);
    expect(() => source.quote(1, 5), throwsFormatException);
  });

  test('real text file bytes import, strict format and provenance', () async {
    final file = XFile.fromData(
      Uint8List.fromList(utf8.encode('\uFEFFtitle\r\nbody')),
      path: 'class.md',
      name: 'class.md',
      mimeType: 'text/plain',
    );
    final draft = await readLocalStudyText(file);
    expect(draft.body, 'title\nbody');
    expect(draft.origin, 'Imported file: class.md');
    expect(
      StudySourceDraft.fromFile(
        filename: '/private/path/study.txt',
        bytes: utf8.encode('valid'),
      ).origin,
      'Imported file: study.txt',
    );
    expect(
      () => StudySourceDraft.fromFile(
        filename: 'report.pdf',
        bytes: utf8.encode('fake text'),
      ),
      throwsFormatException,
    );
    expect(
      () => StudySourceDraft.fromFile(filename: 'x.txt', bytes: [0xff]),
      throwsFormatException,
    );
    expect(
      () => StudySourceDraft.fromFile(filename: 'x.txt', bytes: [0, 1]),
      throwsFormatException,
    );
    expect(
      () => StudySourceDraft.create(title: 't', origin: 'o', body: 'x' * 12001),
      throwsFormatException,
    );
  });

  test('corrupt source digest or annotation quote cannot create citation', () {
    final draft = StudySourceDraft.create(
      title: 't',
      origin: 'pasted',
      body: 'a\nb\nc',
    );
    final row = {
      'id': 's',
      'note_id': 'n',
      'title': draft.title,
      'origin': draft.origin,
      'body': draft.body,
      'digest': draft.digest,
    };
    final source = StudySource.fromRow(row);
    expect(
      () => StudySource.fromRow({...row, 'body': 'edited'}),
      throwsFormatException,
    );
    final annotation = SourceAnnotation.fromRow({
      'id': 'z',
      'source_id': 's',
      'digest': draft.digest,
      'start_line': 2,
      'end_line': 3,
      'quote': 'b\nc',
      'comment': 'comment',
    }, source);
    expect(annotation.quote, 'b\nc');
    expect(
      () => SourceAnnotation.fromRow({
        'id': 'z',
        'source_id': 's',
        'digest': draft.digest,
        'start_line': 2,
        'end_line': 3,
        'quote': 'fake',
        'comment': 'comment',
      }, source),
      throwsFormatException,
    );
    final other = StudySource(id: 't', noteId: 'n', draft: draft);
    expect(() => annotation.studyText(other), throwsFormatException);
  });
}
