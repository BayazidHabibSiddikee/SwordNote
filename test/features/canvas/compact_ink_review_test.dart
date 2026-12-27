import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/canvas/domain/ink_region_capture.dart';
import 'package:swordnote/features/canvas/presentation/selected_ink_preview.dart';
import 'package:swordnote/features/science_lab/text_visualization_screen.dart';

import '../../services/model/math_ocr_synthetic_fixtures.dart' as fixtures;

void main() {
  for (final size in [const Size(320, 640), const Size(720, 360)]) {
    testWidgets(
      'compact review preserves source and explicit graph acceptance at $size',
      (t) async {
        t.view.physicalSize = size;
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.resetPhysicalSize);
        addTearDown(t.view.resetDevicePixelRatio);
        final capture = InkRegionCapture.notebook(fixtures.equation());
        String? accepted;
        await t.pumpWidget(
          MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(1.5)),
              child: child!,
            ),
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: TextButton(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => TextVisualizationScreen(
                          initialText: 'V=1R',
                          recognitionAlternatives: const ['V=IR'],
                          handwritingReference: SelectedInkPreview(
                            capture: capture,
                          ),
                          onPreviewFormula: (source, _) => accepted = source,
                        ),
                      ),
                    ),
                    child: const Text('Review equation'),
                  ),
                ),
              ),
            ),
          ),
        );
        await t.tap(find.text('Review equation'));
        await t.pumpAndSettle();
        expect(find.byKey(const ValueKey('recognized-line-1')), findsNothing);
        expect(find.byType(SelectedInkPreview), findsOneWidget);
        expect(
          identical(
            t
                .widget<SelectedInkPreview>(find.byType(SelectedInkPreview))
                .capture,
            capture,
          ),
          true,
        );
        final option = find.byKey(const ValueKey('recognition-alternative-0'));
        await t.ensureVisible(option);
        await t.pumpAndSettle();
        await t.tap(option);
        await t.pumpAndSettle();
        expect(find.text('Use alternative'), findsNothing);
        final input = find.byKey(const ValueKey('visualization-input'));
        expect(t.widget<TextField>(input).controller!.text, 'V=IR');
        expect(accepted, isNull);
        // Accepting the interpretation is separate from selecting it.
        final preview = find.byKey(const ValueKey('smart-visual-preview'));
        await t.ensureVisible(preview);
        await t.pumpAndSettle();
        await t.tap(preview);
        await t.pumpAndSettle();
        expect(accepted, 'V=IR');
        expect(find.text('Review equation'), findsOneWidget);
        expect(t.takeException(), isNull);
      },
    );
  }
}
