import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';

import '../models/canvas_note.dart';

class CanvasRepository {
  Future<Database>? _database;

  Future<Database> get database => _database ??= _openDatabase();

  Future<Database> _openDatabase() async {
    final databasePath = path.join(await getDatabasesPath(), 'swordnote.db');
    return openDatabase(
      databasePath,
      version: 2,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE canvas_notes (
            id TEXT PRIMARY KEY,
            owner_user_id TEXT,
            title TEXT NOT NULL,
            strokes_json TEXT NOT NULL,
            elements_json TEXT NOT NULL DEFAULT '[]',
            thumbnail_path TEXT,
            created_at INTEGER NOT NULL,
            updated_at INTEGER NOT NULL
          )
        ''');
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute(
            'ALTER TABLE canvas_notes ADD COLUMN owner_user_id TEXT',
          );
        }
      },
    );
  }

  Future<void> save(CanvasNote note) async {
    await (await database).insert(
      'canvas_notes',
      note.toRow(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<CanvasNote?> getById(String id) async {
    final rows = await (await database).query(
      'canvas_notes',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    return rows.isEmpty ? null : CanvasNote.fromRow(rows.single);
  }

  Future<List<CanvasNote>> listNotes() async {
    final rows = await (await database).query(
      'canvas_notes',
      orderBy: 'updated_at DESC',
    );
    return rows.map(CanvasNote.fromRow).toList(growable: false);
  }
}
