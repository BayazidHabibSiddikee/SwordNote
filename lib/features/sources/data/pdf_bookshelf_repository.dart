import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:sqflite/sqflite.dart';

import '../../canvas/models/canvas_note.dart';
import '../domain/saved_pdf.dart';

class PdfBookshelfRepository {
  PdfBookshelfRepository(this.database);
  final Future<Database> database;
  static const chunkBytes = 192 * 1024;
  static const maxNotebookBytes = 32 * 1024 * 1024,
      maxTotalBytes = 128 * 1024 * 1024,
      maxDocuments = 4;
  static String scope(String? owner) =>
      owner == null ? 'guest' : 'account:$owner';

  static Future<void> createTables(DatabaseExecutor db) async {
    await db.execute('''CREATE TABLE IF NOT EXISTS note_pdf_documents (
      id TEXT PRIMARY KEY, note_id TEXT NOT NULL, owner_scope TEXT NOT NULL,
      filename TEXT NOT NULL, digest TEXT NOT NULL, byte_length INTEGER NOT NULL,
      page_count INTEGER NOT NULL, last_page INTEGER NOT NULL,
      updated_at INTEGER NOT NULL,
      UNIQUE(note_id, owner_scope, digest)
    )''');
    await db.execute('''CREATE TABLE IF NOT EXISTS note_pdf_chunks (
      document_id TEXT NOT NULL, part INTEGER NOT NULL, encoded TEXT NOT NULL,
      PRIMARY KEY(document_id,part)
    )''');
    await db.execute('''CREATE TABLE IF NOT EXISTS note_pdf_page_marks (
      document_id TEXT NOT NULL, page INTEGER NOT NULL, marks_json TEXT NOT NULL,
      updated_at INTEGER NOT NULL, PRIMARY KEY(document_id,page)
    )''');
  }

  static Future<void> claimGuest(
    Transaction tx,
    String noteId,
    String owner,
  ) async {
    await tx.update(
      'note_pdf_documents',
      {'owner_scope': scope(owner)},
      where: "note_id=? AND owner_scope='guest'",
      whereArgs: [noteId],
      conflictAlgorithm: ConflictAlgorithm.abort,
    );
  }

  Future<String> _requireScope(
    Transaction tx,
    String noteId,
    String? owner,
  ) async {
    final rows = await tx.rawQuery(
      'SELECT owner_user_id FROM canvas_notes WHERE id=? AND (owner_user_id IS NULL OR owner_user_id=?)',
      [noteId, owner],
    );
    if (rows.isEmpty) throw StateError('Notebook not available.');
    return scope(rows.single['owner_user_id'] as String?);
  }

  Future<List<SavedPdf>> list(String noteId, String? owner) async =>
      (await database).transaction((tx) async {
        final s = await _requireScope(tx, noteId, owner);
        final rows = await tx.query(
          'note_pdf_documents',
          where: 'note_id=? AND owner_scope=?',
          whereArgs: [noteId, s],
          orderBy: 'updated_at DESC,id DESC',
        );
        return rows.map(SavedPdf.fromRow).toList(growable: false);
      });

  Future<SavedPdf> save(
    String noteId,
    String? owner,
    SavedPdfInput draft,
  ) async {
    final verified = SavedPdfInput(
      filename: draft.filename,
      pageCount: draft.pageCount,
      bytes: draft.bytes,
    );
    final digest = verified.digest;
    return (await database).transaction((tx) async {
      final s = await _requireScope(tx, noteId, owner);
      final existing = await tx.query(
        'note_pdf_documents',
        where: 'note_id=? AND owner_scope=? AND digest=?',
        whereArgs: [noteId, s, digest],
      );
      if (existing.isNotEmpty) {
        final metadata = SavedPdf.fromRow(existing.single);
        if (metadata.pageCount != verified.pageCount)
          throw const FormatException('Saved PDF page count mismatch.');
        await _readChunks(tx, metadata);
        return metadata;
      }
      final limits = (await tx.rawQuery(
        'SELECT COUNT(*) AS n, COALESCE(SUM(byte_length),0) AS total FROM note_pdf_documents WHERE note_id=? AND owner_scope=?',
        [noteId, s],
      )).single;
      final total =
          (await tx.rawQuery(
                'SELECT COALESCE(SUM(byte_length),0) AS total FROM note_pdf_documents',
              )).single['total']
              as int;
      if ((limits['n'] as int) >= maxDocuments ||
          (limits['total'] as int) + verified.bytes.length > maxNotebookBytes ||
          total + verified.bytes.length > maxTotalBytes) {
        throw StateError(
          'PDF bookshelf storage limit reached. Remove a saved copy first.',
        );
      }
      final id = CanvasNote.createId();
      final row = {
        'id': id,
        'note_id': noteId,
        'owner_scope': s,
        'filename': verified.filename,
        'digest': digest,
        'byte_length': verified.bytes.length,
        'page_count': verified.pageCount,
        'last_page': 1,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      };
      await tx.insert('note_pdf_documents', row);
      for (
        var offset = 0, part = 0;
        offset < verified.bytes.length;
        offset += chunkBytes, part++
      ) {
        await tx.insert('note_pdf_chunks', {
          'document_id': id,
          'part': part,
          'encoded': base64Encode(
            verified.bytes.sublist(
              offset,
              math.min(offset + chunkBytes, verified.bytes.length),
            ),
          ),
        });
      }
      return SavedPdf.fromRow(row);
    });
  }

