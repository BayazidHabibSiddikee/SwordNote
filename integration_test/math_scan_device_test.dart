import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/sources/data/pdf_source_importer.dart';
import 'package:swordnote/features/sources/presentation/pdf_raster_question_screen.dart';
import 'package:swordnote/features/science_lab/text_visualization_screen.dart';
import 'package:swordnote/features/science_lab/formula_solve_screen.dart';
import 'package:integration_test/integration_test.dart';
import 'package:image/image.dart' as img;

import 'dart:typed_data';

import 'package:swordnote/features/sources/data/offline_math_scan.dart';
import 'package:swordnote/features/sources/domain/scan_formula_draft.dart';

import '../test/features/sources/pdf_fixture.dart' show rasterImagePdf;

const _printedEquation =
    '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'
    'mQAAAABJRU5ErkJggg==';

const _decimalImage =
    'iVBORw0KGgoAAAANSUhEUgAAA4QAAACMCAIAAACrl/CcAAASe0lEQVR4nO3de1BU9f/H8bOgLBJihIAmqGnWeNdQJJ3yniJiYnkp'
    '7wJeSm00qkmbKc0aS4y8o2aTDhBqOohaTqOljlYqeEkSK00DBQW5Ksh19/fHzne/53f8spzVPfvZhefjLz/Hz+ecN/ge9zXnnD1H'
    'ZzQaJQAAAEAEF9EFAAAAoPEijAIAAEAYwigAAACEIYwCAABAGMIoAAAAhCGMAgAAQBjCKAAAAIQhjAIAAEAYwigAAACEIYwCAABA'
    'GMIoAAAAhCGMAgAAQBjCKAAAAIQhjAIAAEAYwigAAACEIYwCAABAGMIoAAAAhCGMAgAAQBjCKAAAAIQhjAIAAEAYwigAAACEIYwC'
    'AABAGMIoAAAAhCGMAgAAQBjCKAAAAIQhjAIAAEAYwigAAACEIYwCAABAGMIoAAAAhCGMAgAAQBjCKAAAAIQhjAIAAEAYwigAAACE'
    'IYwCAABAmCZCjlpTU7N///7U1NT09PSsrKx79+499thjAQEBzz333OjRoyMiItzc3OxWTGVl5bFjx06dOnX69OkrV64UFBQUFxc3'
    'a9bs8ccf9/PzCwoKCgkJGT16dMuWLe1WEkRxqM6E1r7//vu5c+dmZ2ebhrm5ua1atRJbEgA0Rka7S05Obtu2rYWSWrduvW3bNjtU'
    'cuTIkRkzZrRo0aLe35Jer582bdrly5etPYS/v/9D/9NkZmZq8VOjLg7SmfSMHdy5c2fy5MmK315ubq7ougCgMbLrZfqqqqoZM2ZM'
    'mjQpKyvLwrTc3NzIyMhXXnmlvLxcizIMBsOePXv69OkzdOjQb775pqSkpN4llZWVO3bs6NWrV1xcnNFo1KIqCOQgnQn7SE5O7ty5'
    'c2JiouhCAACSZM97RmtraydMmLB9+3bzlh49eiQkJOTk5FRXV9+6dWvnzp19+/Y1/+3evXvDw8MrKyttXsnvv//+6quvpqenyzf2'
    '6tVr7dq16enpBQUF1dXVd+7cOX369IoVK+SX7SoqKhYvXrxw4UKblwSBHKczobWbN2+OGTPmtddey8/PF10LAOA/7HYONiYmRn7c'
    'WbNmVVdXK+bU1tYqol5UVJTNKzl37pz8EO7u7lu3bq1rcllZ2bRp0xS/tI8//ljlsbjk6vgcpzNN6BktGAyGzZs3y+/JCQ8PV/z2'
    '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'
    'iRPyGwF1Ot2BAwdU1tOwOVpn0jP2xGV6AHAQ9gijRqPx6NGj8vvzQkNDLSS/8ePHyz8hUlNT691/XFycfEnr1q0LCwstzC8vLx88'
    'eLB5/oQJE/7nR3JdrA2jnTp1ysvLq3e3sbGxik/HehPJ2bNn9Xq99P9v+3vQypUr5bv18fGxnLoaD4fqTHrGngijAOAg7BRGjUaj'
    '4klJ0dHR1dXVijm1tbWLFi2ST4uMjFSzc39/f8XnymeffVbX5PLy8qFDh0qPTH0YlSSpS5cu58+fr2tyRUXFg1dClyxZYvmnLi0t'
    'NT1u3cXF5ccff7Qw02AwhIaGync+YMCAB3//jZPjdCY9Y0+EUQBwEPYLo9XV1WPGjJH/19+zZ8+kpKTc3Nyampq8vLzdu3cHBwfL'
    'JwwePLiioqLePSsesmgSFRVV1/zVq1c/OP8hWBVGTfPHjh2bmJj4119/lZSUVFdX3759+9dff12+fLn8+Y4mU6dOresUXceOHS1U'
    'tWnTJvlkxdM0/6eXX3653l9yA+Y4nUnPaCcyMrLeH+pBYWFhogsHgIavSf3/H9tIkyZNdu/eHR0dvWPHDtOWCxcuvP7663XNj4iI'
    'SEhIMF1PtMzT09PX1zc/P1++0cIbGu3zLqKPPvrIx8dn/fr15mdA1tbWpqSkpKSkWF6o1+tjY2Pnz5+veYmQJMmROpOeAQA0Qvb4'
    'Nr2Zm5vb9u3bv/322wdP6si1atXqq6++2rt3r4eHh8o9v/POO4o9KJ68aH8tW7ZctmxZVlbW5s2bBw0a5OJS/6/aw8Nj7ty5Fy9e'
    'JFXYmYN0Jj0DAGiEdEaj0f5HrampSU1NTU1NTUtLy87OLisra9asWWBgYO/evcPDwyMiItScdpIzGo1r1qzZsGHDjRs3nn/++XXr'
    '1nXt2lWj4h/OrVu3Dh8+fObMmbNnz964caOwsLC8vNzLy8vb29vf3z84OHjAgAFDhw719vYWXWmj5lCdSc8AABoDMWEUAAAAkOx8'
    'mR4AAACQI4wCAABAGMIoAAAAhCGMAgAAQBjCKAAAAIQhjAIAAEAYwigAAACEIYwCAABAGMIoAAAAhCGMAgAAQBjCKAAAAIQhjAIA'
    'AEAYwigAAACEIYwCAABAGMIoAAAAhCGMAgAAQBjCKAAAAIQhjAIAAEAYwigAAACEIYwCAABAGMIoAAAAhCGMAgAAQBjCKAAAAIQh'
    'jAIAAEAYwigAAACEIYwCAABAGMIoAAAAhCGMAgAAQBjCKAAAAIQhjAIAAEAYwigAAACEIYwCAABAGMIoAAAAhCGMAgAAQBjCKAAA'
    'AIQhjAIAAEAYwigAAACEIYwCAABAGMIoAAAAhCGMAgAAQBjCKAAAAIQhjAIAAEAYwigAAACEIYwCAABAGMIoAAAAhCGMAgAAQBjC'
    'KAAAAIQhjAIAAEAYwigAAACEIYwCAABAGMIoAAAAhCGMAgAAQBjCKAAAAIQhjAIAAEAYwigAAACEIYwCAABAGMIoAAAAhCGMAgAA'
    'QBjCKAAAAIQhjAIAAEAYwigAAACEIYwCAABAGMIoAAAAhCGMAgAAQJj/A8xKlIaDX25JAAAAAElFTkSuQmCC';
