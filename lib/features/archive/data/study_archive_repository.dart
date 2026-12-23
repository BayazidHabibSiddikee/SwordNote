import 'dart:convert';
import 'dart:ui' as ui;

import 'package:sqflite/sqflite.dart';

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
             n.recognized_text,n.created_at,n.updated_at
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
      for (final table in StudyArchive.columns.keys) {
        for (final row in rows[table]!) {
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
