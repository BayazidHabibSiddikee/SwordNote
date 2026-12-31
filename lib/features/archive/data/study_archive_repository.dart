import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'dart:typed_data';

import 'package:sqflite/sqflite.dart';

import '../../sources/domain/saved_pdf.dart';
import '../../sources/data/pdf_bookshelf_repository.dart';
import '../domain/study_archive.dart';

/// Uses the existing notebook database and one transaction for a consistent
/// saved snapshot or a complete restore. Never migrates or replaces rows.
class StudyArchiveRepository {
  const StudyArchiveRepository(this.database);
  final Future<Database> database;

  // Each projection is explicitly allowlisted. Guest drafts are visible to
  // signed-in users under the existing notebook rules; account rows are not
  // visible to guests or a different account. Projects are profile-specific.
  static const noteAccess = '(n.owner_user_id IS NULL OR n.owner_user_id=?)';
  static const noteScope =
      "CASE WHEN n.owner_user_id IS NULL THEN 'guest' ELSE 'account:' || n.owner_user_id END";
  static const queries = <String, String>{
    'canvas_notes':
        '''
      SELECT n.id,n.title,n.strokes_json,n.elements_json,n.flashcards_json,
             n.recognized_text,n.recognized_text_source,
             n.created_at,n.updated_at
      FROM canvas_notes n WHERE $noteAccess
    ''',
    'note_formula_pins':
        '''
      SELECT p.id,p.note_id,p.payload,p.created_at
      FROM note_formula_pins p JOIN canvas_notes n ON n.id=p.note_id
      WHERE p.owner_user_id IS n.owner_user_id AND $noteAccess
    ''',
    'note_study_content':
        '''
      SELECT s.note_id,s.payload
      FROM note_study_content s JOIN canvas_notes n ON n.id=s.note_id
      WHERE s.owner_scope=$noteScope AND $noteAccess
    ''',
    'note_card_reviews':
        '''
      SELECT r.note_id,r.card_key,r.payload
      FROM note_card_reviews r JOIN canvas_notes n ON n.id=r.note_id
      WHERE r.owner_scope=$noteScope AND $noteAccess
    ''',
    'note_reading_sources':
        '''
      SELECT s.id,s.note_id,s.title,s.origin,s.body,s.digest,s.created_at
      FROM note_reading_sources s JOIN canvas_notes n ON n.id=s.note_id
      WHERE s.owner_scope=$noteScope AND $noteAccess
    ''',
    'note_source_annotations':
        '''
      SELECT a.id,a.source_id,a.digest,a.start_line,a.end_line,a.quote,a.comment,a.created_at
      FROM note_source_annotations a JOIN note_reading_sources s ON s.id=a.source_id
      JOIN canvas_notes n ON n.id=s.note_id
      WHERE s.owner_scope=$noteScope AND $noteAccess
    ''',
    'study_projects': '''
      SELECT id,title FROM study_projects WHERE owner_scope=?
    ''',
    'study_project_notes':
        '''
      SELECT m.project_id,m.note_id
      FROM study_project_notes m JOIN study_projects p ON p.id=m.project_id
      JOIN canvas_notes n ON n.id=m.note_id
      WHERE p.owner_scope=? AND $noteAccess
    ''',
    'study_note_links': '''
      SELECT l.id,l.source_id,l.target_id,l.relation
      FROM study_note_links l JOIN canvas_notes s ON s.id=l.source_id
      JOIN canvas_notes t ON t.id=l.target_id
      WHERE l.owner_scope=? AND (s.owner_user_id IS NULL OR s.owner_user_id=?)
        AND (t.owner_user_id IS NULL OR t.owner_user_id=?)
    ''',
  };

  Future<StudyArchive> capture(String? ownerId) async {
    final scope = ownerId == null ? 'guest' : 'account:$ownerId';
    final archive = await (await database).transaction((tx) async {
      final snapshot = <String, List<ArchiveRow>>{};
      var totalRows = 0, totalBytes = 0;
      for (final entry in queries.entries) {
        final args = switch (entry.key) {
          'study_projects' => [scope],
          'study_project_notes' => [scope, ownerId],
          'study_note_links' => [scope, ownerId, ownerId],
          _ => [ownerId],
        };
        // Budget the selected cells before loading them into Dart. The final
        // JSON byte cap also counts escaping/format overhead.
        final size = StudyArchive.columns[entry.key]!
            .map((c) => 'COALESCE(length(CAST($c AS BLOB)),0)')
            .join('+');
        final estimate = (await tx.rawQuery(
          'SELECT COUNT(*) AS n,COALESCE(SUM($size),0) AS bytes FROM (${entry.value})',
          args,
        )).single;
        totalRows += estimate['n'] as int;
        totalBytes += estimate['bytes'] as int;
        if (totalRows > StudyArchive.maxRows ||
            totalBytes > StudyArchive.maxBytes ||
            (entry.key == 'canvas_notes' &&
                (estimate['n'] as int) > StudyArchive.maxNotes)) {
          throw const FormatException(
            'Saved collection exceeds the archive size limit. No records were omitted.',
          );
        }
        snapshot[entry.key] = await tx.rawQuery(entry.value, args);
      }
      final pdfRows = await tx.rawQuery(
        '''
        SELECT d.id,d.note_id,d.filename,d.digest,d.byte_length,d.page_count,
               d.last_page,d.updated_at
        FROM note_pdf_documents d JOIN canvas_notes n ON n.id=d.note_id
        WHERE d.owner_scope=? AND $noteAccess
        ORDER BY d.id
      ''',
        [scope, ownerId],
      );
      totalRows += pdfRows.length;
      var projectedPdfBytes = 0;
      for (final row in pdfRows) {
        final length = row['byte_length'] as int;
        projectedPdfBytes += ((length + 2) ~/ 3) * 4;
      }
      if (totalRows > StudyArchive.maxRows ||
          totalBytes + projectedPdfBytes + pdfRows.length * 512 >
              StudyArchive.maxBytes) {
        throw const FormatException(
          'Saved collection exceeds the archive size limit. No records were omitted.',
        );
      }
      snapshot['note_pdf_documents'] = [];
      for (final row in pdfRows) {
        final metadata = SavedPdf.fromRow(row);
        final bytes = await _readPdf(tx, metadata);
        snapshot['note_pdf_documents']!.add({
          ...row,
          'bytes_base64': base64Encode(bytes),
          'page_marks_json': jsonEncode(await tx.query(
            'note_pdf_page_marks',
            columns: ['page', 'marks_json', 'updated_at'],
            where: 'document_id=?', whereArgs: [metadata.id],
            orderBy: 'page',
          )),
        });
      }
      return StudyArchive.capture(snapshot);
    });
    await validate(archive);
    return archive;
  }

