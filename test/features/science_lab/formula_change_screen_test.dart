import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/formula_engine.dart';
import 'package:swordnote/features/science_lab/formula_snapshot.dart';
import 'package:swordnote/features/science_lab/formula_visualization_screen.dart';
import 'package:swordnote/features/science_lab/formula_change.dart';
import 'package:swordnote/features/science_lab/formula_change_screen.dart';

void main() {
  testWidgets(
    'real formula graph opens change workspace; edits compare without replacing saved inputs',
    (tester) async {
      tester.view.physicalSize = const Size(360, 760);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final model = FormulaParser().parse('F=mg').model!;
      final original = FormulaSnapshot.capture(
        source: 'F=mg',
        model: model,
        values: {'m': 5, 'g': 8},
        axis: 'm',
        domainMin: 1,
        domainMax: 10,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: FormulaVisualizationScreen(
            model: model,
            initialSnapshot: original,
          ),
        ),
      );
      final explore = find.byKey(const ValueKey('explore-formula-change'));
      await tester.scrollUntilVisible(
        explore,
        180,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(explore);
      await tester.pumpAndSettle();
      await tester.tap(explore);
      await tester.pumpAndSettle();
      expect(find.text('Explore change'), findsOneWidget);
      await tester.enterText(find.byKey(const ValueKey('change-point-a')), '2');
      await tester.enterText(find.byKey(const ValueKey('change-point-b')), '5');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      final secant = find.byKey(const ValueKey('change-secant'));
      await tester.scrollUntilVisible(
        secant,
        140,
        scrollable: find.byType(Scrollable).first,
      );
      expect(tester.widget<Text>(secant).data, contains('8.0 N/kg'));
      final rate = find.byKey(const ValueKey('change-local-rate'));
      await tester.scrollUntilVisible(
        rate,
        140,
        scrollable: find.byType(Scrollable).first,
      );
      expect(tester.widget<Text>(rate).data, contains('8.0 N/kg'));
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('formula-readout')), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('formula-readout'))).data,
        '40 N',
      );
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'tablet large text and invalid A show no derivative instead of fake result',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final model = FormulaParser().parse('y=1/x').model!;
      final analyzer = FormulaChangeAnalyzer(
        model: model,
        axis: 'x',
        values: model.samples,
        min: -4,
        max: 4,
      );
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(1.3)),
            child: child!,
          ),
          home: FormulaChangeScreen(analyzer: analyzer),
        ),
      );
      await tester.enterText(find.byKey(const ValueKey('change-point-a')), '0');
      await tester.enterText(find.byKey(const ValueKey('change-point-b')), '2');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      final unavailable = find.textContaining('Unavailable: the center');
      await tester.scrollUntilVisible(
        unavailable,
        160,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.byKey(const ValueKey('change-local-rate')), findsNothing);
      expect(find.byKey(const ValueKey('change-secant')), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
