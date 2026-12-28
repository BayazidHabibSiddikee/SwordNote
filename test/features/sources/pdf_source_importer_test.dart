import 'dart:ui';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:swordnote/features/sources/data/pdf_source_importer.dart';
import 'package:swordnote/features/sources/domain/study_source.dart';

import 'pdf_fixture.dart';
import '../../features/science_lab/written_solve_problem_test.dart' show solve;

import 'package:swordnote/features/science_lab/written_solve_problem.dart';

import '../integration/learning_workspace_test.dart' show openHost, makeNote;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('real PDFium extracted question yields checked root with exact page citation', () async {
    final session = await openStudyPdfBytes(
      filename: 'algebra.pdf',
      bytes: realStudyPdf(solvingQuestion: true),
      initialize: () => pdfrxInitialize(),
    );
    addTearDown(session.close);
    final page = await session.readPage(1);
    final source = StudySource(
      id: 'pdf-question',
      noteId: 'n',
      draft: page.source!,
    );
    final line = source.lines.singleWhere((line) => line.text.contains('2x+3'));
    final selected = SourceAnnotation.create(
      source,
      id: 'question',
      start: line.number,
      end: line.number,
      comment: '',
    );
    expect(selected.quote.trim(), 'solve 2x+3=x+7');
    expect(selected.studyText(source), contains(session.pdfDigest));
    final question = WrittenSolveProblem.tryParse(selected.quote)!;
    expect(solve(question).solutions.single.value, closeTo(4, 1e-10));
    expect(page.preview, isNotNull);
    final layout = page.markLayout;
    expect(layout, isNotNull);
    final bounds = layout!.lines[line.number]!;
    expect(bounds.top, greaterThan(.1));
    expect(bounds.top, lessThan(.2));
    expect(layout.select(bounds.inflate(.005), page.source!), (
      line.number,
      line.number,
    ));
    expect(
      layout.select(const Rect.fromLTRB(.7, .7, .9, .9), page.source!),
      isNull,
    );
    final blank = await session.readPage(3);
    expect(blank.markLayout, isNull);
  });
  test('actual PDFium extracts separate physical pages and renders PNG; blank is not fabricated', () async {
    final bytes = realStudyPdf();
    final session = await openStudyPdfBytes(
      filename: 'lecture.pdf',
      bytes: bytes,
      initialize: () => pdfrxInitialize(),
    );
    addTearDown(session.close);
    expect(session.pageCount, 3);
    expect(session.pdfDigest, sha256.convert(bytes).toString());
    final first = await session.readPage(1), second = await session.readPage(2);
    expect(first.number, 1);
    expect(first.source!.body, contains('Physics on page one'));
    expect(first.source!.body, isNot(contains('Chemistry on page two')));
    expect(second.source!.body, contains('Chemistry on page two'));
    expect(second.source!.body, isNot(contains('Physics on page one')));
    expect(second.source!.origin, contains('PDF page 2 of 3'));
    expect(second.source!.origin, contains(session.pdfDigest));
    expect(second.preview, isNotNull, reason: second.previewIssue);
    expect(second.preview!.take(8), [137, 80, 78, 71, 13, 10, 26, 10]);
    final s = StudySource(id: 'pdfpage', noteId: 'n', draft: second.source!);
    final line = s.lines.firstWhere((l) => l.text.contains('Chemistry'));
    final a = SourceAnnotation.create(
      s,
      id: 'quote',
      start: line.number,
      end: line.number,
      comment: 'Study this page',
    );
    expect(a.studyText(s), contains('PDF page 2 of 3'));
    expect(a.quote, contains('Chemistry on page two'));
    expect((await session.readPage(3)).source, isNull);
    await expectLater(session.readPage(4), throwsFormatException);
  });
  test(
    'invalid PDF header, size, filename and malformed PDF are rejected',
    () async {
      await expectLater(
        openStudyPdfBytes(filename: 'fake.pdf', bytes: Uint8List(30)),
        throwsFormatException,
      );
      await expectLater(
        openStudyPdfBytes(filename: 'wrong.txt', bytes: realStudyPdf()),
        throwsFormatException,
      );
      await expectLater(
        openStudyPdfBytes(
          filename: 'large.pdf',
          bytes: Uint8List(maxPdfBytes + 1),
        ),
        throwsFormatException,
      );
      await expectLater(
        openStudyPdfBytes(
          filename: 'broken.pdf',
          bytes: Uint8List.fromList([37, 80, 68, 70, 45, 32]),
          initialize: () => pdfrxInitialize(),
        ),
        throwsFormatException,
      );
    },
  );
  test('page metadata bounds and source row roundtrip retain distinct original and text digest', () {
    final digest = sha256.convert(realStudyPdf()).toString();
    final draft = StudySourceDraft.fromPdfPage(
      filename: '/private/path/lecture.pdf',
      page: 2,
      pageCount: 3,
      pdfDigest: digest,
      extractedText: 'One\r\nTwo',
    );
    expect(draft.origin, contains('PDF page 2 of 3'));
    expect(draft.origin, isNot(contains('/private')));
    expect(draft.body, 'One\nTwo');
    final source = StudySource.fromRow({
      'id': 'p',
      'note_id': 'n',
      'title': draft.title,
      'origin': draft.origin,
      'body': draft.body,
      'digest': draft.digest,
    });
    expect(source.draft.origin, draft.origin);
    expect(source.draft.digest, isNot(digest));
    expect(
      () => StudySourceDraft.fromPdfPage(
        filename: 'a.pdf',
        page: 4,
        pageCount: 3,
        pdfDigest: digest,
        extractedText: 'x',
      ),
      throwsFormatException,
    );
  });
  test('real PDF page and exact citation survive local database and portable archive restore', () async {
    final session = await openStudyPdfBytes(
      filename: 'lecture.pdf',
      bytes: realStudyPdf(),
      initialize: () => pdfrxInitialize(),
    );
    addTearDown(session.close);
    final page = (await session.readPage(2)).source!;
    final repo = await openHost();
    await repo.save(makeNote('pdf-note', 'PDF study', 'alice'));
    final source = await repo.addReadingSource('pdf-note', 'alice', page);
    final lines = source.lines;
    final line = lines.firstWhere((l) => l.text.contains('Chemistry'));
    final a = await repo.saveSourceAnnotation(
      'pdf-note',
      source.id,
      'alice',
      line.number,
      line.number,
      'Review',
    );
    final text = a.studyText(source);
    expect(text, contains('PDF page 2 of 3'));
    expect(text, contains('extracted PDF text'));
    expect(text, contains(session.pdfDigest));
    final backup = await repo.archive.capture('alice');
    await repo.archive.restore(backup, 'bob');
    final note = (await repo.listNotesForUser('bob')).single;
    final restored = (await repo.listReadingSources(note.id, 'bob')).single;
    final restoredQuote = (await repo.listSourceAnnotations(
      note.id,
      restored.id,
      'bob',
    )).single;
    expect(restored.draft.digest, page.digest);
    expect(restored.draft.origin, page.origin);
    expect(restoredQuote.quote, a.quote);
    expect(restoredQuote.studyText(restored), contains(session.pdfDigest));
  });
}
