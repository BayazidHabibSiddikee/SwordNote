import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:crypto/crypto.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:swordnote/features/sources/data/pdf_source_importer.dart';
import 'package:swordnote/features/sources/presentation/pdf_study_reader_screen.dart';
import 'package:swordnote/features/sources/presentation/pdf_raster_question_screen.dart';
import 'package:swordnote/features/science_lab/text_visualization_screen.dart';

import 'pdf_fixture.dart';
import 'pdf_reader_screen_test.dart' show reveal;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('image-only PDF crop preserves printed quadratic glyphs', () async {
    final source = await File('test/fixtures/pleias_math/printed_quadratic.png')
        .readAsBytes();
    final session = await openStudyPdfBytes(
      filename: 'printed-equation.pdf',
      bytes: rasterImagePdf(source),
      initialize: pdfrxInitialize,
    );
    addTearDown(session.close);
    final crop = await session.readQuestionCrop(
      1,
      const Rect.fromLTRB(.02, .07, .98, .22),
    );
    final decoded = img.decodePng(crop.png)!;
    expect(decoded.width, greaterThan(800));
    expect(decoded.height, greaterThan(120));
    expect(decoded.any((p) => p.r < 100 && p.g < 100 && p.b < 100), isTrue);
    final export = Platform.environment['SWORDNOTE_EXPORT_SCAN_CROPS'];
    if (export != null && export.isNotEmpty) {
      final directory = Directory(export);
      await directory.create(recursive: true);
      await File('${directory.path}/printed-equation-pdfium-crop.png')
          .writeAsBytes(crop.png);
    }
  });

  for (final raw in [r'$$x=4$$', r'$$\chi=A$$']) {
    testWidgets(
      'recognized scan remains editable and shows original crop: $raw',
      (t) async {
        t.view.physicalSize = const Size(390, 844);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.resetPhysicalSize);
        addTearDown(t.view.resetDevicePixelRatio);
        final session = await t.runAsync(
          () => openStudyPdfBytes(
            filename: 'scan.pdf',
            bytes: realRasterStudyPdf(),
            initialize: pdfrxInitialize,
          ),
        );
        addTearDown(session!.close);
        final page = await t.runAsync(() => session.readPage(1));
        var requests = 0;
        await t.pumpWidget(
          MaterialApp(
            home: PdfRasterQuestionScreen(
              session: session,
              page: page!,
              recognize: (_) async {
                requests++;
                return raw;
              },
            ),
          ),
        );
        await t.pumpAndSettle();
        final surface = find.byKey(const ValueKey('pdf-raster-mark-surface'));
        final bounds = t.getRect(surface);
        await t.dragFrom(
          bounds.topLeft + Offset(bounds.width * .05, bounds.height * .10),
          Offset(bounds.width * .53, bounds.height * .09),
        );
        await t.pumpAndSettle();
        await t.tap(find.byKey(const ValueKey('pdf-recognize-equation')));
        for (
          var i = 0;
          i < 60 && find.byType(TextVisualizationScreen).evaluate().isEmpty;
          i++
        ) {
          await t.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)),
          );
          await t.pump();
        }
        await t.pumpAndSettle();
        expect(requests, 1);
        expect(find.byKey(const ValueKey('pdf-question-crop')), findsOneWidget);
        expect(
          t
              .widget<SelectableText>(find.byKey(const ValueKey('pdf-ocr-raw')))
              .data,
          raw,
        );
        final field = t.widget<TextField>(
          find.byKey(const ValueKey('visualization-input')),
        );
        expect(field.controller!.text, raw == r'$$x=4$$' ? 'solve x=4' : '');
        if (raw != r'$$x=4$$') {
          expect(
            find.textContaining('could not be converted safely'),
            findsOneWidget,
          );
        }
        await reveal(t, find.byKey(const ValueKey('visualization-input')));
        await t.enterText(
          find.byKey(const ValueKey('visualization-input')),
          'solve x=9',
        );
        expect(
          t
              .widget<TextField>(
                find.byKey(const ValueKey('visualization-input')),
              )
              .controller!
              .text,
          'solve x=9',
        );
        expect(find.byType(TextVisualizationScreen), findsOneWidget);
      },
    );
  }

  test('raster-only PDF renders high-resolution bounded exact crop and rejects bad requests', () async {
    final s = await openStudyPdfBytes(
      filename: 'scan.pdf',
      bytes: realRasterStudyPdf(),
      initialize: pdfrxInitialize,
    );
    addTearDown(s.close);
    final p = await s.readPage(1);
    expect(p.source, isNull);
    expect(p.markLayout, isNull);
    expect(p.preview, isNotNull);
    final r = await s.readQuestionCrop(
      1,
      const Rect.fromLTRB(.05, .10, .60, .19),
    );
    expect(r.page, 1);
    expect(r.pdfDigest, s.pdfDigest);
    expect(r.imageDigest, sha256.convert(r.png).toString());
    expect(r.size.width, greaterThan(p.previewSize!.width * .55));
    expect(r.size.width, lessThanOrEqualTo(1600));
    expect(r.size.height, lessThanOrEqualTo(1600));
    expect(r.isUniformWhite, isFalse);
    final decoded = img.decodePng(r.png)!;
    expect(decoded.width, r.size.width);
    // The original printed first question is present, despite no text layer.
    expect(decoded.any((p) => p.r < 100 && p.g < 100 && p.b < 100), isTrue);
    final blank = await s.readQuestionCrop(
      1,
      const Rect.fromLTRB(.05, .35, .60, .44),
    );
    expect(img.decodePng(blank.png)!.any((p) => p.r < 100), isFalse);
    expect(blank.isUniformWhite, isTrue);
    final second = await s.readQuestionCrop(
      1,
      const Rect.fromLTRB(.05, .67, .60, .76),
    );
    expect(second.imageDigest, isNot(r.imageDigest));
    expect(img.decodePng(second.png)!.any((p) => p.r < 100), isTrue);
    // Optional host-only export for model A/B research. Never reads user data.
    final export = Platform.environment['SWORDNOTE_EXPORT_SCAN_CROPS'];
    if (export != null && export.isNotEmpty) {
      final dir = Directory(export);
      await dir.create(recursive: true);
      for (final (name, crop) in [
        ('linear', r),
        ('blank', blank),
        ('second', second),
      ]) {
        await File('${dir.path}/$name.png').writeAsBytes(crop.png);
      }
    }
    for (final invalid in [
      const Rect.fromLTRB(-.1, 0, .5, .5),
      const Rect.fromLTRB(0, 0, .001, .2),
      const Rect.fromLTRB(0, 0, 2, 1),
    ]) {
      await expectLater(s.readQuestionCrop(1, invalid), throwsFormatException);
    }
    await expectLater(
      s.readQuestionCrop(2, const Rect.fromLTRB(.05, .10, .60, .19)),
      throwsFormatException,
    );
    await s.close();
    await expectLater(
      s.readQuestionCrop(1, const Rect.fromLTRB(.05, .10, .60, .19)),
      throwsStateError,
    );
  });

  test('rotated physical page crop follows displayed coordinates', () async {
    final s = await openStudyPdfBytes(
      filename: 'rotated.pdf',
      bytes: realRasterStudyPdf(rotated: true),
      initialize: pdfrxInitialize,
    );
    addTearDown(s.close);
    final page = await s.readPage(1);
    expect(page.previewSize!.width, greaterThan(page.previewSize!.height));
    final first = await s.readQuestionCrop(
      1,
      const Rect.fromLTRB(.80, .05, .90, .60),
    );
    expect(first.isUniformWhite, isFalse);
    final blank = await s.readQuestionCrop(
      1,
      const Rect.fromLTRB(.50, .05, .65, .60),
    );
    expect(blank.isUniformWhite, isTrue);
  });

  for (final size in [const Size(390, 844), const Size(844, 390)]) {
    testWidgets(
      'scan review remains manual and shows exact crop in ${size.width.toInt()} layout',
      (t) async {
        t.view.physicalSize = size;
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.resetPhysicalSize);
        addTearDown(t.view.resetDevicePixelRatio);
        final session = await t.runAsync(
          () => openStudyPdfBytes(
            filename: 'scan.pdf',
            bytes: realRasterStudyPdf(),
            initialize: pdfrxInitialize,
          ),
        );
        addTearDown(session!.close);
        await t.pumpWidget(
          MaterialApp(home: PdfStudyReaderScreen(session: session)),
        );
        for (
          int i = 0;
          i < 40 && find.byTooltip('Mark image question').evaluate().isEmpty;
          i++
        ) {
          await t.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)),
          );
          await t.pump();
        }
        await t.pumpAndSettle();
        await t.tap(find.byTooltip('Mark image question'));
        await t.pumpAndSettle();
        final surface = find.byKey(const ValueKey('pdf-raster-mark-surface'));
        final bounds = t.getRect(surface);
        final button = find.byKey(const ValueKey('pdf-review-raster-region'));
        expect(t.widget<FilledButton>(button).onPressed, isNull);
        if (size.width < size.height) {
          final blankStart =
              bounds.topLeft + Offset(bounds.width * .05, bounds.height * .35);
          await t.dragFrom(
            blankStart,
            Offset(bounds.width * .50, bounds.height * .09),
          );
          await t.pumpAndSettle();
          await t.tap(button);
          for (
            int i = 0;
            i < 40 &&
                find.textContaining('completely white').evaluate().isEmpty;
            i++
          ) {
            await t.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 50)),
            );
            await t.pump();
          }
          await t.pumpAndSettle();
          expect(find.textContaining('completely white'), findsOneWidget);
          expect(find.byType(TextVisualizationScreen), findsNothing);
        }
        final currentBounds = t.getRect(surface);
        final start =
            currentBounds.topLeft +
            Offset(currentBounds.width * .05, currentBounds.height * .10);
        final end =
            currentBounds.topLeft +
            Offset(currentBounds.width * .58, currentBounds.height * .19);
        await t.dragFrom(start, end - start);
        await t.pumpAndSettle();
        expect(t.widget<FilledButton>(button).onPressed, isNotNull);
        await t.tap(button);
        for (
          int i = 0;
          i < 40 && find.byType(TextVisualizationScreen).evaluate().isEmpty;
          i++
        ) {
          await t.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)),
          );
          await t.pump();
        }
        await t.pumpAndSettle();
        final composer = t.widget<TextVisualizationScreen>(
          find.byType(TextVisualizationScreen),
        );
        expect(composer.initialText, isEmpty);
        expect(composer.onSaveSourceQuestion, isNull);
        await reveal(t, find.byKey(const ValueKey('pdf-question-crop')));
        expect(find.byKey(const ValueKey('pdf-question-crop')), findsOneWidget);
        expect(
          find.textContaining('transcription is not verified'),
          findsOneWidget,
        );
        final input = find.byKey(const ValueKey('visualization-input'));
        await reveal(t, input);
        await t.enterText(input, 'solve 2x+3=x+7');
        t.testTextInput.hide();
        await t.pumpAndSettle();
        final accept = find.byKey(const ValueKey('open-written-solver'));
        await reveal(t, accept);
        await t.tap(accept);
        await t.pumpAndSettle();
        final root = find.byKey(const ValueKey('solve-root-0'));
        await reveal(t, root);
        expect(t.widget<SelectableText>(root).data, contains('4'));
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox.shrink());
        await t.pumpAndSettle();
      },
    );
  }
}
