import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/text_visualization_screen.dart';

import 'chemical_composition_screen_test.dart' show reveal;

void main() {
  testWidgets(
    'student selects vector line, edits components, sees real result, resets and preserves note text',
    (t) async {
      t.view.physicalSize = const Size(360, 760);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(
        const MaterialApp(
          home: TextVisualizationScreen(
            initialText: 'Physics notes\nVectors (3, 4) + (-1, 2)',
          ),
        ),
      );
      final candidate = find.byKey(const ValueKey('recognized-line-2'));
      await reveal(t, candidate);
      await t.tap(candidate);
      await t.pumpAndSettle();
      final submit = find.byKey(const ValueKey('visualize-submit'));
      await reveal(t, submit);
      await t.tap(submit);
      await t.pumpAndSettle();
      expect(find.text('Vector study'), findsOneWidget);
      final diagram = find.byKey(const ValueKey('vector-diagram'));
      await reveal(t, diagram);
      final sum = find.byKey(const ValueKey('vector-sum'));
      await reveal(t, sum);
      expect(t.widget<SelectableText>(sum).data, '(2, 6)');
      final x = find.byKey(const ValueKey('vector-component-2'));
      await reveal(t, x);
      await t.enterText(x, '5');
      await t.testTextInput.receiveAction(TextInputAction.done);
      await t.pumpAndSettle();
      await reveal(t, sum);
      expect(t.widget<SelectableText>(sum).data, '(8, 6)');
      final magnitude = find.byKey(const ValueKey('vector-sum-magnitude'));
      await reveal(t, magnitude);
      expect(t.widget<SelectableText>(magnitude).data, '10');
      await reveal(t, x);
      await t.enterText(x, '1e309');
      await t.testTextInput.receiveAction(TextInputAction.done);
      await t.pumpAndSettle();
      final invalid = find.byKey(const ValueKey('vector-invalid'));
      await reveal(t, invalid);
      expect(sum, findsNothing);
      final reset = find.text('Reset original components');
      await reveal(t, reset);
      await t.tap(reset);
      await t.pumpAndSettle();
      await reveal(t, sum);
      expect(t.widget<SelectableText>(sum).data, '(2, 6)');
      await t.pageBack();
      await t.pumpAndSettle();
      final input = find.byKey(const ValueKey('visualization-input'));
      await reveal(t, input);
      expect(
        t.widget<TextField>(input).controller!.text,
        'Vectors (3, 4) + (-1, 2)',
      );
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'large-text tablet displays undefined angle of zero vectors and rejects malformed expression',
    (t) async {
      t.view.physicalSize = const Size(800, 1000);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(1.4)),
            child: child!,
          ),
          home: const TextVisualizationScreen(
            initialText: 'vectors (0, 0) + (0, 0)',
          ),
        ),
      );
      final submit = find.byKey(const ValueKey('visualize-submit'));
      await reveal(t, submit);
      await t.tap(submit);
      await t.pumpAndSettle();
      final angle = find.byKey(const ValueKey('vector-angle'));
      await reveal(t, angle);
      expect(t.widget<SelectableText>(angle).data, 'Undefined (zero vector)');
      await t.pageBack();
      await t.pumpAndSettle();
      final field = find.byKey(const ValueKey('visualization-input'));
      await reveal(t, field);
      await t.enterText(field, 'vectors (1, 2, 3) + (4, 5)');
      await t.pumpAndSettle();
      await reveal(t, submit);
      expect(t.widget<FilledButton>(submit).onPressed, isNull);
      expect(t.takeException(), isNull);
    },
  );
}
