import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/archive/domain/study_archive.dart';
import 'package:swordnote/features/canvas/models/canvas_note.dart';
import 'package:swordnote/features/canvas/models/study_content.dart';
import 'package:swordnote/features/science_lab/formula_engine.dart';
import 'package:swordnote/features/science_lab/formula_snapshot.dart';
import 'package:swordnote/features/sources/domain/study_source.dart';
import 'package:swordnote/features/study/domain/revision_planner.dart';

Map<String, List<ArchiveRow>> fixture() {
  final at = DateTime.utc(2026, 12, 23);
  final date = at.millisecondsSinceEpoch;
  final draft = StudySourceDraft.create(
    title: 'Lecture',
    origin: 'Textbook chapter 2',
    body: 'Force and mass\nF = mg\nExample',
  );
  final source = StudySource(id: 's', noteId: 'n1', draft: draft);
  final annotation = SourceAnnotation.create(
    source,
    id: 'a',
    start: 2,
    end: 2,
    comment: 'Newtonian model',
  );
  const card = CanvasFlashcard(front: 'Force?', back: 'F = mg');
  final progress = const ReviewProgress.newCard().rate(
    RecallRating.recalled,
    at,
  );
  final formula = FormulaSnapshot.capture(
    source: 'F=mg',
    model: FormulaParser().parse('F=mg').model!,
    values: {'m': 7.125, 'g': 8},
    axis: 'g',
    domainMin: 5,
    domainMax: 10,
  );
  final first = CanvasNote(
    id: 'n1',
    ownerUserId: 'account-secret',
    title: 'Physics',
    strokes: const [
      CanvasStroke(
        points: [CanvasPoint(x: 1.25, y: -2.5, timestamp: 42)],
        pressures: [.75],
        colorValue: 0xff000000,
        width: 2,
      ),
    ],
    diagrams: const [
      CanvasDiagram(
        title: 'Cell',
        assetPath: 'assets/images/biology_mitochondrion.png',
        x: 0,
        y: 0,
        width: 100,
        height: 100,
      ),
    ],
    flashcards: const [card],
    recognizedText: 'F = mg',
    createdAt: at,
    updatedAt: at,
  );
  final second = CanvasNote(
    id: 'n2',
    title: 'Engineering',
    strokes: const [],
    createdAt: at,
    updatedAt: at,
  );
  return {
    'canvas_notes': [
      {...first.toRow(), 'thumbnail_path': '/private/path/thumbnail.png'},
      second.toRow(),
    ],
    'note_formula_pins': [
      {
        'id': 'p',
        'note_id': 'n1',
        'owner_user_id': 'account-secret',
        'payload': formula.encode(),
        'created_at': date,
      },
    ],
    'note_study_content': [
      {
        'note_id': 'n1',
        'owner_scope': 'account:account-secret',
        'payload': StudyContent.create(
          [StudySection(title: 'Citation', text: annotation.studyText(source))],
          ['Physics', 'Engineering'],
        ).encode(),
      },
    ],
    'note_card_reviews': [
      {
        'note_id': 'n1',
        'owner_scope': 'account:account-secret',
        'card_key': reviewCardKey(card),
        'payload': progress.encode(),
      },
    ],
    'note_reading_sources': [
      {
        'id': 's',
        'note_id': 'n1',
        'owner_scope': 'account:account-secret',
        'title': draft.title,
        'origin': draft.origin,
        'body': draft.body,
        'digest': draft.digest,
        'created_at': date,
      },
    ],
    'note_source_annotations': [
      {
        'id': 'a',
        'source_id': 's',
        'digest': draft.digest,
        'start_line': 2,
        'end_line': 2,
        'quote': annotation.quote,
        'comment': annotation.comment,
        'created_at': date,
      },
    ],
    'study_projects': [
      {
        'id': 'proj',
        'owner_scope': 'account:account-secret',
        'title': 'Mechanics project',
      },
    ],
    'study_project_notes': [
      {'project_id': 'proj', 'note_id': 'n1'},
      {'project_id': 'proj', 'note_id': 'n2'},
    ],
    'study_note_links': [
      {
        'id': 'l',
        'owner_scope': 'account:account-secret',
        'source_id': 'n1',
        'target_id': 'n2',
        'relation': 'appliesTo',
      },
    ],
  };
}

Map<String, dynamic> rawArchive() =>
    jsonDecode(utf8.decode(StudyArchive.capture(fixture()).bytes))
        as Map<String, dynamic>;
Map row(Map data, String table, [int index = 0]) =>
    (data['tables'][table] as List)[index] as Map;

