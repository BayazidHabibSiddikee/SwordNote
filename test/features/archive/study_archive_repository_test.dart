import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart';
import 'package:swordnote/features/archive/data/study_archive_repository.dart';
import 'package:swordnote/features/archive/domain/study_archive.dart';
import 'package:swordnote/features/sources/data/pdf_bookshelf_repository.dart';

import 'study_archive_test.dart' show fixture;

/// Executes the exact Dart repository SQL against actual host SQLite via a
/// small test-only bridge; does not claim Android's sqflite runtime is tested.
class HostDatabase implements Database, Transaction {
  HostDatabase(this.process)
    : lines = StreamIterator(
        process.stdout.transform(utf8.decoder).transform(const LineSplitter()),
      );
  final Process process;
  final StreamIterator<String> lines;

  Future<Map> executeCommand(
    String sql, [
    List<Object?> args = const [],
  ]) async {
    process.stdin.writeln(jsonEncode({'sql': sql, 'args': args}));
    if (!await lines.moveNext()) throw StateError('Host SQLite disconnected');
    final result = jsonDecode(lines.current) as Map;
    if (result.containsKey('error'))
      throw StateError(result['error'] as String);
    return result;
  }

  @override
  Future<List<Map<String, Object?>>> rawQuery(
    String sql, [
    List<Object?>? arguments,
  ]) async => [
    for (final r
        in (await executeCommand(sql, arguments ?? []))['rows'] as List)
      Map<String, Object?>.from(r as Map),
  ];

  @override
  Future<int> insert(
    String table,
    Map<String, Object?> values, {
    String? nullColumnHack,
    ConflictAlgorithm? conflictAlgorithm,
  }) async {
    final conflict = _conflict(conflictAlgorithm);
    final sql =
        'INSERT$conflict INTO $table (${values.keys.join(",")}) VALUES (${List.filled(values.length, "?").join(",")})';
    return (await executeCommand(sql, values.values.toList()))['id'] as int;
  }

  String _conflict(ConflictAlgorithm? algorithm) =>
      algorithm == null ? '' : ' OR ${algorithm.name.toUpperCase()}';

  @override
  Future<List<Map<String, Object?>>> query(
    String table, {
    bool? distinct,
    List<String>? columns,
    String? where,
    List<Object?>? whereArgs,
    String? groupBy,
    String? having,
    String? orderBy,
    int? limit,
    int? offset,
  }) {
    final sql =
        'SELECT ${distinct == true ? "DISTINCT " : ""}${columns?.join(",") ?? "*"} FROM $table'
        '${where == null ? "" : " WHERE $where"}'
        '${groupBy == null ? "" : " GROUP BY $groupBy"}'
        '${having == null ? "" : " HAVING $having"}'
        '${orderBy == null ? "" : " ORDER BY $orderBy"}'
        '${limit == null ? "" : " LIMIT $limit"}'
        '${offset == null ? "" : " OFFSET $offset"}';
    return rawQuery(sql, whereArgs);
  }

  @override
  Future<int> update(
    String table,
    Map<String, Object?> values, {
    String? where,
    List<Object?>? whereArgs,
    ConflictAlgorithm? conflictAlgorithm,
  }) async {
    final sql =
        'UPDATE${_conflict(conflictAlgorithm)} $table SET '
        '${values.keys.map((key) => "$key = ?").join(",")}'
        '${where == null ? "" : " WHERE $where"}';
    final result = await executeCommand(sql, [...values.values, ...?whereArgs]);
    return result['changed'] as int;
  }

  @override
  Future<int> delete(
    String table, {
    String? where,
    List<Object?>? whereArgs,
  }) async {
    final result = await executeCommand(
      'DELETE FROM $table${where == null ? "" : " WHERE $where"}',
      whereArgs ?? [],
    );
    return result['changed'] as int;
  }

