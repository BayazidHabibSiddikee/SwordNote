import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/text_visualization_screen.dart';

void main() {
  const input = ValueKey('visualization-input');
  const solve = ValueKey('review-bare-equation');
  const accept = ValueKey('open-written-solver');
  testWidgets(
    'one uncertain OCR symbol is directly correctable and bare equation can be solved',
    (t) async {
      await t.pumpWidget(
        const MaterialApp(
          home: TextVisualizationScreen(
            initialText: 'x^□=4',
            handwritingReference: Text('Original ink'),
            recognitionSymbolAlternatives: {
              2: ['2', 'Z'],
            },
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.byKey(solve), findsNothing);
      expect(find.byKey(accept), findsNothing);
      final correct = find.byKey(const ValueKey('review-math-symbols'));
      await t.ensureVisible(correct);
      await t.tap(correct);
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('math-symbol-2-2')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('apply-math-symbol-review')));
      await t.pumpAndSettle();
      expect(t.widget<TextField>(find.byKey(input)).controller!.text, 'x^2=4');
      expect(find.text('Original ink'), findsOneWidget);
      await t.ensureVisible(find.byKey(solve));
      await t.tap(find.byKey(solve));
      await t.pumpAndSettle();
      expect(
        t.widget<TextField>(find.byKey(input)).controller!.text,
        'solve x^2=4',
      );
      await t.ensureVisible(find.byKey(accept));
      await t.tap(find.byKey(accept));
      await t.pumpAndSettle();
      final roots = [
        for (var i = 0; i < 2; i++) find.byKey(ValueKey('solve-root-$i')),
      ];
      for (final root in roots) {
        await t.ensureVisible(root);
        expect(root, findsOneWidget);
      }
      expect(t.widget<SelectableText>(roots.first).data, contains('-2'));
      expect(t.widget<SelectableText>(roots.last).data, contains('2'));
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'multi-variable formula or unresolved symbol does not offer single equation solver',
    (t) async {
      for (final value in ['F=mg', 'y=sin(xy)', 'x^□=4']) {
        await t.pumpWidget(
          MaterialApp(
            home: TextVisualizationScreen(
              key: ValueKey(value),
              initialText: value,
            ),
          ),
        );
        await t.pumpAndSettle();
        expect(find.byKey(solve), findsNothing);
        expect(find.byKey(accept), findsNothing);
      }
    },
  );
}
