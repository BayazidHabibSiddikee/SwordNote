import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/formula_change.dart';
import 'package:swordnote/features/science_lab/formula_engine.dart';
import 'package:swordnote/features/science_lab/formula_integral.dart';
import 'package:swordnote/features/science_lab/formula_snapshot.dart';
import 'package:swordnote/features/science_lab/formula_visualization_screen.dart';
import 'package:swordnote/features/science_lab/text_visualization_screen.dart';

import 'chemical_composition_screen_test.dart' show reveal;

final parser = FormulaParser();

FormulaModel model(String source) => parser.parse(source).model!;

void noBridge(FormulaPlot p, double x) {
  expect(p.hasGaps, isTrue, reason: 'a break at $x must be visible');
  expect(
    p.segments.any((s) => s.first.x < x && s.last.x > x),
    isFalse,
    reason: 'no displayed segment may bridge $x',
  );
  expect(p.segments.any((s) => s.last.x < x), isTrue);
  expect(p.segments.any((s) => s.first.x > x), isTrue);
}

void main() {
  test('real tangent pole is undefined, distinguishable nearby values remain finite', () {
    for (final input in [
      'y=tan(pi/2)',
      'y=tan(3*pi/2)',
      'y=tan(-pi/2)',
      'y=2+tan(pi/2)',
      'y=0*tan(pi/2)',
    ]) {
      expect(parser.parse(input).valid, false, reason: input);
    }
    final f = model('y=tan(x)');
    for (final x in [
      math.pi / 2,
      -math.pi / 2,
      3 * math.pi / 2,
      -3 * math.pi / 2,
    ]) {
      expect(f.evaluate({'x': x}), isNull);
      for (final delta in [-1e-8, 1e-8, 1e-12]) {
        final near = x + delta;
        final actual = f.evaluate({'x': near});
        expect(
          actual,
          isNotNull,
          reason: '$near is distinguishable from pole $x',
        );
        expect(actual!, closeTo(math.tan(near), math.tan(near).abs() * 1e-12));
      }
    }
    expect(f.evaluate({'x': 0}), 0);
    expect(f.evaluate({'x': math.pi / 4}), closeTo(1, 1e-12));
  });

  test('zero powers, negative bases and explicit precedence keep school real-domain semantics', () {
    expect(parser.parse('y=0^0').valid, false);
    expect(parser.parse('y=0^(-2)').valid, false);
    expect(model('y=0^2').evaluate({'x': 1}), 0);
    final f = model('y=x^0');
    expect(f.evaluate({'x': 0}), isNull);
    expect(f.evaluate({'x': -2}), 1);
    expect(f.evaluate({'x': 2}), 1);
    expect(model('y=(-2)^3').evaluate({'x': 1}), -8);
    expect(parser.parse('y=(-2)^0.5').valid, false);
    expect(model('y=-2^2').evaluate({'x': 1}), -4);
    expect(model('y=(-2)^2').evaluate({'x': 1}), 4);
    expect(model('y=2^3^2').evaluate({'x': 1}), 512);
    noBridge(
      f.plot('x', {}, domainMin: -.91, domainMax: 1.03, sampleCount: 51)!,
      0,
    );
  });

  test('off-grid removable singularities cut curves, even if function looks constant', () {
    for (final source in [
      'y=(x-0.013)/(x-0.013)',
      'y=(x-0.013)^2/(x-0.013)^2',
      'y=sin(x-0.013)/sin(x-0.013)',
      'y=sin((x-0.013)/(x-0.013))',
    ]) {
      final f = model(source);
      expect(f.evaluate({'x': .013}), isNull, reason: source);
      expect(f.evaluate({'x': 1}), isNotNull);
      noBridge(
        f.plot('x', {}, domainMin: -2, domainMax: 2, sampleCount: 161)!,
        .013,
      );
      expect(f.crossesKnownDomainBreak('x', {}, 0, .02), true);
      expect(f.crossesKnownDomainBreak('x', {}, .02, .04), false);
    }
    final quadratic = model('y=(x^2-0.04)/(x^2-0.04)');
    final p = quadratic.plot(
      'x',
      {},
      domainMin: -.91,
      domainMax: 1.03,
      sampleCount: 51,
    )!;
    noBridge(p, -.2);
    noBridge(p, .2);
  });

  test('known periodic poles split sampled segments, and fixed parameters move domain breaks', () {
    final f = model('y=tan(4*x)');
    final p = f.plot('x', {}, domainMin: -2, domainMax: 2, sampleCount: 201)!;
    for (final x in [
      -3 * math.pi / 8,
      -math.pi / 8,
      math.pi / 8,
      3 * math.pi / 8,
    ]) {
      noBridge(p, x);
    }
    final g = model('y=(x-a)/(x-a)');
    for (final a in [.013, -.123]) {
      expect(g.evaluate({'a': a, 'x': a}), isNull);
      noBridge(
        g.plot('x', {'a': a}, domainMin: -2, domainMax: 2, sampleCount: 161)!,
        a,
      );
    }
    final log = model('y=ln((x-0.013)^2)');
    noBridge(
      log.plot('x', {}, domainMin: -2, domainMax: 2, sampleCount: 161)!,
      .013,
    );
  });

  test(
    'ordinary continuous controls and near-zero nonzero denominator stay valid',
    () {
      for (final source in [
        'y=(x^2+1)/(x^2+1)',
        'y=1/(x-x+0.01)',
        'y=x^2',
        'y=cos(x)',
        'y=sqrt(x^2)',
      ]) {
        final f = model(source);
        final p = f.plot('x', {}, domainMin: -2, domainMax: 2)!;
        expect(p.hasGaps, false, reason: source);
        expect(p.segments.single.first.x, -2);
        expect(p.segments.single.last.x, 2);
      }
      final n = model('y=1/(x-0.013)');
      expect(n.evaluate({'x': .013 + 1e-12}), isNotNull);
      expect(
        model('y=1/0.0000000000000001').evaluate({'x': 1}),
        closeTo(1e16, 1),
      );
    },
  );

  test('ordinary integral and numerical local-rate stencil cannot cross a known hole', () {
    final f = model('y=(x-0.013)/(x-0.013)');
    final analyzer = FormulaChangeAnalyzer(
      model: f,
      axis: 'x',
      values: {'x': 1},
      min: -2,
      max: 2,
    );
    final integral = FormulaIntegralAnalyzer(analyzer);
    expect(integral.estimate(-1, 1), isNull);
    expect(integral.estimate(.02, .52)!.signed, closeTo(.5, 1e-10));
    expect(analyzer.localRate(.0128), isNull);
    expect(analyzer.localRate(.2)!.estimate, closeTo(0, 1e-7));
    // Endpoint difference is still a point-to-point arithmetic comparison.
    expect(analyzer.compare(-1, 1)!.slope, 0);
  });

  testWidgets(
    'real composer, tangent undefined readout and saved formula preserve guarded evaluation',
    (t) async {
      t.view.physicalSize = const Size(390, 844);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      FormulaSnapshot? saved;
      const source = 'y=tan(x)';
      await t.pumpWidget(
        MaterialApp(
          home: TextVisualizationScreen(
            initialText: source,
            onSaveFormula: (s) async {
              saved = s;
            },
          ),
        ),
      );
      await t.pumpAndSettle();
      Future<void> tap(Finder f) async {
        await reveal(t, f);
        await t.tap(f);
        await t.pumpAndSettle();
      }

      await tap(find.byKey(const ValueKey('visualize-submit')));
      expect(find.byType(FormulaVisualizationScreen), findsOneWidget);
      final field = find.byKey(const ValueKey('formula-input-x'));
      await reveal(t, field);
      await t.enterText(field, (math.pi / 2).toString());
      t.testTextInput.hide();
      await t.pumpAndSettle();
      expect(
        find.text('No valid result for the current input'),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('formula-readout')), findsNothing);
      await tap(find.byTooltip('Save visualization to notebook'));
      final r = FormulaSnapshot.decode(saved!.encode());
      expect(r.source, source);
      expect(r.model.evaluate(r.values), isNull);
      expect(r.model.plot(r.axis, r.values)!.hasGaps, true);
      await reveal(t, field);
      await t.enterText(field, '0.5');
      t.testTextInput.hide();
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('formula-readout')), findsOneWidget);
      expect(find.text('No valid result for the current input'), findsNothing);
      expect(t.takeException(), isNull);
    },
  );
}
