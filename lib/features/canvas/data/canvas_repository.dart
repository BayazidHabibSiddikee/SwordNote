import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';

import '../models/canvas_note.dart';
import '../models/study_content.dart';
import '../../science_lab/formula_snapshot.dart';

class CanvasRepository {
  Future<Database>? _database;

  Future<Database> get database => _database ??= _openDatabase();

  Future<Database> _openDatabase() async {
    final databasePath = path.join(await getDatabasesPath(), 'swordnote.db');
    return openDatabase(
      databasePath,
      version: 6,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE canvas_notes (
            id TEXT PRIMARY KEY,
            owner_user_id TEXT,
            title TEXT NOT NULL,
            strokes_json TEXT NOT NULL,
            elements_json TEXT NOT NULL DEFAULT '[]',
            flashcards_json TEXT NOT NULL DEFAULT '[]',
            recognized_text TEXT NOT NULL DEFAULT '',
            thumbnail_path TEXT,
            created_at INTEGER NOT NULL,
            updated_at INTEGER NOT NULL
          )
        ''');
        await _createFormulaPins(db);
        await _createStudyContent(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute(
            'ALTER TABLE canvas_notes ADD COLUMN owner_user_id TEXT',
          );
        }
        if (oldVersion < 3) {
          await db.execute(
            "ALTER TABLE canvas_notes ADD COLUMN recognized_text TEXT NOT NULL DEFAULT ''",
          );
        }
        if (oldVersion < 4) {
          await db.execute(
            "ALTER TABLE canvas_notes ADD COLUMN flashcards_json TEXT NOT NULL DEFAULT '[]'",
          );
        }
        if (oldVersion < 5) await _createFormulaPins(db);
        if (oldVersion < 6) await _createStudyContent(db);
      },
    );
  }

  static Future<void> _createFormulaPins(Database db) async {
    await db.execute('''CREATE TABLE IF NOT EXISTS note_formula_pins (
      id TEXT PRIMARY KEY,
      note_id TEXT NOT NULL,
      owner_user_id TEXT,
      payload TEXT NOT NULL,
      created_at INTEGER NOT NULL
    )''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS note_formula_pins_note ON note_formula_pins(note_id, created_at)',
    );
  }

  Future<List<SavedFormulaPin>> listFormulaPins(
    String noteId,
    String? ownerId,
  ) async {
    final rows = await (await database).rawQuery(
      '''
      SELECT p.id, p.payload, p.created_at FROM note_formula_pins p
      JOIN canvas_notes n ON n.id = p.note_id
      WHERE p.note_id = ? AND p.owner_user_id IS n.owner_user_id
        AND (n.owner_user_id IS NULL OR n.owner_user_id = ?)
      ORDER BY p.created_at DESC, p.id DESC
      LIMIT 101
    ''',
      [noteId, ownerId],
    );
    return rows
        .map(
          (r) => SavedFormulaPin(
            id: r['id'] as String,
            payload: r['payload'] as String,
            createdAt: DateTime.fromMillisecondsSinceEpoch(
              r['created_at'] as int,
            ),
          ),
        )
        .toList(growable: false);
  }

  Future<String?> _requireVisibleNote(
    Transaction tx,
    String noteId,
    String? ownerId,
  ) async {
    final rows = await tx.query(
      'canvas_notes',
      columns: ['owner_user_id'],
      where: 'id = ? AND (owner_user_id IS NULL OR owner_user_id = ?)',
      whereArgs: [noteId, ownerId],
      limit: 1,
    );
    if (rows.isEmpty)
      throw StateError('Save or open a visible notebook first.');
    return rows.single['owner_user_id'] as String?;
  }

  Future<void> saveFormulaPin(
    String noteId,
    String? ownerId,
    FormulaSnapshot snapshot,
  ) async {
    // Check the serialized representation at the persistence boundary too.
    final payload = FormulaSnapshot.decode(snapshot.encode()).encode();
    await (await database).transaction((tx) async {
      final noteOwner = await _requireVisibleNote(tx, noteId, ownerId);
      final count =
          Sqflite.firstIntValue(
            await tx.rawQuery(
              'SELECT COUNT(*) FROM note_formula_pins WHERE note_id = ? AND owner_user_id IS ?',
              [noteId, noteOwner],
            ),
          ) ??
          0;
      if (count >= 100)
        throw StateError(
          'This notebook has 100 saved formulas. Remove one before adding another.',
        );
      await tx.insert('note_formula_pins', {
        'id': CanvasNote.createId(),
        'note_id': noteId,
        'owner_user_id': noteOwner,
        'payload': payload,
        'created_at': DateTime.now().millisecondsSinceEpoch,
      });
    });
  }

