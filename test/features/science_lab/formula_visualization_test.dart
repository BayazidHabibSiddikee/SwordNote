import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/text_visualization_screen.dart';
import 'package:swordnote/features/science_lab/formula_snapshot.dart';
import 'package:swordnote/features/science_lab/formula_engine.dart';

void main() {
  testWidgets(
    'recognized weight formula opens real computed result and edits variables',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        const MaterialApp(home: TextVisualizationScreen(initialText: 'F = mg')),
      );
      expect(find.text('Validated input'), findsOneWidget);
      await tester.ensureVisible(
        find.byKey(const ValueKey('visualize-submit')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('visualize-submit')));
      await tester.pumpAndSettle();
      expect(find.text('Weight & gravity'), findsOneWidget);
      expect(find.text('49.05 N'), findsOneWidget);
      final mass = find.byKey(const ValueKey('formula-input-m'));
      await tester.scrollUntilVisible(
        mass,
        180,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.enterText(mass, '10');
      await tester.pumpAndSettle();
      expect(find.text('98.1 N'), findsOneWidget);
      await tester.enterText(mass, '-1');
      await tester.pumpAndSettle();
      expect(
        find.text('No valid result for the current input'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'corrected work equation opens a zero result and saves its exact source',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      FormulaSnapshot? saved;
      await tester.pumpWidget(
        MaterialApp(
          home: TextVisualizationScreen(
            initialText: 'W = ½mv²',
            onSaveFormula: (snapshot) async {
              saved = snapshot;
            },
          ),
        ),
      );
      final field = find.byKey(const ValueKey('visualization-input'));
      await tester.ensureVisible(field);
      const corrected = 'W = 0 × .5 × m × v²';
      await tester.enterText(field, corrected);
      FocusManager.instance.primaryFocus?.unfocus();
      tester.testTextInput.hide();
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(field).controller!.text, corrected);
      final submit = find.byKey(const ValueKey('visualize-submit'));
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(find.text('Function relationship'), findsOneWidget);
      expect(find.text('Net work from rest'), findsNothing);
      final readout = find.byKey(const ValueKey('formula-readout'));
      expect(tester.widget<Text>(readout).data, '0');
      await tester.tap(find.byTooltip('Save visualization to notebook'));
      await tester.pumpAndSettle();
      expect(saved!.source, corrected);
      final reopened = FormulaSnapshot.decode(saved!.encode());
      expect(reopened.model.scene, FormulaScene.generic);
      expect(reopened.model.evaluate(reopened.values), 0);
    },
  );

  testWidgets(
    'math expression leads to relationship chart instead of projectile',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: TextVisualizationScreen(initialText: 'y = 1/x'),
        ),
      );
      await tester.ensureVisible(
        find.byKey(const ValueKey('visualize-submit')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('visualize-submit')));
      await tester.pumpAndSettle();
      expect(find.text('Function relationship'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Relationship graph'),
        160,
        scrollable: find.byType(Scrollable).first,
      );
      expect(
        find.textContaining(
          'Undefined, out-of-window, or discontinuous samples',
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );
}
