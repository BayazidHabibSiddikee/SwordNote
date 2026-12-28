import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../models/canvas_note.dart';
import '../domain/cloud_sync_review.dart';
import '../../archive/data/study_archive_repository.dart';
import '../models/study_content.dart';
import '../../study/domain/revision_planner.dart';
import '../../study/domain/recall_excerpt.dart';
import '../../projects/domain/study_projects.dart';
import '../../sources/domain/study_source.dart';
import '../../sources/domain/saved_source_question.dart';
import '../../sources/data/pdf_bookshelf_repository.dart';
import '../../science_lab/formula_snapshot.dart';
import 'package:swordnote/features/science_lab/vector_snapshot.dart';
import 'package:swordnote/features/science_lab/chemistry_snapshot.dart';
import '../../science_lab/experiment_snapshot.dart';
import '../../../core/storage/local_database.dart';

class CanvasRepository {
  CanvasRepository({this.databaseName = 'swordnote.db'});

  final String databaseName;
  Future<Database>? _database;

  Future<Database> get database => _database ??= _openDatabase();

  Future<void> close() async {
    final opened = _database;
    _database = null;
    if (opened != null) await (await opened).close();
  }

  StudyArchiveRepository get archive => StudyArchiveRepository(database);
  PdfBookshelfRepository get pdfBookshelf => PdfBookshelfRepository(database);