  Future<void> removeFormulaPin(
    String noteId,
    String? ownerId,
    String pinId,
  ) async {
    await (await database).transaction((tx) async {
      final noteOwner = await _requireVisibleNote(tx, noteId, ownerId);
      await tx.delete(
        'note_formula_pins',
        where: 'note_id = ? AND id = ? AND owner_user_id IS ?',
        whereArgs: [noteId, pinId, noteOwner],
      );
    });
  }

  static Future<void> _createStudyContent(Database db) async {
    await db.execute('''CREATE TABLE IF NOT EXISTS note_study_content (
      note_id TEXT NOT NULL,
      owner_scope TEXT NOT NULL,
      payload TEXT NOT NULL,
      PRIMARY KEY(note_id, owner_scope)
    )''');
  }

  static String _ownerScope(String? owner) =>
      owner == null ? 'guest' : 'account:$owner';

  static const _joinStudyContent = '''
    SELECT n.*, s.payload AS study_payload
    FROM canvas_notes n
    LEFT JOIN note_study_content s ON s.note_id = n.id
      AND s.owner_scope = CASE WHEN n.owner_user_id IS NULL THEN 'guest'
        ELSE 'account:' || n.owner_user_id END
  ''';

  Future<void> saveStudyContent(
    String noteId,
    String? ownerId,
    StudyContent study,
  ) async {
    final payload = study.encode();
    if (StudyContent.decode(payload).unavailable)
      throw const FormatException('Invalid study content.');
    await (await database).transaction((tx) async {
      final noteOwner = await _requireVisibleNote(tx, noteId, ownerId);
      final scope = _ownerScope(noteOwner);
      final existing = await tx.query(
        'note_study_content',
        columns: ['payload'],
        where: 'note_id = ? AND owner_scope = ?',
        whereArgs: [noteId, scope],
        limit: 1,
      );
      if (existing.isNotEmpty &&
          StudyContent.decode(existing.single['payload']).unavailable) {
        throw StateError(
          'Existing study data is unavailable; it has not been overwritten.',
        );
      }
      await tx.insert('note_study_content', {
        'note_id': noteId,
        'owner_scope': scope,
        'payload': payload,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    });
  }

  Future<void> save(CanvasNote note) async {
    await (await database).transaction((tx) async {
      // The existing sync flow may explicitly claim device drafts on sign-in.
      // Claim only their local pins; never move pins between account owners.
      if (note.ownerUserId != null) {
        final drafts = await tx.query(
          'canvas_notes',
          columns: ['id'],
          where: 'id = ? AND owner_user_id IS NULL',
          whereArgs: [note.id],
          limit: 1,
        );
        if (drafts.isNotEmpty) {
          await tx.update(
            'note_formula_pins',
            {'owner_user_id': note.ownerUserId},
            where: 'note_id = ? AND owner_user_id IS NULL',
            whereArgs: [note.id],
          );
          await tx.update(
            'note_study_content',
            {'owner_scope': _ownerScope(note.ownerUserId)},
            where: "note_id = ? AND owner_scope = 'guest'",
            whereArgs: [note.id],
            conflictAlgorithm: ConflictAlgorithm.ignore,
          );
        }
      }
      await tx.insert(
        'canvas_notes',
        note.toRow(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
  }

  Future<CanvasNote?> getById(String id) async {
    final rows = await (await database).rawQuery(
      '$_joinStudyContent WHERE n.id = ? LIMIT 1',
      [id],
    );
    return rows.isEmpty ? null : CanvasNote.fromRow(rows.single);
  }

  Future<List<CanvasNote>> listNotes() async {
    final rows = await (await database).rawQuery(
      '$_joinStudyContent ORDER BY n.updated_at DESC',
    );
    return rows.map(CanvasNote.fromRow).toList(growable: false);
  }

  Future<List<CanvasNote>> listNotesForUser(String userId) async {
    final rows = await (await database).rawQuery(
      '$_joinStudyContent WHERE n.owner_user_id = ? ORDER BY n.updated_at DESC',
      [userId],
    );
    return rows.map(CanvasNote.fromRow).toList(growable: false);
  }

  Future<void> updateRecognizedText(String noteId, String text) async {
    await (await database).update(
      'canvas_notes',
      {'recognized_text': text},
      where: 'id = ?',
      whereArgs: [noteId],
    );
  }
}