  @override
  Future<T> transaction<T>(
    Future<T> Function(Transaction txn) action, {
    bool? exclusive,
  }) async {
    await executeCommand('BEGIN');
    try {
      final value = await action(this);
      await executeCommand('COMMIT');
      return value;
    } catch (_) {
      await executeCommand('ROLLBACK');
      rethrow;
    }
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);

  @override
  Future<void> close() async {
    await process.stdin.close();
    await lines.cancel();
    await process.exitCode;
  }
}

void main() {
  test(
    'version 3 roundtrip preserves saved PDF bytes, reading position and OCR provenance',
    () async {
      final db = HostDatabase(
        await Process.start('python3', [
          'test/storage/archive_sqlite_bridge.py',
        ]),
      );
      addTearDown(db.close);
      final repository = StudyArchiveRepository(Future.value(db));
      final rows = fixture();
      rows['canvas_notes']!.first['recognized_text_source'] =
          'mlkit-digital-ink';
      await repository.restore(StudyArchive.capture(rows), 'alice');

      // Exercise the same chunked on-disk shape used by the PDF bookshelf.
      final pdfBytes = Uint8List.fromList([
        ...utf8.encode('%PDF-1.4\n'),
        ...List<int>.generate(
          PdfBookshelfRepository.chunkBytes + 64,
          (index) => (index * 31) % 256,
        ),
      ]);
      final digest = sha256.convert(pdfBytes).toString();
      final aliceNoteId =
          (await db.rawQuery(
            'SELECT id FROM canvas_notes WHERE owner_user_id=? AND title=?',
            ['alice', 'Physics'],
          )).single['id'] as String;
      await db.insert('note_pdf_documents', {
        'id': 'pdf1',
        'note_id': aliceNoteId,
        'owner_scope': 'account:alice',
        'filename': 'lesson.pdf',
        'digest': digest,
        'byte_length': pdfBytes.length,
        'page_count': 7,
        'last_page': 4,
        'updated_at': DateTime.utc(2026, 12, 23).millisecondsSinceEpoch,
      });
      for (
        var offset = 0, part = 0;
        offset < pdfBytes.length;
        offset += PdfBookshelfRepository.chunkBytes, part++
      ) {
        final end = offset + PdfBookshelfRepository.chunkBytes;
        await db.insert('note_pdf_chunks', {
          'document_id': 'pdf1',
          'part': part,
          'encoded': base64Encode(
            pdfBytes.sublist(
              offset,
              end > pdfBytes.length ? pdfBytes.length : end,
            ),
          ),
        });
      }

      final exported = await repository.capture('alice');
      final encoded = utf8.decode(exported.bytes);
      expect(jsonDecode(encoded)['version'], StudyArchive.version);
      expect(encoded, contains('mlkit-digital-ink'));
      await repository.restore(exported, 'bob');

      final copied = await repository.capture('bob');
      final tables =
          (jsonDecode(utf8.decode(copied.bytes)) as Map)['tables'] as Map;
      final savedPdf = (tables['note_pdf_documents'] as List).single as Map;
      expect(savedPdf['filename'], 'lesson.pdf');
      expect(savedPdf['last_page'], 4);
      expect(base64Decode(savedPdf['bytes_base64'] as String), pdfBytes);
      final restoredChunks = await db.rawQuery(
        'SELECT COUNT(*) AS n FROM note_pdf_chunks WHERE document_id=?',
        [savedPdf['id']],
      );
      expect(restoredChunks.single['n'], 2);
      final savedNote = (tables['canvas_notes'] as List).singleWhere(
        (row) => (row as Map)['id'] == savedPdf['note_id'],
      ) as Map;
      expect(savedNote['recognized_text_source'], 'mlkit-digital-ink');
    },
  );

  test(
    'exact export SQL isolates owners, captures all side tables, restore is atomic',
    () async {
      final db = HostDatabase(
        await Process.start('python3', [
          'test/storage/archive_sqlite_bridge.py',
        ]),
      );
      addTearDown(db.close);
      final repository = StudyArchiveRepository(Future.value(db));
      final archive = StudyArchive.capture(fixture());
      await repository.restore(archive, 'alice');
      await repository.restore(archive, 'bob');
      await repository.restore(archive, null);
      final alice = await repository.capture('alice');
      final guest = await repository.capture(null);
      expect(guest.counts, archive.counts);
      expect(alice.counts['canvas_notes'], 4);
      expect(alice.counts['note_reading_sources'], 2);
      expect(alice.counts['note_card_reviews'], 2);
      expect(alice.counts['study_projects'], 1);
      expect(alice.counts['study_note_links'], 1);
      final accountNotes = await db.rawQuery(
        'SELECT id FROM canvas_notes WHERE owner_user_id=?',
        ['bob'],
      );
      final encoded = utf8.decode(alice.bytes);
      for (final n in accountNotes) {
        expect(encoded, isNot(contains(n['id'] as String)));
      }
      expect(encoded, isNot(contains('account:alice')));
      expect(encoded, isNot(contains('account:bob')));
      // Repeated restore is additive, with new relations and no original edits.
      final before = await db.rawQuery(
        'SELECT * FROM canvas_notes ORDER BY id',
      );
      await repository.restore(archive, 'alice');
      final after = await db.rawQuery('SELECT * FROM canvas_notes ORDER BY id');
      expect(after.length, before.length + 2);
      expect(after, containsAll(before));
      // Force a real SQLite insertion failure at the last table. Even the
      // preceding note, pin, content, review, source and project inserts vanish.
      final counts = <String, int>{};
      for (final table in StudyArchive.columns.keys) {
        counts[table] =
            (await db.rawQuery('SELECT COUNT(*) AS n FROM $table')).single['n']
                as int;
      }
      await db.executeCommand(
        "CREATE TRIGGER reject_link BEFORE INSERT ON study_note_links BEGIN SELECT RAISE(ABORT,'test disk failure'); END",
      );
      await expectLater(repository.restore(archive, 'alice'), throwsStateError);
      for (final table in StudyArchive.columns.keys) {
        expect(
          (await db.rawQuery('SELECT COUNT(*) AS n FROM $table')).single['n'],
          counts[table],
          reason: table,
        );
      }
    },
  );
  test(
    'embedded diagram bytes reopen, local path is removed, broken PNG refused',
    () async {
      final db = HostDatabase(
        await Process.start('python3', [
          'test/storage/archive_sqlite_bridge.py',
        ]),
      );
      addTearDown(db.close);
      final repository = StudyArchiveRepository(Future.value(db));
      final original = fixture();
      final image = await File(
        'assets/images/biology_mitochondrion.png',
      ).readAsBytes();
      final diagram = {
        'title': 'Molecule',
        'assetPath': '/private/notebook/image.png',
        'imageBase64': base64Encode(image),
        'x': 0,
        'y': 0,
        'width': 100,
        'height': 100,
      };
      original['canvas_notes']!.first['elements_json'] = jsonEncode([diagram]);
      final archive = StudyArchive.capture(original);
      expect(utf8.decode(archive.bytes), isNot(contains('/private/notebook')));
      await repository.restore(archive, null);
      final captured = await repository.capture(null);
      final restored = captured
          .restoreRows(null)['canvas_notes']!
          .firstWhere((n) => n['title'] == 'Physics');
      final decoded =
          (jsonDecode(restored['elements_json'] as String) as List).single
              as Map;
      expect(base64Decode(decoded['imageBase64'] as String), image);
      expect(decoded['assetPath'], startsWith('archive-image:'));
      diagram['imageBase64'] = base64Encode(image.sublist(0, 33));
      original['canvas_notes']!.first['elements_json'] = jsonEncode([diagram]);
      expect(() => StudyArchive.capture(original), throwsFormatException);
    },
  );
}
