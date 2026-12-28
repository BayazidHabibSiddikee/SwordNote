import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/canvas/domain/ink_region_capture.dart';
import 'package:swordnote/features/canvas/presentation/selected_ink_preview.dart';
import 'package:swordnote/features/science_lab/text_visualization_screen.dart';

import '../../services/model/math_ocr_synthetic_fixtures.dart' as fixtures;

void main() {
  for (final size in [const Size(320, 640), const Size(720, 360)]) {
    testWidgets('multiple corrections retain case and digits at $size', (
      t,
    ) async {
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
                .copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: TextVisualizationScreen(
            initialText: 'X=Z+3',
            recognitionAlternatives: const ['x=Z+3', 'X=z+3', 'X=2+3', 'x=z+3'],
            recognitionSymbolAlternatives: const {
              0: ['x'],
              2: ['z', '2'],
            },
            handwritingReference: SelectedInkPreview(capture: capture),
            onPreviewFormula: (source, _) => accepted = source,
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(t.takeException(), isNull, reason: "initial composer");
      final open = find.byKey(const ValueKey('review-math-symbols'));
      final input = find.byKey(const ValueKey('visualization-input'));
      Future<void> tapVisible(Finder f) async {
        await t.ensureVisible(f);
        await t.pumpAndSettle();
        await t.tap(f);
        await t.pumpAndSettle();
        expect(t.takeException(), isNull, reason: "after tapping $f");
      }

      await tapVisible(open);
      await tapVisible(find.byKey(const ValueKey('math-symbol-0-x')));
      await tapVisible(find.byKey(const ValueKey('math-symbol-2-2')));
      expect(
        t
            .widget<Text>(
              find.byKey(const ValueKey('math-symbol-review-preview')),
            )
            .data,
        'x=2+3',
      );
      await tapVisible(find.byKey(const ValueKey('apply-math-symbol-review')));
      expect(t.widget<TextField>(input).controller!.text, 'x=2+3');
      expect(accepted, isNull);
      expect(
        identical(
          t.widget<SelectedInkPreview>(find.byType(SelectedInkPreview)).capture,
          capture,
        ),
        isTrue,
      );

      // Editing after review must not be silently overwritten by a new choice.
      await t.ensureVisible(input);
      await t.enterText(input, 'my own edit');
      await t.testTextInput.receiveAction(TextInputAction.done);
      await t.pumpAndSettle();
      await tapVisible(open);
      await tapVisible(find.byKey(const ValueKey('math-symbol-2-z')));
      await tapVisible(find.byKey(const ValueKey('apply-math-symbol-review')));
      await tapVisible(find.text('Keep input'));
      expect(t.widget<TextField>(input).controller!.text, 'my own edit');

      // Cancel leaves the reviewed transcript and draft unchanged.
      await tapVisible(open);
      await tapVisible(find.text('Cancel'));
      expect(t.widget<TextField>(input).controller!.text, 'my own edit');
      expect(t.takeException(), isNull);
    });
  }
}