  Future<Database> _openDatabase() async {
    return openLocalDatabase(
      databaseName,
      options: OpenDatabaseOptions(
      version: 11,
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
        await _createCardReviews(db);
        await _createProjects(db);
        await _createReadingSources(db);
        await PdfBookshelfRepository.createTables(db);
        await _createCloudSyncBaselines(db);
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
        if (oldVersion < 7) await _createCardReviews(db);
        if (oldVersion < 8) await _createProjects(db);
        if (oldVersion < 9) await _createReadingSources(db);
        if (oldVersion < 10) await PdfBookshelfRepository.createTables(db);
        if (oldVersion < 11) await _createCloudSyncBaselines(db);
      },
      ),
    );
  }

  static Future<void> _createCloudSyncBaselines(Database db) async {
    await db.execute('''CREATE TABLE IF NOT EXISTS note_sync_baselines (
      note_id TEXT NOT NULL,
      owner_user_id TEXT NOT NULL,
      digest TEXT NOT NULL,
      PRIMARY KEY(note_id, owner_user_id)
    )''');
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
    await _saveVisualPin(noteId, ownerId, payload);
  }

  Future<void> saveVectorPin(
    String noteId,
    String? ownerId,
    VectorSnapshot snapshot,
  ) async {
    final payload = VectorSnapshot.decode(snapshot.encode()).encode();
    await _saveVisualPin(noteId, ownerId, payload);
  }

  Future<void> saveChemistryPin(
    String noteId,
    String? ownerId,
    ChemistrySnapshot snapshot,
  ) async {
    final payload = ChemistrySnapshot.decode(snapshot.encode()).encode();
    await _saveVisualPin(noteId, ownerId, payload);
  }

  Future<void> saveExperimentPin(
    String noteId, String? ownerId, ExperimentSnapshot snapshot,
  ) async {
    final payload = ExperimentSnapshot.decode(snapshot.encode()).encode();
    await _saveVisualPin(noteId, ownerId, payload);
  }

  Future<void> _saveVisualPin(String noteId, String? ownerId, String payload) async {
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
          'This notebook has 100 saved visualizations. Remove one before adding another.',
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
    StudyContent study, {
    required StudyContent expected,
  }) async {
    final payload = study.encode();
    final expectedPayload = expected.encode();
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
      final current = StudyContent.decode(existing.firstOrNull?['payload']);
      if (current.unavailable) {
        throw StateError(
          'Existing study data is unavailable; it has not been overwritten.',
        );
      }
      final currentPayload = current.encode();
      // Compare within this owner-scoped transaction. An exact repeat of an
      // already committed write is harmless, even if the response was lost.
      if (currentPayload == payload) return;
      if (currentPayload != expectedPayload) {
        throw StudyContentConflict(current);
      }
      await tx.insert('note_study_content', {
        'note_id': noteId,
        'owner_scope': scope,
        'payload': payload,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    });
  }

  /// Atomically append to the latest notebook text rather than overwriting
  /// another edit with a stale report-screen snapshot. Exact retry is safe.
  Future<StudyContent> appendStudySection(
    String noteId,
    String? ownerId,
    StudySection section,
  ) async => (await database).transaction((tx) async {
    final noteOwner = await _requireVisibleNote(tx, noteId, ownerId);
    if (section.question != null) {
      throw const FormatException('Use the saved source question path.');
    }
    return _appendStudySection(tx, noteId, noteOwner, section);
  });

  /// Validate the actual durable source in the same transaction as the append.
  Future<StudyContent> appendSourceQuestion(
    String noteId, String? ownerId, StudySource source,
    SourceAnnotation excerpt, String reviewed,
  ) async => (await database).transaction((tx) async {
    final noteOwner = await _requireVisibleNote(tx, noteId, ownerId);
    final stored = await _requireReadingSource(tx, noteId, source.id, ownerId);
    if (source.noteId != noteId || stored.draft.origin != source.draft.origin ||
        stored.draft.title != source.draft.title || stored.draft.digest != source.draft.digest) {
      throw const FormatException('Saved PDF source has changed.');
    }
    final question = SavedSourceQuestion.fromSource(stored, excerpt, reviewed);
    return _appendStudySection(tx, noteId, noteOwner, StudySection.savedQuestion(question));
  });

  Future<StudyContent> _appendStudySection(
    Transaction tx, String noteId, String? noteOwner, StudySection section,
  ) async {
    final scope = _ownerScope(noteOwner);
    final existing = await tx.query(
      'note_study_content',
      columns: ['payload'],
      where: 'note_id = ? AND owner_scope = ?',
      whereArgs: [noteId, scope],
      limit: 1,
    );
    final current = StudyContent.decode(existing.firstOrNull?['payload']);
    if (current.unavailable) {
      throw StateError('Existing study data is unavailable; it has not been overwritten.');
    }
    if (current.sections.any(
      (s) => s.title == section.title && s.text == section.text &&
          jsonEncode(s.question?.toJson()) == jsonEncode(section.question?.toJson()),
    )) return current;
    final updated = StudyContent.create([
      ...current.sections,
      section,
    ], current.subjects);
    final payload = updated.encode();
    if (StudyContent.decode(payload).unavailable)
      throw const FormatException('Invalid study content.');
    await tx.insert('note_study_content', {
      'note_id': noteId,
      'owner_scope': scope,
      'payload': payload,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    return updated;
  }

  static Future<void> _createCardReviews(Database db) async {
    await db.execute('''CREATE TABLE IF NOT EXISTS note_card_reviews (
      note_id TEXT NOT NULL,
      owner_scope TEXT NOT NULL,
      card_key TEXT NOT NULL,
      payload TEXT NOT NULL,
      PRIMARY KEY(note_id, owner_scope, card_key)
    )''');
  }

  Future<List<ReviewRecord>> listCardReviews(String? ownerId) async {
    final rows = await (await database).rawQuery(
      '''
      SELECT r.note_id, r.card_key, r.payload
      FROM note_card_reviews r JOIN canvas_notes n ON n.id=r.note_id
      WHERE r.owner_scope=CASE WHEN n.owner_user_id IS NULL THEN 'guest'
        ELSE 'account:' || n.owner_user_id END
      AND (n.owner_user_id IS NULL OR n.owner_user_id = ?)
    ''',
      [ownerId],
    );
    return rows
        .map(
          (r) => ReviewRecord(
            noteId: r['note_id'] as String,
            cardKey: r['card_key'] as String,
            progress: ReviewProgress.decode(r['payload']),
          ),
        )
        .toList(growable: false);
  }

  /// Append only the requested card to the current saved deck, never
  /// replacing other notebook fields or review history.
  Future<({List<CanvasFlashcard> cards, bool added})> appendExcerptCard(
    String noteId,
    String? ownerId,
    CanvasFlashcard card,
  ) async {
    RecallExcerpt.validateCard(card);
    return (await database).transaction((tx) async {
      await _requireVisibleNote(tx, noteId, ownerId);
      final rows = await tx.query(
        'canvas_notes',
        columns: ['flashcards_json'],
        where: 'id = ?',
        whereArgs: [noteId],
        limit: 1,
      );
      final raw = jsonDecode(rows.single['flashcards_json'] as String);
      if (raw is! List) throw const FormatException('Saved cards are invalid.');
      final cards = <CanvasFlashcard>[];
      for (final item in raw) {
        if (item is! Map<String, dynamic> ||
            item.length != 2 ||
            item['front'] is! String ||
            item['back'] is! String) {
          throw const FormatException('Saved cards are invalid.');
        }
        cards.add(CanvasFlashcard.fromJson(item));
      }
      if (cards.any((c) => c.front == card.front && c.back == card.back)) {
        return (cards: List<CanvasFlashcard>.unmodifiable(cards), added: false);
      }
      if (cards.length >= RecallExcerpt.maxCards) {
        throw const FormatException('This notebook already has 500 cards.');
      }
      cards.add(card);
      final count = await tx.update(
        'canvas_notes',
        {'flashcards_json': jsonEncode(cards.map((c) => c.toJson()).toList())},
        where: 'id = ?',
        whereArgs: [noteId],
      );
      if (count != 1) throw StateError('Notebook is unavailable.');
      return (cards: List<CanvasFlashcard>.unmodifiable(cards), added: true);
    });
  }

  Future<ReviewProgress> recordCardReview(
    String noteId,
    String? ownerId,
    CanvasFlashcard card,
    RecallRating rating,
    DateTime at,
  ) async {
    return (await database).transaction((tx) async {
      final owner = await _requireVisibleNote(tx, noteId, ownerId);
      final scope = _ownerScope(owner);
      final rows = await tx.query(
        'canvas_notes',
        where: 'id = ?',
        whereArgs: [noteId],
        limit: 1,
      );
      final note = CanvasNote.fromRow(rows.single);
      final key = reviewCardKey(card);
      if (!note.flashcards.any((c) => reviewCardKey(c) == key)) {
        throw StateError(
          'This study card no longer exists in the saved notebook.',
        );
      }
      final existing = await tx.query(
        'note_card_reviews',
        columns: ['payload'],
        where: 'note_id = ? AND owner_scope = ? AND card_key = ?',
        whereArgs: [noteId, scope, key],
        limit: 1,
      );
      final current = existing.isEmpty
          ? const ReviewProgress.newCard()
          : ReviewProgress.decode(existing.single['payload']);
      if (current == null)
        throw StateError(
          'Saved review history is unavailable; it has not been overwritten.',
        );
      final next = current.rate(rating, at);
      await tx.insert('note_card_reviews', {
        'note_id': noteId,
        'owner_scope': scope,
        'card_key': key,
        'payload': next.encode(),
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      return next;
    });
  }

  static Future<void> _createProjects(Database db) async {
    await db.execute('''CREATE TABLE IF NOT EXISTS study_projects (
      id TEXT PRIMARY KEY, owner_scope TEXT NOT NULL, title TEXT NOT NULL
    )''');
    await db.execute('''CREATE TABLE IF NOT EXISTS study_project_notes (
      project_id TEXT NOT NULL, note_id TEXT NOT NULL,
      PRIMARY KEY(project_id,note_id)
    )''');
    await db.execute('''CREATE TABLE IF NOT EXISTS study_note_links (
      id TEXT PRIMARY KEY, owner_scope TEXT NOT NULL,
      source_id TEXT NOT NULL, target_id TEXT NOT NULL, relation TEXT NOT NULL,
      UNIQUE(owner_scope,source_id,target_id,relation),
      CHECK (source_id <> target_id)
    )''');
  }

  Future<List<StudyProject>> listStudyProjects(String? ownerId) async {
    final scope = _ownerScope(ownerId);
    return (await database).transaction((tx) async {
      final projects = await tx.query(
        'study_projects',
        where: 'owner_scope = ?',
        whereArgs: [scope],
        orderBy: 'title COLLATE NOCASE,id',
      );
      final members = await tx.rawQuery(
        '''
        SELECT m.project_id,m.note_id FROM study_project_notes m
        JOIN study_projects p ON p.id=m.project_id
        JOIN canvas_notes n ON n.id=m.note_id
        WHERE p.owner_scope=? AND (n.owner_user_id IS NULL OR n.owner_user_id=?)
      ''',
        [scope, ownerId],
      );
      final byProject = <String, List<String>>{};
      for (final member in members) {
        (byProject[member['project_id'] as String] ??= []).add(
          member['note_id'] as String,
        );
      }
      return projects
          .map(
            (row) => StudyProject(
              id: row['id'] as String,
              title: row['title'] as String,
              noteIds: byProject[row['id'] as String] ?? const [],
            ),
          )
          .toList(growable: false);
    });
  }

  Future<void> _requireProject(
    Transaction tx,
    String id,
    String? ownerId,
  ) async {
    final rows = await tx.query(
      'study_projects',
      columns: ['id'],
      where: 'id = ? AND owner_scope = ?',
      whereArgs: [id, _ownerScope(ownerId)],
      limit: 1,
    );
    if (rows.isEmpty) throw StateError('Project unavailable in this profile.');
  }

  Future<void> createStudyProject(String? ownerId, String title) async {
    final validated = StudyProject.validateTitle(title);
    await (await database).insert('study_projects', {
      'id': CanvasNote.createId(),
      'owner_scope': _ownerScope(ownerId),
      'title': validated,
    });
  }

  Future<void> renameStudyProject(
    String id,
    String? ownerId,
    String title,
  ) async {
    final validated = StudyProject.validateTitle(title);
    await (await database).transaction((tx) async {
      await _requireProject(tx, id, ownerId);
      await tx.update(
        'study_projects',
        {'title': validated},
        where: 'id = ? AND owner_scope = ?',
        whereArgs: [id, _ownerScope(ownerId)],
      );
    });
  }

  Future<void> deleteStudyProject(String id, String? ownerId) async {
    await (await database).transaction((tx) async {
      await _requireProject(tx, id, ownerId);
      await tx.delete(
        'study_project_notes',
        where: 'project_id = ?',
        whereArgs: [id],
      );
      await tx.delete(
        'study_projects',
        where: 'id = ? AND owner_scope = ?',
        whereArgs: [id, _ownerScope(ownerId)],
      );
    });
  }

  Future<void> addStudyProjectNote(
    String id,
    String? ownerId,
    String noteId,
  ) async {
    await (await database).transaction((tx) async {
      await _requireProject(tx, id, ownerId);
      await _requireVisibleNote(tx, noteId, ownerId);
      await tx.insert('study_project_notes', {
        'project_id': id,
        'note_id': noteId,
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
    });
  }

  Future<void> removeStudyProjectNote(
    String id,
    String? ownerId,
    String noteId,
  ) async {
    await (await database).transaction((tx) async {
      await _requireProject(tx, id, ownerId);
      await tx.delete(
        'study_project_notes',
        where: 'project_id = ? AND note_id = ?',
        whereArgs: [id, noteId],
      );
    });
  }

  Future<List<StudyConnection>> listStudyConnections(
    String noteId,
    String? ownerId,
  ) async {
    final rows = await (await database).rawQuery(
      '''
      SELECT l.id,l.source_id,l.target_id,l.relation,s.title AS source_title,t.title AS target_title
      FROM study_note_links l
      JOIN canvas_notes s ON s.id=l.source_id
      JOIN canvas_notes t ON t.id=l.target_id
      WHERE l.owner_scope=? AND (l.source_id=? OR l.target_id=?)
        AND (s.owner_user_id IS NULL OR s.owner_user_id=?)
        AND (t.owner_user_id IS NULL OR t.owner_user_id=?)
      ORDER BY l.source_id,l.target_id,l.relation
    ''',
      [_ownerScope(ownerId), noteId, noteId, ownerId, ownerId],
    );
    return [
      for (final row in rows)
        if (StudyRelation.values.any((r) => r.name == row['relation']))
          StudyConnection(
            id: row['id'] as String,
            otherNoteId:
                (row['source_id'] == noteId
                        ? row['target_id']
                        : row['source_id'])
                    as String,
            otherTitle:
                (row['source_id'] == noteId
                        ? row['target_title']
                        : row['source_title'])
                    as String,
            relation: StudyRelation.values.firstWhere(
              (r) => r.name == row['relation'],
            ),
            outgoing: row['source_id'] == noteId,
          ),
    ];
  }

  Future<void> addStudyConnection(
    String source,
    String target,
    String? ownerId,
    StudyRelation relation,
  ) async {
    if (source == target)
      throw const FormatException('A notebook cannot link to itself.');
    await (await database).transaction((tx) async {
      await _requireVisibleNote(tx, source, ownerId);
      await _requireVisibleNote(tx, target, ownerId);
      await tx.insert('study_note_links', {
        'id': CanvasNote.createId(),
        'owner_scope': _ownerScope(ownerId),
        'source_id': source,
        'target_id': target,
        'relation': relation.name,
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
    });
  }

  Future<void> removeStudyConnection(
    String noteId,
    String linkId,
    String? ownerId,
  ) async {
    await (await database).transaction((tx) async {
      await _requireVisibleNote(tx, noteId, ownerId);
      await tx.delete(
        'study_note_links',
        where:
            'id = ? AND owner_scope = ? AND (source_id = ? OR target_id = ?)',
        whereArgs: [linkId, _ownerScope(ownerId), noteId, noteId],
      );
    });
  }

  static Future<void> _createReadingSources(Database db) async {
    await db.execute('''CREATE TABLE IF NOT EXISTS note_reading_sources (
      id TEXT PRIMARY KEY, note_id TEXT NOT NULL, owner_scope TEXT NOT NULL,
      title TEXT NOT NULL, origin TEXT NOT NULL, body TEXT NOT NULL,
      digest TEXT NOT NULL, created_at INTEGER NOT NULL
    )''');
    await db.execute('''CREATE TABLE IF NOT EXISTS note_source_annotations (
      id TEXT PRIMARY KEY, source_id TEXT NOT NULL,
      digest TEXT NOT NULL, start_line INTEGER NOT NULL, end_line INTEGER NOT NULL,
      quote TEXT NOT NULL, comment TEXT NOT NULL, created_at INTEGER NOT NULL
    )''');
  }

  Future<List<StudySource>> listReadingSources(
    String noteId,
    String? ownerId,
  ) async {
    final rows = await (await database).rawQuery(
      '''
      SELECT s.* FROM note_reading_sources s JOIN canvas_notes n ON n.id=s.note_id
      WHERE s.note_id=? AND s.owner_scope=CASE WHEN n.owner_user_id IS NULL THEN 'guest'
       ELSE 'account:' || n.owner_user_id END
      AND (n.owner_user_id IS NULL OR n.owner_user_id=?)
      ORDER BY s.created_at DESC,s.id DESC
    ''',
      [noteId, ownerId],
    );
    return rows.map(StudySource.fromRow).toList(growable: false);
  }

  Future<StudySource> _requireReadingSource(
    Transaction tx,
    String noteId,
    String sourceId,
    String? ownerId,
  ) async {
    final noteOwner = await _requireVisibleNote(tx, noteId, ownerId);
    final rows = await tx.query(
      'note_reading_sources',
      where: 'id = ? AND note_id = ? AND owner_scope = ?',
      whereArgs: [sourceId, noteId, _ownerScope(noteOwner)],
      limit: 1,
    );
    if (rows.isEmpty)
      throw StateError('Source not available for this notebook.');
    return StudySource.fromRow(rows.single);
  }

  Future<StudySource> addReadingSource(
    String noteId,
    String? ownerId,
    StudySourceDraft draft,
  ) async {
    final verified = StudySourceDraft.create(
      title: draft.title,
      origin: draft.origin,
      body: draft.body,
    );
    return (await database).transaction((tx) async {
      final noteOwner = await _requireVisibleNote(tx, noteId, ownerId);
      final scope = _ownerScope(noteOwner);
      final matching = await tx.query(
        'note_reading_sources',
        where: 'note_id = ? AND owner_scope = ? AND digest = ? AND title = ? AND origin = ?',
        whereArgs: [
          noteId,
          scope,
          verified.digest,
          verified.title,
          verified.origin,
        ],
        limit: 1,
      );
      if (matching.isNotEmpty) return StudySource.fromRow(matching.single);
      final count =
          Sqflite.firstIntValue(
            await tx.rawQuery(
              'SELECT COUNT(*) FROM note_reading_sources WHERE note_id = ? AND owner_scope = ?',
              [noteId, scope],
            ),
          ) ??
          0;
      if (count >= 12)
        throw StateError(
          'This notebook has 12 sources. Remove one before adding another.',
        );
      final id = CanvasNote.createId();
      await tx.insert('note_reading_sources', {
        'id': id,
        'note_id': noteId,
        'owner_scope': scope,
        'title': verified.title,
        'origin': verified.origin,
        'body': verified.body,
        'digest': verified.digest,
        'created_at': DateTime.now().millisecondsSinceEpoch,
      });
      return StudySource(id: id, noteId: noteId, draft: verified);
    });
  }

  Future<List<SourceAnnotation>> listSourceAnnotations(
    String noteId,
    String sourceId,
    String? ownerId,
  ) async {
    return (await database).transaction((tx) async {
      final source = await _requireReadingSource(tx, noteId, sourceId, ownerId);
      final rows = await tx.query(
        'note_source_annotations',
        where: 'source_id = ?',
        whereArgs: [sourceId],
        orderBy: 'start_line,created_at',
      );
      return rows
          .map((row) => SourceAnnotation.fromRow(row, source))
          .toList(growable: false);
    });
  }

  Future<SourceAnnotation> saveSourceAnnotation(
    String noteId,
    String sourceId,
    String? ownerId,
    int start,
    int end,
    String comment,
  ) async {
    return (await database).transaction((tx) async {
      final source = await _requireReadingSource(tx, noteId, sourceId, ownerId);
      final annotation = SourceAnnotation.create(
        source,
        id: CanvasNote.createId(),
        start: start,
        end: end,
        comment: comment,
      );
      final matching = await tx.query(
        'note_source_annotations',
        where:
            'source_id = ? AND start_line = ? AND end_line = ? AND comment = ?',
        whereArgs: [sourceId, start, end, comment],
        limit: 1,
      );
      if (matching.isNotEmpty)
        return SourceAnnotation.fromRow(matching.single, source);
      final count =
          Sqflite.firstIntValue(
            await tx.rawQuery(
              'SELECT COUNT(*) FROM note_source_annotations WHERE source_id = ?',
              [sourceId],
            ),
          ) ??
          0;
      if (count >= 100)
        throw StateError('This source already contains 100 annotations.');
      await tx.insert('note_source_annotations', {
        'id': annotation.id,
        'source_id': sourceId,
        'digest': annotation.digest,
        'start_line': start,
        'end_line': end,
        'quote': annotation.quote,
        'comment': comment,
        'created_at': DateTime.now().millisecondsSinceEpoch,
      });
      return annotation;
    });
  }

  Future<void> removeSourceAnnotation(
    String noteId,
    String sourceId,
    String annotationId,
    String? ownerId,
  ) async {
    await (await database).transaction((tx) async {
      await _requireReadingSource(tx, noteId, sourceId, ownerId);
      await tx.delete(
        'note_source_annotations',
        where: 'id = ? AND source_id = ?',
        whereArgs: [annotationId, sourceId],
      );
    });
  }

  Future<void> removeReadingSource(
    String noteId,
    String sourceId,
    String? ownerId,
  ) async {
    await (await database).transaction((tx) async {
      await _requireReadingSource(tx, noteId, sourceId, ownerId);
      final count =
          Sqflite.firstIntValue(
            await tx.rawQuery(
              'SELECT COUNT(*) FROM note_source_annotations WHERE source_id = ?',
              [sourceId],
            ),
          ) ??
          0;
      if (count > 0)
        throw StateError(
          'Remove this source’s annotations before removing the original.',
        );
      await tx.delete(
        'note_reading_sources',
        where: 'id = ? AND note_id = ?',
        whereArgs: [sourceId, noteId],
      );
    });
  }

  Future<void> save(CanvasNote note, {bool claimGuest = false}) async {
    if (note.summaryOnly) throw StateError('Open the full notebook before saving it.');
    await (await database).transaction((tx) async {
      final existing = await tx.query(
        'canvas_notes',
        columns: ['owner_user_id'],
        where: 'id = ?',
        whereArgs: [note.id],
        limit: 1,
      );
      final previousOwner = existing.isEmpty
          ? null
          : existing.single['owner_user_id'] as String?;
      final claiming =
          existing.isNotEmpty &&
          previousOwner == null &&
          note.ownerUserId != null &&
          claimGuest;
      if (existing.isNotEmpty &&
          previousOwner != note.ownerUserId &&
          !claiming) {
        throw StateError('Notebook belongs to another profile; original kept.');
      }
      // Guest drafts can be claimed only through an explicitly authorized
      // local ownership change, never by automatic cloud synchronization.
      // No account-to-account reassignment or sign-out downgrade.
      if (claiming) {
        await PdfBookshelfRepository.claimGuest(tx, note.id, note.ownerUserId!);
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
          conflictAlgorithm: ConflictAlgorithm.abort,
        );
        await tx.update(
          'note_card_reviews',
          {'owner_scope': _ownerScope(note.ownerUserId)},
          where: "note_id = ? AND owner_scope = 'guest'",
          whereArgs: [note.id],
          conflictAlgorithm: ConflictAlgorithm.abort,
        );
        await tx.update(
          'note_reading_sources',
          {'owner_scope': _ownerScope(note.ownerUserId)},
          where: "note_id = ? AND owner_scope = 'guest'",
          whereArgs: [note.id],
        );
      }
      await tx.insert(
        'canvas_notes',
        note.toRow(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
  }

  Future<CanvasNote?> getById(String id, {String? ownerId}) async {
    final rows = await (await database).rawQuery(
      '$_joinStudyContent WHERE n.id = ? AND (n.owner_user_id IS NULL OR n.owner_user_id = ?) LIMIT 1',
      [id, ownerId],
    );
    return rows.isEmpty ? null : CanvasNote.fromRow(rows.single);
  }

  Future<List<CanvasNote>> listNotes({String? ownerId}) async {
    final rows = await (await database).rawQuery(
      '$_joinStudyContent WHERE (n.owner_user_id IS NULL OR n.owner_user_id = ?) ORDER BY n.updated_at DESC',
      [ownerId],
    );
    return rows.map(CanvasNote.fromRow).toList(growable: false);
  }

  /// Read-only summaries used by Home, saved notes, projects and revision.
  /// Cloud sync and editing continue to use full rows.
  Future<List<CanvasNote>> listNotebookSummaries({String? ownerId}) async {
    final rows = await (await database).rawQuery(
      '''
      SELECT n.id, n.owner_user_id, n.title, n.recognized_text,
        n.flashcards_json, n.created_at, n.updated_at,
        '[]' AS strokes_json, '[]' AS elements_json, s.payload AS study_payload
      FROM canvas_notes n
      LEFT JOIN note_study_content s ON s.note_id = n.id
        AND s.owner_scope = CASE WHEN n.owner_user_id IS NULL THEN 'guest'
          ELSE 'account:' || n.owner_user_id END
      WHERE n.owner_user_id IS NULL OR n.owner_user_id = ?
      ORDER BY n.updated_at DESC, n.id ASC
      ''',
      [ownerId],
    );
    return rows.map((row) => CanvasNote.fromRow(row, summaryOnly: true)).toList(growable: false);
  }

  /// Only load preview bytes for a visible tile, not the entire collection.
  /// Large canvas fields deliberately produce a placeholder rather than a
  /// misleading incomplete thumbnail. The full notebook remains unchanged.
  Future<({List<CanvasStroke> strokes, CanvasDiagram? diagram, bool limited})?>
      getNotebookPreview(String id, String? ownerId) async {
    final rows = await (await database).rawQuery(
      '''
      SELECT
        CASE WHEN length(CAST(strokes_json AS BLOB)) <= 131072 THEN strokes_json ELSE NULL END AS ink,
        CASE WHEN length(CAST(elements_json AS BLOB)) <= 262144 THEN elements_json ELSE NULL END AS diagrams
      FROM canvas_notes
      WHERE id = ? AND (owner_user_id IS NULL OR owner_user_id = ?)
      LIMIT 1
      ''',
      [id, ownerId],
    );
    if (rows.isEmpty) return null;
    final row = rows.single;
    final ink = row['ink'] as String?;
    final diagrams = row['diagrams'] as String?;
    if (ink == null || diagrams == null) {
      return (strokes: <CanvasStroke>[], diagram: null, limited: true);
    }
    final decodedDiagrams = jsonDecode(diagrams) as List;
    if (decodedDiagrams.isNotEmpty) {
      return (strokes: <CanvasStroke>[], diagram: CanvasDiagram.fromJson(decodedDiagrams.first as Map<String, dynamic>), limited: false);
    }
    return (
      strokes: (jsonDecode(ink) as List).map((item) => CanvasStroke.fromJson(item as Map<String, dynamic>)).toList(growable: false),
      diagram: null,
      limited: false,
    );
  }

  /// Text-only view for the cross-notebook search. The bounded query never
  /// selects stroke or diagram JSON (including embedded image bytes).
  Future<({List<CanvasNote> notes, int total})> listStudySearchPage(
    String? ownerId, {
    required int limit,
  }) async {
    if (limit < 1 || limit > 100) {
      throw ArgumentError.value(limit, 'limit', 'Expected 1–100 notes');
    }
    return (await database).transaction((tx) async {
      final total = Sqflite.firstIntValue(await tx.rawQuery(
        'SELECT COUNT(*) FROM canvas_notes WHERE owner_user_id IS NULL OR owner_user_id = ?',
        [ownerId],
      )) ?? 0;
      final rows = await tx.rawQuery(
        '''
        WITH recent AS (
          SELECT id FROM canvas_notes
          WHERE owner_user_id IS NULL OR owner_user_id = ?
          ORDER BY updated_at DESC, id ASC LIMIT ?
        )
        SELECT n.id, n.owner_user_id, n.title, n.recognized_text,
          n.flashcards_json, n.created_at, n.updated_at,
          '[]' AS strokes_json, '[]' AS elements_json, s.payload AS study_payload
        FROM recent r JOIN canvas_notes n ON n.id = r.id
        LEFT JOIN note_study_content s ON s.note_id = n.id
          AND s.owner_scope = CASE WHEN n.owner_user_id IS NULL THEN 'guest'
            ELSE 'account:' || n.owner_user_id END
        ORDER BY n.updated_at DESC, n.id ASC
        ''',
        [ownerId, limit],
      );
      return (notes: rows.map((row) => CanvasNote.fromRow(row, summaryOnly: true)).toList(growable: false), total: total);
    });
  }

  Future<int> countGuestNotes() async =>
      Sqflite.firstIntValue(await (await database).rawQuery(
        'SELECT COUNT(*) FROM canvas_notes WHERE owner_user_id IS NULL',
      )) ?? 0;

  /// Compare against the exact base row the sync planner observed. A local
  /// concurrent edit, new note, deletion or owner collision remains intact.
  /// All eligible downloads commit together; side tables are never replaced.
  Future<Map<String, String>> listCloudSyncBaselines(String ownerId) async {
    final rows = await (await database).query('note_sync_baselines',
      columns: ['note_id', 'digest'], where: 'owner_user_id = ?', whereArgs: [ownerId]);
    return {
      for (final row in rows)
        if (row['note_id'] is String && row['digest'] is String &&
            RegExp(r'^[a-f0-9]{64}$').hasMatch(row['digest'] as String))
          row['note_id'] as String: row['digest'] as String,
    };
  }

  Future<({int applied, List<CloudSyncIssue> issues})> applyCloudDownloads({
    required String ownerId,
    required List<({CanvasNote incoming, CanvasNote? expected})> changes,
    required bool Function() current,
    Map<String, String> acknowledged = const {},
  }) async {
    void requireCurrent() {
      if (!current()) throw StateError('Account changed during download.');
    }
    requireCurrent();
    if (changes.isEmpty && acknowledged.isEmpty) return (applied: 0, issues: <CloudSyncIssue>[]);
    return (await database).transaction((tx) async {
      var applied = 0;
      final issues = <CloudSyncIssue>[];
      final accepted = Map<String, String>.of(acknowledged);
      final seen = <String>{};
      for (final change in changes) {
        requireCurrent();
        final incoming = change.incoming, expected = change.expected;
        if (incoming.ownerUserId != ownerId || incoming.summaryOnly ||
            !seen.add(incoming.id) ||
            (expected != null && (expected.id != incoming.id ||
             expected.ownerUserId != ownerId || expected.summaryOnly))) {
          throw StateError('Unexpected download notebook identity.');
        }
        final owners = await tx.query('canvas_notes', columns: ['owner_user_id'],
          where: 'id = ?', whereArgs: [incoming.id], limit: 1);
        requireCurrent();
        if (owners.isEmpty) {
          if (expected != null) { issues.add(CloudSyncIssue.copies(CloudSyncIssueReason.localChanged, local: expected, cloud: incoming)); continue; }
          await tx.insert('canvas_notes', incoming.toRow());
        } else {
          if (owners.single['owner_user_id'] != ownerId || expected == null) {
            issues.add(CloudSyncIssue.copies(CloudSyncIssueReason.localIdentityCollision, cloud: incoming));
            continue;
          }
          final rows = await tx.query('canvas_notes',
            where: 'id = ? AND owner_user_id = ?', whereArgs: [incoming.id, ownerId],
            limit: 1);
          requireCurrent();
          if (rows.isEmpty || jsonEncode(CanvasNote.fromRow(rows.single).toRow()) !=
              jsonEncode(expected.toRow())) {
            issues.add(CloudSyncIssue.copies(CloudSyncIssueReason.localChanged, local: expected, cloud: incoming));
            continue;
          }
          await tx.update('canvas_notes', incoming.toRow(),
            where: 'id = ? AND owner_user_id = ?', whereArgs: [incoming.id, ownerId]);
        }
        requireCurrent();
        applied++;
        accepted[incoming.id] = cloudContentDigest(incoming);
      }
      for (final entry in accepted.entries) {
        requireCurrent();
        if (!RegExp(r'^[a-f0-9]{64}$').hasMatch(entry.value)) throw StateError('Invalid sync baseline.');
        await tx.insert('note_sync_baselines', {
          'note_id': entry.key, 'owner_user_id': ownerId, 'digest': entry.value,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      requireCurrent();
      return (applied: applied, issues: List<CloudSyncIssue>.unmodifiable(issues));
    });
  }

  /// Recover cloud base content under a new identity. No baseline, original
  /// note, or local-only side data is modified; never use replace/upsert.
  Future<CanvasNote> recoverCloudCopy({
    required CanvasNote source,
    required String ownerId,
    required bool Function() current,
  }) async {
    void requireCurrent() {
      if (!current()) throw StateError('Account changed during recovery.');
    }
    requireCurrent();
    if (source.ownerUserId != ownerId || source.summaryOnly) {
      throw StateError('Invalid recovered notebook owner or content.');
    }
    final now = DateTime.now();
    final copy = CanvasNote(
      id: CanvasNote.createId(), ownerUserId: ownerId,
      title: '${source.title} (Cloud recovery)',
      strokes: source.strokes, diagrams: source.diagrams,
      flashcards: source.flashcards, recognizedText: source.recognizedText,
      createdAt: now, updatedAt: now,
    );
    if (copy.id == source.id) throw StateError('Recovery ID collision.');
    await (await database).transaction((tx) async {
      requireCurrent();
      await tx.insert('canvas_notes', copy.toRow(),
        conflictAlgorithm: ConflictAlgorithm.abort);
      requireCurrent();
    });
    return copy;
  }

  Future<List<CanvasNote>> listNotesForUser(String userId) async {
    final rows = await (await database).rawQuery(
      '$_joinStudyContent WHERE n.owner_user_id = ? ORDER BY n.updated_at DESC',
      [userId],
    );
    return rows.map(CanvasNote.fromRow).toList(growable: false);
  }

  Future<void> updateRecognizedText(
    String noteId,
    String text, {
    String? ownerId,
  }) async {
    await (await database).update(
      'canvas_notes',
      {'recognized_text': text},
      where: 'id = ? AND (owner_user_id IS NULL OR owner_user_id = ?)',
      whereArgs: [noteId, ownerId],
    );
  }
}