  Future<SavedPdf> _requireDocument(
    Transaction tx,
    String noteId,
    String? owner,
    String id,
  ) async {
    final s = await _requireScope(tx, noteId, owner);
    final rows = await tx.query(
      'note_pdf_documents',
      where: 'id=? AND note_id=? AND owner_scope=?',
      whereArgs: [id, noteId, s],
      limit: 1,
    );
    if (rows.isEmpty)
      throw StateError('Saved PDF is not available in this notebook.');
    return SavedPdf.fromRow(rows.single);
  }

  Future<StoredPdf> read(String noteId, String? owner, String id) async =>
      (await database).transaction((tx) async {
        final metadata = await _requireDocument(tx, noteId, owner, id);
        return _readChunks(tx, metadata);
      });

  Future<StoredPdf> _readChunks(Transaction tx, SavedPdf metadata) async {
    final id = metadata.id;
    final count = (metadata.byteLength + chunkBytes - 1) ~/ chunkBytes;
    final actual =
        (await tx.rawQuery(
              'SELECT COUNT(*) AS n FROM note_pdf_chunks WHERE document_id=?',
              [id],
            )).single['n']
            as int;
    if (actual != count)
      throw const FormatException('Saved PDF chunk count mismatch.');
    final bytes = BytesBuilder(copy: false);
    for (var part = 0; part < count; part++) {
      final rows = await tx.query(
        'note_pdf_chunks',
        where: 'document_id=? AND part=?',
        whereArgs: [id, part],
        limit: 1,
      );
      if (rows.length != 1)
        throw const FormatException('Saved PDF chunk is missing.');
      final encoded = rows.single['encoded'] as String;
      final expected = math.min(chunkBytes, metadata.byteLength - bytes.length);
      if (encoded.length != ((expected + 2) ~/ 3) * 4)
        throw const FormatException('Saved PDF chunk size mismatch.');
      final decoded = base64Decode(encoded);
      if (decoded.length != expected)
        throw const FormatException('Invalid saved PDF chunk.');
      bytes.add(decoded);
    }
    return StoredPdf(metadata, bytes.takeBytes());
  }

  Future<void> position(
    String noteId,
    String? owner,
    String id,
    int page,
  ) async => (await database).transaction((tx) async {
    final metadata = await _requireDocument(tx, noteId, owner, id);
    if (page < 1 || page > metadata.pageCount)
      throw const FormatException('Invalid PDF reading position.');
    await tx.update(
      'note_pdf_documents',
      {'last_page': page, 'updated_at': DateTime.now().millisecondsSinceEpoch},
      where: 'id=?',
      whereArgs: [id],
    );
  });

  Future<String?> pageMarks(
    String noteId, String? owner, String id, int page,
  ) async => (await database).transaction((tx) async {
    final metadata = await _requireDocument(tx, noteId, owner, id);
    if (page < 1 || page > metadata.pageCount) {
      throw const FormatException('Invalid PDF annotation page.');
    }
    final rows = await tx.query(
      'note_pdf_page_marks', columns: ['marks_json'],
      where: 'document_id=? AND page=?', whereArgs: [id, page], limit: 1,
    );
    return rows.isEmpty ? null : rows.single['marks_json'] as String;
  });

  Future<void> savePageMarks(
    String noteId, String? owner, String id, int page, String marksJson,
  ) async => (await database).transaction((tx) async {
    final metadata = await _requireDocument(tx, noteId, owner, id);
    if (page < 1 || page > metadata.pageCount || marksJson.length > 262144) {
      throw const FormatException('Invalid or oversized PDF annotations.');
    }
    final decoded = jsonDecode(marksJson);
    if (decoded is! List || decoded.length > 500) {
      throw const FormatException('Invalid PDF annotation list.');
    }
    for (final rawPath in decoded) {
      if (rawPath is! Map ||
          rawPath.keys.toSet().difference({'color', 'width', 'points'}).isNotEmpty ||
          !rawPath.keys.toSet().containsAll({'color', 'width', 'points'})) {
        throw const FormatException('Invalid PDF annotation path.');
      }
      final color = rawPath['color'];
      final width = rawPath['width'];
      final points = rawPath['points'];
      if (color is! int || color < 0 || color > 0xffffffff ||
          width is! num || !width.isFinite || width < 0.001 || width > 0.1 ||
          points is! List || points.length < 2 || points.length > 10000) {
        throw const FormatException('Invalid PDF annotation path.');
      }
      for (final point in points) {
        if (point is! List || point.length != 2 ||
            point.any((coordinate) => coordinate is! num ||
                !coordinate.isFinite || coordinate < 0 || coordinate > 1)) {
          throw const FormatException('Invalid PDF annotation point.');
        }
      }
    }
    await tx.insert('note_pdf_page_marks', {
      'document_id': id, 'page': page, 'marks_json': marksJson,
      'updated_at': DateTime.now().millisecondsSinceEpoch,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  });

  Future<void> remove(String noteId, String? owner, String id) async =>
      (await database).transaction((tx) async {
        await _requireDocument(tx, noteId, owner, id);
        await tx.delete(
          'note_pdf_page_marks', where: 'document_id=?', whereArgs: [id],
        );
        await tx.delete(
          'note_pdf_chunks', where: 'document_id=?', whereArgs: [id],
        );
        await tx.delete('note_pdf_documents', where: 'id=?', whereArgs: [id]);
      });
}