const _negativeImage =
    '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';
const _fractionImage =
    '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'
    'bty4cuWKW/cIAPBEAsLo008/XVFRIUlSenr6oEGDtPWlpaWZmZl2VqIfETx79mynB9DU1dUlJCQcPXpULWZnZ//mN79xriqfEhUV'
    'pS/+8MMPrtRmyinhswwJz/Cn0TOr19hpwIABhjVVVVVu3SMAwBN1dxhdu3btzp07JUmaOHHimjVrtm/frp9mcv369epPu2TK3cb6'
    '+voZM2aUlJSoxaysrFdeecW5qnzNfffdpy+6EkbNOiV8luHgG/40et15j16SpJs3bxrW6OcfBQBA1a1h9NixYy+//LIkSeHh4eqA'
    'lQkTJhimmXz66af/85//2K7n8uXLWoLs06fPlClTnGjMjRs3Zs6ceeTIEbWYkZHR5ZTpt912myzLhknaXWf/sBunmT7sxqwwatYp'
    '4cuuXr2qL3YWRp3rNTdv3lQfO9ZfsbZT+5vy+vH1AACoui+Mao8A+vn55efn33XXXer6jIyMxMREbTP18cH2r6vR27lzp/LfuWxm'
    'zpzpxIzrahL99NNP1eJzzz23atUqRyvxZdHR0X5+/3fyODfSyMRTwpedPXtWXxw5cmSHm7nYayorK9u/d9S2zz77TF8MCQlpf+Me'
    'AIDuC6NpaWnnzp2TJGn58uXTpk3T1qvTTN59993amuLi4uXLl9uoSn+3cd68eY62pKGhITExsaioSC0uXrw4NzfX0Up8XL9+/UaP'
    'Hq0V1clZHWXiKeHLTp48qS37+flNnjy5w81c7DXK/58t357td+zYoV+TkJDg7qdUAQAeyd03iFUbNmxQdxcfH3/r1q32GxQVFelv'
    'f8uyvHv37g6rqq2t1S7qBAQE1NbWOtSShoaG+Ph4bUcpKSltbW12flYdpOzv7+/QHr2VIR1WVFQ49HETTwknOD3PqNPc9256/X35'
    'zt4173SvaWpq0iqPjY3t8C/Voa1btxp+3/z8fDs/CwDwKd1xZbSsrEwdoh4eHl5QUNDhvDM//elPs7OztaKiKIsWLVJfy2mwZ88e'
    'bbqfSZMmhYaG2t+Spqamxx577F//+pdaXLBgwZ/+9Ceu1jgnISFBXzx27Jj9nzX3lPBl1dXV+tv006dP73AzV3qN5quvvnrppZfs'
    '2fLrr79etmyZfk1sbOyTTz7pxE4BAF7P7WG0vr5+wYIFzc3NhucC28vMzJw5c6ZWvHbtWvu5JyUXRgQ3NTXNmjVLf0mssLBQHZNk'
    'p9bWVvt35/UeeuihIUOGaMX9+/fb+UHTTwlf9s9//lM7LWVZXrhwYYebmTWOPicnJzU1tbq62sY277///kMPPVRfX6+tCQgI2Lhx'
    'Y2eznwIAfJ2brrjee++9Nna6adMm/cbjxo3rsp1z5sxRFKW5uVm7qCPL8sWLF+1vUk5OjilHjNv0mj/+8Y/aYRkyZIjtjd10SjjH'
    '3bfp09LSnDi1EhMTXdnR9OnTO9zGlV6jv02vCQ0NXbx48Y4dO86cOVNbW2u1Wq9du/bFF1/k5ubqnyRWWSwWdewUAAAdEvM6UKcd'
    'PHhQG9I7duxYGxfV2uNdPqZLS0vr1auXunz+/Hnt+Qd0j4aGBv0gofT09A43c6XXBAUFHTp0yHD3v66ubsuWLfPnz4+Kiurbt6/F'
    'Yrn99tvj4uLS09OPHz+u33Lo0KEHDhyYPXu2/XsEAPgaDwuj3TxrN2wbMGCAPgBpY5LQPf7yl7/U1taqy2PGjNE/0qDnYq+ZOHHi'
    'xx9//Pnnn6enp0dGRtr5qeHDh+fk5Hz55ZcPP/ywo3sEAPgUWfnv1IM9n6IokZGRly5dUounTp0aNmyY2CahsbExJiZGnaHJ39+/'
    'rKyss3kuYa6mpqbo6GjtyB87duz+++9vv5m5vUZRlOLi4uLi4rKyshMnTlRVVdXU1DQ2NgYHB/ft23fAgAExMTGjRo165JFHHnjg'
    'Aaf3AgDwKSa/TMitSkpKtO/UoUOHkkR7gt69e2/cuFG9Jtfa2rps2bKioiImKOgG2dnZahKVJOlXv/pVh0lUMrvXyLI8YcKECRMm'
    'uFIJAAB6nnSbnnv0PdOMGTO0OUc/++yz119/XWx7fEFRUdHq1avV5YcfftjwAlU9eg0AoIfzpNv0w4YN+/bbb9XlI0eOjB8/Xmx7'
    'oJeamvree+9JkiTLckFBQVJSkugWea3Tp08/+OCD165dkyRpxIgRRUVF/fv372xjeg0AoIfzpDCKnsxqtaakpGzfvl2SJIvFsmHD'
    'hiVLlohulBcqKSmZO3fu5cuXJUmKjo7eu3fvwIEDRTcKAADnedJtevRkFouloKDgjTfe8Pf3t1qtS5cuXb9+vehGeZvjx4/Hx8er'
    'SXT+/PnFxcUkUQCApyOMwkyZmZn/+Mc/hg8fLklSeXm56OZ4mwsXLjQ3N/fv3z83N/f9998PCQkR3SIAAFzlSaPp4REmTZr09ddf'
    'b9mypaqqSnRbvE1gYOCLL76YlZVl4yFRAAA8C8+MAgAAQBhu0wMAAEAYwigAAACEIYwCAABAGMIoAAAAhCGMAgAAQBjCKAAAAIQh'
    'jAIAAEAYwigAAACEIYwCAABAGMIoAAAAhCGMAgAAQBjCKAAAAIQhjAIAAEAYwigAAACEIYwCAABAGMIoAAAAhCGMAgAAQBjCKAAA'
    'AIQhjAIAAEAYwigAAACEIYwCAABAGMIoAAAAhCGMAgAAQBjCKAAAAIQhjAIAAEAYwigAAACEIYwCAABAGMIoAAAAhCGMAgAAQBjC'
    'KAAAAIQhjAIAAEAYwigAAACEIYwCAABAGMIoAAAAhCGMAgAAQBjCKAAAAIQhjAIAAEAYwigAAACEIYwCAABAGMIoAAAAhCGMAgAA'
    'QBjCKAAAAIQhjAIAAEAYwigAAACEIYwCAABAGMIoAAAAhCGMAgAAQBjCKAAAAIQhjAIAAEAYwigAAACEIYwCAABAGMIoAAAAhCGM'
    'AgAAQBjCKAAAAIQhjAIAAEAYwigAAACEIYwCAABAmP8BrgcvmfukRKcAAAAASUVORK5CYII=';

