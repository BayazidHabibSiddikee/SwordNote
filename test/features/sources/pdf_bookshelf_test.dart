import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:swordnote/features/sources/domain/saved_pdf.dart';
import 'package:swordnote/features/sources/data/pdf_source_importer.dart';

import '../integration/learning_workspace_test.dart' show openHost, makeNote;
import 'pdf_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('real PDF bytes persist, deduplicate, resume, reopen and retain citation on copy removal', () async {
    final repo = await openHost();
    await repo.save(makeNote('note', 'Study', 'alice'));
    final import = await openStudyPdfBytes(
      filename: 'lecture.pdf',
      bytes: realStudyPdf(),
      initialize: () => pdfrxInitialize(),
    );
    final input = import.copyForBookshelf();
    await import.close();
    final shelf = repo.pdfBookshelf;
    final entry = await shelf.save('note', 'alice', input);
    expect((await shelf.save('note', 'alice', input)).id, entry.id);
    const marks = '[{"color":4280542902,"width":0.0032,"points":[[0.1,0.2],[0.3,0.4]]}]';
    await shelf.savePageMarks('note', 'alice', entry.id, 2, marks);
    expect(await shelf.pageMarks('note', 'alice', entry.id, 2), marks);
    await expectLater(
      shelf.savePageMarks(
        'note', 'alice', entry.id, 2,
        '[{"color":1,"width":0.2,"points":[[0,0],[1,1]]}]',
      ),
      throwsFormatException,
    );
    await expectLater(
      shelf.savePageMarks('note', 'alice', entry.id, 4, marks),
      throwsFormatException,
    );
    await shelf.position('note', 'alice', entry.id, 2);
    final copy = await shelf.read('note', 'alice', entry.id);
    expect(copy.metadata.lastPage, 2);
    expect(copy.bytes, realStudyPdf());
    final session = await openStudyPdfBytes(
      filename: copy.metadata.filename,
      bytes: copy.bytes,
      initialize: () => pdfrxInitialize(),
    );
    final page = await session.readPage(copy.metadata.lastPage);
    expect(page.source!.body, contains('Chemistry on page two'));
    expect(session.pdfDigest, entry.digest);
    final source = await repo.addReadingSource('note', 'alice', page.source!);
    final line = source.lines.firstWhere((l) => l.text.contains('Chemistry'));
    final annotation = await repo.saveSourceAnnotation(
      'note',
      source.id,
      'alice',
      line.number,
      line.number,
      'Review page',
    );
    await session.close();
    await expectLater(shelf.list('note', 'bob'), throwsStateError);
    await expectLater(
      shelf.position('note', 'bob', entry.id, 1),
      throwsStateError,
    );
    await expectLater(shelf.remove('note', 'bob', entry.id), throwsStateError);
    await expectLater(
      shelf.position('note', 'alice', entry.id, 4),
      throwsFormatException,
    );
    final archive = await repo.archive.capture('alice');
    await repo.host.executeCommand(
      "CREATE TRIGGER reject_pdf_chunk BEFORE INSERT ON note_pdf_chunks BEGIN SELECT RAISE(ABORT,'test PDF disk failure'); END",
    );
    await expectLater(repo.archive.restore(archive, 'bob'), throwsStateError);
    expect(await repo.listNotesForUser('bob'), isEmpty);
    expect(
      (await repo.host.rawQuery(
        "SELECT COUNT(*) AS n FROM note_pdf_documents WHERE owner_scope='account:bob'",
      )).single['n'],
      0,
    );
    await repo.host.executeCommand('DROP TRIGGER reject_pdf_chunk');
    await repo.archive.restore(archive, 'bob');
    final copied = (await repo.listNotesForUser('bob')).single;
    final copiedPdfs = await shelf.list(copied.id, 'bob');
    expect(copiedPdfs, hasLength(1));
    expect(copiedPdfs.single.lastPage, 2);
    expect(
      await shelf.pageMarks('note', 'alice', entry.id, 2),
      marks,
    );
    expect(
      await shelf.pageMarks(copied.id, 'bob', copiedPdfs.single.id, 2),
      marks,
    );
    expect(
      (await shelf.read(copied.id, 'bob', copiedPdfs.single.id)).bytes,
      realStudyPdf(),
    );
    expect(
      (await repo.listReadingSources(copied.id, 'bob')).single.draft.origin,
      source.draft.origin,
    );
    final restored = (await repo.listReadingSources(copied.id, 'bob')).single;
    expect(
      (await repo.listSourceAnnotations(
        copied.id,
        restored.id,
        'bob',
      )).single.quote,
      annotation.quote,
    );
    await shelf.remove('note', 'alice', entry.id);
    expect(await shelf.list('note', 'alice'), isEmpty);
    expect(
      (await repo.host.rawQuery(
        'SELECT COUNT(*) AS n FROM note_pdf_page_marks WHERE document_id=?',
        [entry.id],
      )).single['n'],
      0,
    );
    expect(
      (await repo.listReadingSources('note', 'alice')).single.id,
      source.id,
    );
    expect(
      (await repo.listSourceAnnotations(
        'note',
        source.id,
        'alice',
      )).single.quote,
      annotation.quote,
    );
  });

  test(
    'chunked storage is bounded, guest claim scoped, corrupt data refused',
    () async {
      final repo = await openHost();
      await repo.save(makeNote('guest', 'Guest', null));
      final shelf = repo.pdfBookshelf;
      final bytes = Uint8List(450000)..setAll(0, realStudyPdf());
      final input = SavedPdfInput(
        filename: 'large.pdf',
        pageCount: 3,
        bytes: bytes,
      );
      final saved = await shelf.save('guest', null, input);
      expect((await shelf.read('guest', null, saved.id)).bytes, bytes);
      expect(
        (await repo.host.rawQuery(
          'SELECT COUNT(*) AS n FROM note_pdf_chunks WHERE document_id=?',
          [saved.id],
        )).single['n'],
        3,
      );
      await repo.save(makeNote('guest', 'Claimed', 'alice'), claimGuest: true);
      expect((await shelf.list('guest', 'alice')).single.id, saved.id);
      await expectLater(shelf.read('guest', null, saved.id), throwsStateError);
      await repo.host.update(
        'note_pdf_chunks',
        {'encoded': 'AAAA'},
        where: 'document_id=? AND part=0',
        whereArgs: [saved.id],
      );
      await expectLater(
        shelf.read('guest', 'alice', saved.id),
        throwsFormatException,
      );
      await expectLater(
        shelf.save('guest', 'alice', input),
        throwsFormatException,
      );
      await shelf.remove('guest', 'alice', saved.id);
      expect(
        (await repo.host.rawQuery(
          'SELECT COUNT(*) AS n FROM note_pdf_chunks WHERE document_id=?',
          [saved.id],
        )).single['n'],
        0,
      );
    },
  );
  test('document limit is enforced without discarding saved copies', () async {
    final repo = await openHost();
    await repo.save(makeNote('n', 'Study', 'alice'));
    final shelf = repo.pdfBookshelf;
    SavedPdfInput input(int i) => SavedPdfInput(
      filename: 'doc$i.pdf',
      pageCount: 3,
      bytes: Uint8List.fromList([...realStudyPdf(), i]),
    );
    for (var i = 0; i < 4; i++) {
      await shelf.save('n', 'alice', input(i));
    }
    await expectLater(shelf.save('n', 'alice', input(4)), throwsStateError);
    expect((await shelf.list('n', 'alice')).length, 4);
  });
}
