import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/formula_change.dart';
import 'package:swordnote/features/science_lab/formula_engine.dart';
import 'package:swordnote/features/science_lab/formula_integral.dart';
import 'package:swordnote/features/science_lab/formula_integral_screen.dart';
import 'package:swordnote/features/science_lab/text_visualization_screen.dart';

FormulaIntegralAnalyzer analyzer(
  String equation, {
  String axis = 'x',
  Map<String, double>? values,
  double? min,
  double? max,
}) {
  final model = FormulaParser().parse(equation).model!;
  final v = model.variables.firstWhere((v) => v.symbol == axis);
  return FormulaIntegralAnalyzer(
    FormulaChangeAnalyzer(
      model: model,
      axis: axis,
      values: values ?? model.samples,
      min: min ?? v.min,
      max: max ?? v.max,
    ),
  );
}

void main() {
  test(
    'polynomial area and midpoint convergence are independently computed',
    () {
      final a = analyzer('y=x^2');
      final coarse = a.estimate(-1, 1, rectangles: 4)!;
      final fine = a.estimate(-1, 1, rectangles: 64)!;
      expect(coarse.signed, closeTo(2 / 3, 1e-10));
      expect(coarse.geometric, closeTo(2 / 3, 1e-10));
      expect(coarse.midpointSigned, closeTo(.625, 1e-12));
      expect(
        (fine.midpointSigned - fine.signed).abs(),
        lessThan((coarse.midpointSigned - coarse.signed).abs()),
      );
      expect(fine.rectangles, hasLength(64));
      expect(fine.rectangles.first.left, -1);
      expect(fine.rectangles.last.right, 1);
      expect(a.areaUnit, isEmpty);
    },
  );

  test('signed versus geometric area, reversed bounds and zero function', () {
    final a = analyzer('y=x');
    final f = a.estimate(-1, 2)!;
    final reverse = a.estimate(2, -1)!;
    expect(f.signed, closeTo(1.5, 1e-9));
    expect(f.geometric, closeTo(2.5, 2e-5));
    expect(reverse.signed, closeTo(-f.signed, 1e-12));
    expect(reverse.midpointSigned, closeTo(-f.midpointSigned, 1e-12));
    expect(reverse.geometric, f.geometric);
    expect(reverse.midpointGeometric, f.midpointGeometric);
    final s = analyzer('y=sin(x)').estimate(-math.pi, math.pi)!;
    expect(s.signed, closeTo(0, 1e-9));
    expect(s.geometric, closeTo(4, 1e-6));
    final zero = analyzer('y=0*x').estimate(-1, 1)!;
    expect(zero.signed, 0);
    expect(zero.geometric, 0);
  });

  test(
    'fixed physical inputs stay immutable and product units are explicit',
    () {
      final values = {'m': 5.0, 'g': 8.0};
      final a = analyzer('F=mg', axis: 'm', values: values, min: 1, max: 10);
      values['g'] = 9;
      final result = a.estimate(2, 5)!;
      expect(result.signed, closeTo(84, 1e-10));
      expect(result.midpointSigned, closeTo(84, 1e-10));
      expect(a.areaUnit, 'N·kg');
      expect(a.relationship.values['g'], 8);
      expect(
        analyzer(
          'W=1/2mv^2',
          axis: 'v',
          values: {'m': 2, 'v': 3},
          min: 0,
          max: 10,
        ).areaUnit,
        'J·(m/s)',
      );
    },
  );

  test('rejects undefined, divergent, unstable or invalid intervals rather than returning invented area', () {
    final reciprocal = analyzer('y=1/x');
    expect(reciprocal.estimate(-1, 1), isNull);
    expect(reciprocal.estimate(0, 1), isNull);
    expect(reciprocal.estimate(1, 2)!.signed, closeTo(math.log(2), 1e-8));
    expect(analyzer('y=1/(x-0.123)').estimate(-1, 1), isNull);
    expect(analyzer('y=1/(x-0.123)^2').estimate(-1, 1), isNull);
    expect(analyzer('y=tan(x)').estimate(1, 2), isNull);
    // All four uniform grids can sample essentially the same zero crossings.
    expect(analyzer('y=sin(261120*pi*x)').estimate(0, 1), isNull);
    expect(analyzer('y=sqrt(x)').estimate(-1, 2), isNull);
    expect(analyzer('y=sqrt(x)').estimate(0, 1)!.signed, closeTo(2 / 3, 1e-4));
    expect(reciprocal.estimate(1, 1), isNull);
    expect(reciprocal.estimate(1, 1 + 1e-15), isNull);
    expect(reciprocal.estimate(1, 11), isNull);
    expect(reciprocal.estimate(double.nan, 1), isNull);
    expect(reciprocal.estimate(1, 2, rectangles: 10000), isNull);
    expect(
      analyzer('F=mg', axis: 'm', values: {'m': 2, 'g': -1}).estimate(1, 2),
      isNull,
    );
  });

  testWidgets(
    'recognized formula opens integral explorer, edits bounds and rectangles and preserves original formula',
    (tester) async {
      tester.view.physicalSize = const Size(360, 760);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        const MaterialApp(home: TextVisualizationScreen(initialText: 'y=x²')),
      );
      final submit = find.byKey(const ValueKey('visualize-submit'));
      await tester.ensureVisible(submit);
      await tester.pumpAndSettle();
      await tester.tap(submit);
      await tester.pumpAndSettle();
      final original = (tester.widget<Text>(
        find.byKey(const ValueKey('formula-readout')),
      )).data;
      final open = find.byKey(const ValueKey('explore-formula-integral'));
      await tester.scrollUntilVisible(
        open,
        180,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(open);
      await tester.pumpAndSettle();
      await tester.tap(open);
      await tester.pumpAndSettle();
      expect(find.text('Explore integrals'), findsOneWidget);
      final a = find.byKey(const ValueKey('integral-start')),
          b = find.byKey(const ValueKey('integral-end'));
      await tester.enterText(a, '-1');
      await tester.enterText(b, '1');
      FocusManager.instance.primaryFocus?.unfocus();
      tester.testTextInput.hide();
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('integral-signed'))).data,
        '≈ 0.6666667',
      );
      final four = find.byKey(const ValueKey('integral-rectangles-4'));
      await tester.ensureVisible(four);
      await tester.pumpAndSettle();
      await tester.tap(four);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<Text>(
              find.byKey(const ValueKey('integral-midpoint-signed')),
            )
            .data,
        'Signed ≈ 0.625',
      );
      final painter = tester
          .widgetList<CustomPaint>(find.byType(CustomPaint))
          .map((w) => w.painter)
          .whereType<IntegralGraphPainter>()
          .single;
      expect(painter.estimate.rectangles, hasLength(4));
      await tester.enterText(a, '1');
      await tester.enterText(b, '-1');
      FocusManager.instance.primaryFocus?.unfocus();
      tester.testTextInput.hide();
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('integral-signed'))).data,
        '≈ -0.6666667',
      );
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('integral-geometric')))
            .data,
        '≈ 0.6666667',
      );
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('formula-readout'))).data,
        original,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'invalid or singular bounds suppress stale estimates and shaded rectangles on compact screen',
    (tester) async {
      tester.view.physicalSize = const Size(360, 760);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          home: FormulaIntegralScreen(
            relationship: analyzer('y=1/x').relationship,
          ),
        ),
      );
      final a = find.byKey(const ValueKey('integral-start')),
          b = find.byKey(const ValueKey('integral-end'));
      await tester.enterText(a, '1');
      await tester.enterText(b, '2');
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('integral-signed')), findsOneWidget);
      await tester.enterText(a, '-1');
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('integral-unavailable')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('integral-signed')), findsNothing);
      expect(
        tester
            .widgetList<CustomPaint>(find.byType(CustomPaint))
            .map((w) => w.painter)
            .whereType<IntegralGraphPainter>(),
        isEmpty,
      );
      await tester.enterText(a, 'invalid');
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('integral-signed')), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