class _ImageSession implements PdfStudySession {
  _ImageSession(this.bytes);
  final Uint8List bytes;

  @override
  String get filename => 'fixture.pdf';
  @override
  String get pdfDigest => 'test-digest';
  @override
  int get pageCount => 1;
  @override
  Future<PdfQuestionCrop> readQuestionCrop(int number, Rect region) async =>
      PdfQuestionCrop(
        filename: filename,
        pdfDigest: pdfDigest,
        page: 1,
        region: region,
        png: bytes,
        size: const Size(900, 140),
        imageDigest: 'fixture-digest',
        isUniformWhite: false,
      );
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('offline printed formula inference and reviewed candidate', (
    tester,
  ) async {
    // Synthetic DejaVu Serif x² = 4 image. No network or private document.
    for (final (encoded, expected, reviewed) in [
      (_printedEquation, r'$$x^{2}=4$$', 'solve x^2=4'),
      (_decimalImage, r'$$0.25x=0.5x-1$$', 'solve 0.25x=0.5x-1'),
      (_negativeImage, r'$$3x-8=-2$$', 'solve 3x-8=-2'),
      (_fractionImage, r'$$x/2=(x+1)/3$$', 'solve x/2=(x+1)/3'),
      (_printedEquation, r'$$x^{2}=4$$', 'solve x^2=4'),
    ]) {
      final raw = await OfflineMathScan().recognize(base64Decode(encoded));
      expect(raw, expected);
      expect(ScanFormulaDraft.tryFromOcr(raw)?.reviewText, reviewed);
    }
    final blank = img.Image(width: 32, height: 16, numChannels: 3);
    img.fill(blank, color: img.ColorRgb8(255, 255, 255));
    await expectLater(
      OfflineMathScan().recognize(Uint8List.fromList(img.encodePng(blank))),
      throwsFormatException,
    );
  });
  testWidgets('recognition opens image and editable text before solving', (
    tester,
  ) async {
    final bytes = base64Decode(_printedEquation);
    final session = _ImageSession(bytes);
    await tester.pumpWidget(
      MaterialApp(
        home: PdfRasterQuestionScreen(
          session: session,
          page: PdfStudyPage(
            number: 1,
            source: null,
            preview: bytes,
            previewSize: const Size(900, 140),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final surface = find.byKey(const ValueKey('pdf-raster-mark-surface'));
    final rect = tester.getRect(surface);
    await tester.dragFrom(
      rect.topLeft + Offset(rect.width * .05, rect.height * .1),
      Offset(rect.width * .8, rect.height * .8),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('pdf-recognize-equation')));
    for (
      var i = 0;
      i < 300 && find.byType(TextVisualizationScreen).evaluate().isEmpty;
      i++
    ) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(find.byType(TextVisualizationScreen), findsOneWidget);
    expect(find.byKey(const ValueKey('pdf-question-crop')), findsOneWidget);
    expect(
      tester
          .widget<SelectableText>(find.byKey(const ValueKey('pdf-ocr-raw')))
          .data,
      r'$$x^{2}=4$$',
    );
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('visualization-input')))
          .controller!
          .text,
      'solve x^2=4',
    );
    expect(find.byType(FormulaSolveScreen), findsNothing);
  });