  Future<void> validate(StudyArchive archive) =>
      _verifyImages(archive.restoreRows(null)['canvas_notes']!);

  Future<void> restore(StudyArchive archive, String? ownerId) async {
    final rows = archive.restoreRows(ownerId);
    await _verifyImages(rows['canvas_notes']!);
    await (await database).transaction((tx) async {
      final incomingPdfBytes = rows['note_pdf_documents']!.fold<int>(
        0,
        (total, row) => total + (row['byte_length'] as int),
      );
      final existingPdfBytes =
          (await tx.rawQuery(
                'SELECT COALESCE(SUM(byte_length),0) AS total FROM note_pdf_documents',
              )).single['total']
              as int;
      if (existingPdfBytes + incomingPdfBytes >
          PdfBookshelfRepository.maxTotalBytes) {
        throw StateError(
          'PDF bookshelf storage limit reached. Remove a saved copy first.',
        );
      }
      for (final table in StudyArchive.columns.keys) {
        for (final row in rows[table]!) {
          if (table == 'note_pdf_documents') {
            final bytes = base64Decode(row['bytes_base64'] as String);
            final document = <String, Object?>{
              for (final entry in row.entries)
                if (entry.key != 'bytes_base64' &&
                    entry.key != 'page_marks_json') entry.key: entry.value,
              'owner_scope': ownerId == null ? 'guest' : 'account:$ownerId',
            };
            await tx.insert(
              'note_pdf_documents',
              document,
              conflictAlgorithm: ConflictAlgorithm.abort,
            );
            for (
              var offset = 0, part = 0;
              offset < bytes.length;
              offset += PdfBookshelfRepository.chunkBytes, part++
            ) {
              await tx.insert('note_pdf_chunks', {
                'document_id': row['id'],
                'part': part,
                'encoded': base64Encode(
                  bytes.sublist(
                    offset,
                    math.min(
                      offset + PdfBookshelfRepository.chunkBytes,
                      bytes.length,
                    ),
                  ),
                ),
              });
            }
            for (final mark in jsonDecode(row['page_marks_json'] as String) as List) {
              await tx.insert('note_pdf_page_marks', {
                'document_id': row['id'],
                ...Map<String, Object?>.from(mark as Map),
              });
            }
            continue;
          }
          // Abort, not replace or ignore, including in the unlikely event of
          // a generated key collision. Any insert failure rolls back all.
          await tx.insert(
            table,
            row,
            conflictAlgorithm: ConflictAlgorithm.abort,
          );
        }
      }
    });
  }

  static Future<Uint8List> _readPdf(Transaction tx, SavedPdf metadata) async {
    final count =
        (metadata.byteLength + PdfBookshelfRepository.chunkBytes - 1) ~/
        PdfBookshelfRepository.chunkBytes;
    final rows = await tx.query(
      'note_pdf_chunks',
      where: 'document_id=?',
      whereArgs: [metadata.id],
      orderBy: 'part',
    );
    if (rows.length != count) {
      throw const FormatException('Saved PDF chunk count mismatch.');
    }
    final out = BytesBuilder(copy: false);
    for (var part = 0; part < count; part++) {
      final row = rows[part];
      if (row['part'] != part) {
        throw const FormatException('Saved PDF chunk is missing.');
      }
      final expected = math.min(
        PdfBookshelfRepository.chunkBytes,
        metadata.byteLength - out.length,
      );
      final encoded = row['encoded'] as String;
      if (encoded.length != ((expected + 2) ~/ 3) * 4) {
        throw const FormatException('Saved PDF chunk size mismatch.');
      }
      final decoded = base64Decode(encoded);
      if (decoded.length != expected) {
        throw const FormatException('Invalid saved PDF chunk.');
      }
      out.add(decoded);
    }
    return StoredPdf(metadata, out.takeBytes()).bytes;
  }

  static Future<void> _verifyImages(List<ArchiveRow> notes) async {
    for (final note in notes) {
      for (final diagram
          in jsonDecode(note['elements_json'] as String) as List) {
        final encoded = (diagram as Map)['imageBase64'];
        if (encoded == null) continue;
        final codec = await ui.instantiateImageCodec(
          base64Decode(encoded as String),
        );
        try {
          if (codec.frameCount != 1) {
            throw const FormatException(
              'Only single-frame diagram images are supported.',
            );
          }
          final frame = await codec.getNextFrame();
          frame.image.dispose();
        } finally {
          codec.dispose();
        }
      }
    }
  }
}
