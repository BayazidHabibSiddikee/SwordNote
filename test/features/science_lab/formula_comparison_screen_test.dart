import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/formula_engine.dart';
import 'package:swordnote/features/science_lab/formula_snapshot.dart';
import 'package:swordnote/features/science_lab/formula_visualization_screen.dart';
import 'package:swordnote/features/science_lab/formula_comparison_screen.dart';

Future<void> reveal(WidgetTester t, Finder f) async {
  if (f.evaluate().isEmpty) {
    t.state<ScrollableState>(find.byType(Scrollable).first).position.jumpTo(0);
    await t.pumpAndSettle();
    await t.scrollUntilVisible(
      f,
      140,
      scrollable: find.byType(Scrollable).first,
    );
  } else {
    await t.ensureVisible(f);
  }
  await t.pumpAndSettle();
}

void main() {
  testWidgets(
    'phone compares scenario B with same model and leaves original formula unchanged',
    (t) async {
      t.view.physicalSize = const Size(360, 760);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final model = FormulaParser().parse('F=mg').model!;
      final original = FormulaSnapshot.capture(
        source: 'F=mg',
        model: model,
        values: {'m': 5, 'g': 8},
        axis: 'm',
        domainMin: 1,
        domainMax: 10,
      );
      await t.pumpWidget(
        MaterialApp(
          home: FormulaVisualizationScreen(
            model: model,
            initialSnapshot: original,
          ),
        ),
      );
      final button = find.byKey(const ValueKey('compare-formula-curves'));
      await reveal(t, button);
      await t.tap(button);
      await t.pumpAndSettle();
      expect(find.text('Compare curves'), findsOneWidget);
      final g = find.byKey(const ValueKey('comparison-input-g'));
      await reveal(t, g);
      await t.enterText(g, '9.81');
      await t.testTextInput.receiveAction(TextInputAction.done);
      await t.pumpAndSettle();
      final delta = find.byKey(const ValueKey('comparison-difference'));
      await reveal(t, delta);
      expect(t.widget<Text>(delta).data, 'B − A = 9.05 N');
      expect(
        t.widget<Text>(find.byKey(const ValueKey('comparison-value-a'))).data,
        'A · F = 40.0 N',
      );
      await reveal(t, g);
      await t.enterText(g, '-1');
      await t.testTextInput.receiveAction(TextInputAction.done);
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('comparison-issue')), findsOneWidget);
      expect(find.byKey(const ValueKey('comparison-difference')), findsNothing);
      await reveal(t, g);
      await t.enterText(g, '9.81');
      await t.testTextInput.receiveAction(TextInputAction.done);
      await t.pumpAndSettle();
      await reveal(t, delta);
      expect(t.widget<Text>(delta).data, 'B − A = 9.05 N');
      await t.pageBack();
      await t.pumpAndSettle();
      expect(
        t.widget<Text>(find.byKey(const ValueKey('formula-readout'))).data,
        '40 N',
      );
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'tablet second formula explicit apply, rejects mismatch, valid comparison and undefined probe',
    (t) async {
      t.view.physicalSize = const Size(800, 1000);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final model = FormulaParser().parse('y=x^2').model!;
      await t.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(1.3)),
            child: child!,
          ),
          home: FormulaComparisonScreen(
            model: model,
            axis: 'x',
            values: model.samples,
            domainMin: -4,
            domainMax: 4,
          ),
        ),
      );
      final eq = find.byKey(const ValueKey('comparison-equation'));
      final apply = find.byKey(const ValueKey('comparison-apply'));
      await reveal(t, eq);
      await t.enterText(eq, 'y=t');
      await t.testTextInput.receiveAction(TextInputAction.done);
      await t.pumpAndSettle();
      await reveal(t, apply);
      await t.tap(apply);
      await t.pumpAndSettle();
      expect(find.textContaining('Both formulas must contain'), findsOneWidget);
      await reveal(t, eq);
      await t.enterText(eq, 'y=x');
      await t.testTextInput.receiveAction(TextInputAction.done);
      await t.pumpAndSettle();
      await reveal(t, apply);
      await t.tap(apply);
      await t.pumpAndSettle();
      final probe = find.byKey(const ValueKey('comparison-probe'));
      await reveal(t, probe);
      await t.enterText(probe, '3');
      await t.testTextInput.receiveAction(TextInputAction.done);
      await t.pumpAndSettle();
      final delta = find.byKey(const ValueKey('comparison-difference'));
      await reveal(t, delta);
      expect(t.widget<Text>(delta).data, 'B − A = -6.0');
      await reveal(t, eq);
      await t.enterText(eq, 'y=1/x');
      await t.testTextInput.receiveAction(TextInputAction.done);
      await t.pumpAndSettle();
      await reveal(t, apply);
      await t.tap(apply);
      await t.pumpAndSettle();
      await reveal(t, probe);
      await t.enterText(probe, '0');
      await t.testTextInput.receiveAction(TextInputAction.done);
      await t.pumpAndSettle();
      await reveal(t, delta);
      expect(t.widget<Text>(delta).data, 'B − A = Undefined');
      expect(t.takeException(), isNull);
    },
  );
}
