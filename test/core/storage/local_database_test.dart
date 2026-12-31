import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:swordnote/core/storage/local_database.dart';
import 'package:swordnote/features/canvas/data/canvas_repository.dart';
import 'package:swordnote/features/canvas/models/canvas_note.dart';

class _TestPathProvider extends PathProviderPlatform {
  _TestPathProvider(this.supportPath);

  final String supportPath;

  @override
  Future<String?> getApplicationSupportPath() async => supportPath;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory supportDirectory;
  late PathProviderPlatform previousPathProvider;
  late TargetPlatform? previousPlatform;

  setUpAll(() async {
    supportDirectory = await Directory.systemTemp.createTemp(
      'swordnote-database-test-',
    );
    previousPathProvider = PathProviderPlatform.instance;
    previousPlatform = debugDefaultTargetPlatformOverride;
    PathProviderPlatform.instance = _TestPathProvider(supportDirectory.path);
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
  });

  tearDownAll(() async {
    debugDefaultTargetPlatformOverride = previousPlatform;
    PathProviderPlatform.instance = previousPathProvider;
    await supportDirectory.delete(recursive: true);
  });

  test(
    'persists a notebook through v11 to v12 upgrade and archive restore',
    () async {
      final sourceName = 'source-${DateTime.now().microsecondsSinceEpoch}.db';
      final restoredName =
          'restored-${DateTime.now().microsecondsSinceEpoch}.db';
      final source = CanvasRepository(databaseName: sourceName);
      final restored = CanvasRepository(databaseName: restoredName);
      final now = DateTime.utc(2026, 12, 27);
      const noteId = 'offline-persistence-check';
      final note = CanvasNote(
        id: noteId,
        title: 'Offline circuit notes',
        strokes: const [],
        recognizedText: 'V = IR',
        recognizedTextSource: 'Google ML Kit Digital Ink',
        createdAt: now,
        updatedAt: now,
      );

      try {
        await source.save(note);
        final database = await source.database;
        // Simulate a real v11 table layout: the migration-added column is
        // absent, while all notebook rows and the earlier schema remain.
        await database.execute(
          'ALTER TABLE canvas_notes DROP COLUMN recognized_text_source',
        );
        await database.execute('DROP TABLE note_sync_baselines');
        await database.execute('PRAGMA user_version = 11');
        await source.close();

        final migratedNote = await source.getById(noteId);
        expect(migratedNote?.title, note.title);
        expect(migratedNote?.recognizedText, note.recognizedText);
        expect(migratedNote?.recognizedTextSource, isEmpty);
        final tables = await (await source.database).rawQuery(
          "SELECT name FROM sqlite_master WHERE type = 'table' AND name = ?",
          ['note_sync_baselines'],
        );
        expect(tables, hasLength(1));

        final archive = await source.archive.capture(null);
        await restored.archive.restore(archive, null);
        final restoredNotes = await restored.listNotes();
        expect(restoredNotes, hasLength(1));
        expect(restoredNotes.single.title, note.title);
        expect(restoredNotes.single.recognizedText, note.recognizedText);
        expect(restoredNotes.single.recognizedTextSource, isEmpty);
      } finally {
        await source.close();
        await restored.close();
        await deleteLocalDatabase(sourceName);
        await deleteLocalDatabase(restoredName);
      }
    },
  );

  test('v12 to v13 upgrade adds PDF page marks without replacing notes', () async {
    final name = 'pdf-marks-${DateTime.now().microsecondsSinceEpoch}.db';
    final repo = CanvasRepository(databaseName: name);
    const noteId = 'pdf-mark-migration';
    final now = DateTime.utc(2026, 12, 30);
    try {
      await repo.save(CanvasNote(
        id: noteId,
        title: 'Saved PDF annotations',
        strokes: const [],
        createdAt: now,
        updatedAt: now,
      ));
      final database = await repo.database;
      await database.execute('DROP TABLE note_pdf_page_marks');
      await database.execute('PRAGMA user_version = 12');
      await repo.close();

      expect((await repo.getById(noteId))?.title, 'Saved PDF annotations');
      final marksTable = await (await repo.database).rawQuery(
        "SELECT name FROM sqlite_master WHERE type='table' AND name=?",
        ['note_pdf_page_marks'],
      );
      expect(marksTable, hasLength(1));
    } finally {
      await repo.close();
      await deleteLocalDatabase(name);
    }
  });
}