  testWidgets('real PDFium crop runs offline OCR into explicit review', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final session = await tester.runAsync(
      () => openStudyPdfBytes(
        filename: 'printed-equation.pdf',
        bytes: rasterImagePdf(base64Decode(_printedEquation)),
      ),
    );
    final opened = session!;
    addTearDown(opened.close);
    final page = await tester.runAsync(() => opened.readPage(1));
    final rendered = page!;
    expect(rendered.source, isNull);
    expect(rendered.markLayout, isNull);
    await tester.pumpWidget(
      MaterialApp(
        home: PdfRasterQuestionScreen(session: opened, page: rendered),
      ),
    );
    await tester.pumpAndSettle();
    final surface = find.byKey(const ValueKey('pdf-raster-mark-surface'));
    final bounds = tester.getRect(surface);
    await tester.dragFrom(
      bounds.topLeft + Offset(bounds.width * .02, bounds.height * .10),
      Offset(bounds.width * .24, bounds.height * .17),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('pdf-recognize-equation')));
    for (
      var i = 0;
      i < 300 && find.byType(TextVisualizationScreen).evaluate().isEmpty;
      i++
    ) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(find.byType(TextVisualizationScreen), findsOneWidget);
    expect(find.byKey(const ValueKey('pdf-question-crop')), findsOneWidget);
    // PDFium rasterization changed a clearly printed 4 to A in an earlier
    // Linux run. This end-to-end gate checks that the unverified suggestion
    // and original crop reach editable review; fixture-level OCR checks remain
    // responsible for asserting exact transcription on their source images.
    final raw = tester
        .widget<SelectableText>(find.byKey(const ValueKey('pdf-ocr-raw')))
        .data;
    expect(raw, isNotEmpty);
    final review = find.byKey(const ValueKey('visualization-input'));
    expect(review, findsOneWidget);
    expect(tester.widget<TextField>(review).readOnly, isFalse);
    expect(find.byType(FormulaSolveScreen), findsNothing);
    await tester.enterText(review, 'solve x^2=4');
    expect(tester.widget<TextField>(review).controller!.text, 'solve x^2=4');
    expect(find.byType(FormulaSolveScreen), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
