import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/sources/domain/saved_pdf.dart';
import 'package:swordnote/features/sources/presentation/pdf_bookshelf_screen.dart';

import 'pdf_reader_screen_test.dart' show FakePdfSession;

void main() {
  testWidgets('explicit keep, reading position and resume without picker', (
    t,
  ) async {
    t.view.physicalSize = const Size(360, 760);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    StoredPdf? stored;
    final savedMarks = <int, String>{};
    final markSaveGate = Completer<void>();
    var failNextMarkSave = false;
    var delayMarkSave = false;
    var picks = 0, opens = 0;
    final actions = PdfBookshelfActions(
      load: () async => [if (stored != null) stored!.metadata],
      save: (input) async {
        final metadata = SavedPdf(
          id: 'pdf',
          filename: input.filename,
          digest: input.digest,
          byteLength: input.bytes.length,
          pageCount: input.pageCount,
          lastPage: 1,
        );
        stored = StoredPdf(metadata, input.bytes);
        return metadata;
      },
      read: (_) async => stored!,
      position: (_, page) async {
        final old = stored!;
        stored = StoredPdf(
          SavedPdf(
            id: old.metadata.id,
            filename: old.metadata.filename,
            digest: old.metadata.digest,
            byteLength: old.metadata.byteLength,
            pageCount: old.metadata.pageCount,
            lastPage: page,
          ),
          old.bytes,
        );
      },
      loadPageMarks: (_, page) async => savedMarks[page],
      savePageMarks: (_, page, encoded) async {
        if (failNextMarkSave) {
          failNextMarkSave = false;
          throw StateError('simulated storage failure');
        }
        if (delayMarkSave) await markSaveGate.future;
        savedMarks[page] = encoded;
      },
      addVisual: (_, __) async {},
      remove: (_) async {
        stored = null;
      },
    );
    await t.pumpWidget(
      MaterialApp(
        home: PdfBookshelfScreen(
          actions: actions,
          pick: () async {
            picks++;
            return FakePdfSession();
          },
          openStored: (_) async {
            opens++;
            return FakePdfSession(withPreview: true);
          },
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('bookshelf-add')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(stored, isNull);
    await t.tap(find.text('Save local copy'));
    await t.pumpAndSettle();
    expect(find.text('Physical page 1 of 3'), findsOneWidget);
    await t.tap(find.text('Next'));
    await t.pumpAndSettle();
    expect(stored!.metadata.lastPage, 2);
    await t.pageBack();
    await t.pumpAndSettle();
    expect(find.text('lecture.pdf'), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.tap(find.text('lecture.pdf'));
    await t.pumpAndSettle();
    expect(find.text('Physical page 2 of 3'), findsOneWidget);
    expect(find.text('Mark page'), findsOneWidget);
    expect(find.text('Save marked page to canvas'), findsOneWidget);
    failNextMarkSave = true;
    await t.tap(find.text('Mark page'));
    await t.pumpAndSettle();
    await t.drag(
      find.byKey(const ValueKey('pdf-preview-2')),
      const Offset(48, 36),
    );
    await t.pumpAndSettle();
    expect(savedMarks[2], isNull);
    final retry = find.byKey(const ValueKey('pdf-retry-save-page-marks'));
    expect(retry, findsOneWidget);
    await t.pageBack();
    await t.pump();
    expect(find.text('Physical page 2 of 3'), findsOneWidget);
    expect(
      t.widget<OutlinedButton>(find.widgetWithText(OutlinedButton, 'Next'))
          .onPressed,
      isNull,
    );
    delayMarkSave = true;
    await t.ensureVisible(retry);
    await t.tap(retry);
    await t.pump();
    expect(savedMarks[2], isNull);
    await t.pageBack();
    await t.pump();
    expect(find.text('Physical page 2 of 3'), findsOneWidget);
    markSaveGate.complete();
    await t.pumpAndSettle();
    expect(jsonDecode(savedMarks[2]!) as List, hasLength(1));
    expect(picks, 1);
    expect(opens, 1);
    await t.tap(find.text('lecture.pdf'));
    await t.pumpAndSettle();
    expect(find.text('Physical page 2 of 3'), findsOneWidget);
    expect(
      find.bySemanticsLabel(
        'PDF physical page 2 rendered preview with 1 annotation marks',
      ),
      findsOneWidget,
    );
    await t.pageBack();
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });
}