void main() {
  test(
    'complete roundtrip preserves learning data but remaps all local relations',
    () {
      final original = fixture();
      final archive = StudyArchive.capture(original);
      final encoded = utf8.decode(archive.bytes);
      expect(encoded, isNot(contains('account-secret')));
      expect(encoded, isNot(contains('/private/path')));
      expect(archive.counts['canvas_notes'], 2);
      final parsed = StudyArchive.parse(archive.bytes);
      int serial = 0;
      final restored = parsed.restoreRows(
        'new-owner',
        generateId: () => 'fresh${serial++}',
      );
      final note = CanvasNote.fromRow(restored['canvas_notes']!.first);
      expect(note.id, isNot('n1'));
      expect(note.ownerUserId, 'new-owner');
      expect(note.strokes.single.points.single.x, 1.25);
      expect(note.strokes.single.pressures, [.75]);
      expect(note.flashcards.single.back, 'F = mg');
      expect(
        note.diagrams.single.assetPath,
        'assets/images/biology_mitochondrion.png',
      );
      final pin = restored['note_formula_pins']!.single;
      expect(pin['note_id'], note.id);
      final formula = FormulaSnapshot.decode(pin['payload'] as String);
      expect(formula.model.evaluate(formula.values), 57);
      final typed = restored['note_study_content']!.single;
      expect(
        typed['payload'],
        original['note_study_content']!.single['payload'],
      );
      expect(
        StudyContent.decode(typed['payload']).sections.single.text,
        contains('Source ID: s'),
      );
      final review = restored['note_card_reviews']!.single;
      expect(review['card_key'], reviewCardKey(note.flashcards.single));
      expect(
        review['payload'],
        original['note_card_reviews']!.single['payload'],
      );
      expect(review['owner_scope'], 'account:new-owner');
      final source = StudySource.fromRow(
        restored['note_reading_sources']!.single,
      );
      expect(source.id, isNot('s'));
      expect(source.noteId, note.id);
      final annotation = SourceAnnotation.fromRow(
        restored['note_source_annotations']!.single,
        source,
      );
      expect(annotation.quote, 'F = mg');
      expect(annotation.digest, source.draft.digest);
      final project = restored['study_projects']!.single['id'];
      expect(
        restored['study_project_notes']!.map((r) => r['project_id']),
        everyElement(project),
      );
      final edge = restored['study_note_links']!.single;
      expect(edge['source_id'], note.id);
      expect(edge['target_id'], restored['canvas_notes']![1]['id']);
      expect(edge['relation'], 'appliesTo');
      expect(original['canvas_notes']!.first['id'], 'n1');
      // Each separate restore creates a separate independent copy.
      final guest = parsed.restoreRows(null);
      expect(guest['canvas_notes']!.first['id'], isNot(note.id));
      expect(guest['canvas_notes']!.first['owner_user_id'], isNull);
      expect(guest['note_card_reviews']!.single['owner_scope'], 'guest');
      expect(StudyArchive.capture(restored).counts, archive.counts);
    },
  );
  test('reject corruption, foreign records, unsupported versions and dangling links', () {
    final changes = <void Function(Map<String, dynamic>)>[
      (a) => a['version'] = 0,
      (a) => a['credentials'] = 'secret',
      (a) => a['tables']['unexpected'] = [],
      (a) => row(a, 'canvas_notes')['owner_user_id'] = 'injected',
      (a) => row(a, 'canvas_notes', 1)['id'] = 'n1',
      (a) => row(a, 'note_source_annotations')['quote'] = 'fabricated',
      (a) => row(a, 'note_reading_sources')['body'] = 'tampered',
      (a) => row(a, 'note_source_annotations')['source_id'] = 'missing',
      (a) => row(a, 'note_formula_pins')['payload'] = '{}',
      (a) => row(a, 'note_study_content')['payload'] = '{}',
      (a) => row(a, 'note_card_reviews')['payload'] = '{}',
      (a) => row(a, 'study_project_notes')['note_id'] = 'not-visible',
      (a) => row(a, 'study_note_links')['target_id'] = 'n1',
      (a) => row(a, 'study_note_links')['relation'] = 'execute',
      (a) => row(a, 'canvas_notes')['strokes_json'] =
          '[{"points":[],"colorValue":-1,"width":1}]',
      (a) => row(a, 'canvas_notes')['elements_json'] = '[{"title":"X","assetPath":"/secret","x":0,"y":0,"width":1,"height":1}]',
    ];
    for (final change in changes) {
      final data = rawArchive();
      change(data);
      expect(
        () => StudyArchive.parse(utf8.encode(jsonEncode(data))),
        throwsFormatException,
        reason: jsonEncode(data).substring(0, 64),
      );
    }
  });
  test('reject oversize or invalid bytes and ID generator collisions', () {
    expect(
      () => StudyArchive.parse(List.filled(StudyArchive.maxBytes + 1, 0)),
      throwsFormatException,
    );
    expect(() => StudyArchive.parse([0xff]), throwsFormatException);
    final a = StudyArchive.capture(fixture());
    expect(
      () => a.restoreRows(null, generateId: () => 'same'),
      throwsFormatException,
    );
  });
  test('empty snapshot remains valid and inserts no phantom data', () {
    final a = StudyArchive.capture({});
    expect(a.counts.values, everyElement(0));
    expect(a.restoreRows(null).values, everyElement(isEmpty));
  });

  test('version 1 archives remain importable without PDF records', () {
    final legacy = rawArchive();
    legacy['version'] = 1;
    (legacy['tables'] as Map).remove('note_pdf_documents');
    final restored = StudyArchive.parse(utf8.encode(jsonEncode(legacy)));
    expect(restored.counts['canvas_notes'], 2);
    expect(restored.counts['note_pdf_documents'], 0);
    expect(restored.restoreRows(null)['note_pdf_documents'], isEmpty);
  });
  test('version 3 saved PDFs import with empty page marks', () {
    final legacy = rawArchive();
    legacy['version'] = 3;
    final pdfBytes = Uint8List.fromList(utf8.encode('%PDF-1.4\n'));
    final pdfRows = (legacy['tables'] as Map)['note_pdf_documents'] as List;
    pdfRows.add({
      'id': 'pdf-old',
      'note_id': 'n1',
      'filename': 'lesson.pdf',
      'digest': sha256.convert(pdfBytes).toString(),
      'byte_length': pdfBytes.length,
      'page_count': 1,
      'last_page': 1,
      'bytes_base64': base64Encode(pdfBytes),
      'updated_at': DateTime.utc(2026, 12, 23).millisecondsSinceEpoch,
    });
    final restored = StudyArchive.parse(utf8.encode(jsonEncode(legacy)));
    final pdf = restored.restoreRows(null)['note_pdf_documents']!.single;
    expect(pdf['page_marks_json'], '[]');
  });
}
