import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/formula_engine.dart';

void main() {
  final parser = FormulaParser();
  test('weight graph comes from real mass and gravity values', () {
    final f = parser.parse('F = mg').model!;
    expect(f.scene, FormulaScene.weight);
    expect(f.unit, 'N');
    expect(f.evaluate(f.samples), closeTo(49.05, 1e-8));
    expect(f.evaluate({...f.samples, 'm': 10}), closeTo(98.1, 1e-8));
    expect(f.evaluate({...f.samples, 'm': -1}), isNull);
    final plot = f.plot('m', f.samples)!;
    expect(plot.segments.first.first.y, closeTo(.981, 1e-7));
    expect(plot.segments.last.last.y, closeTo(196.2, 1e-7));
  });
  test('energy formula and work interpretation are explicitly distinct', () {
    final k = parser.parse('K = ½mv²').model!;
    expect(k.evaluate(k.samples), 9);
    expect(k.evaluate({...k.samples, 'v': 4}), 16);
    final w = parser.parse('W = 1/2mv square').model!;
    expect(w.scene, FormulaScene.kinetic);
    expect(w.evaluate(w.samples), 9);
    expect(w.description, contains('initial speed is zero'));
    expect(parser.parse('W = (1/2)*m*v^2').model!.evaluate(w.samples), 9);
  });
  test('multiple physical relations produce correct real values', () {
    final examples = {
      'F=ma': 10.0,
      'E=mgh': 98.1,
      'V=IR': 6.0,
      'P=VI': 12.0,
      'p=mv': 15.0,
      'ρ=m/V': 2.5,
      'v=d/t': 3.0,
      'F=kx': 2.0,
    };
    for (final entry in examples.entries) {
      final model = parser.parse(entry.key).model!;
      expect(model.scene, isNot(FormulaScene.generic), reason: entry.key);
      expect(
        model.evaluate(model.samples),
        closeTo(entry.value, 1e-8),
        reason: entry.key,
      );
    }
  });
  test(
    'arbitrary explicit math has selectable variables without invented physical units',
    () {
      final formula = parser.parse('z = 2*x + a').model!;
      expect(formula.scene, FormulaScene.generic);
      expect(formula.unit, isEmpty);
      expect(formula.variables.map((v) => v.symbol), ['x', 'a']);
      expect(formula.evaluate({'x': 4, 'a': 3}), 11);
      final p = formula.plot('a', {'x': 2, 'a': 1})!;
      expect(p.segments.first.first.y, closeTo(-6, 1e-7));
      expect(p.segments.last.last.y, closeTo(14, 1e-7));
      final constant = parser.parse('y=3').model!;
      expect(constant.plot('x', constant.samples)!.segments.first.first.y, 3);
    },
  );
  test('domain discontinuity is not joined across x equals zero', () {
    final f = parser.parse('y=1/x').model!;
    expect(f.evaluate({'x': 0}), isNull);
    final p = f.plot('x', {'x': 1})!;
    expect(p.hasGaps, isTrue);
    expect(p.segments.length, greaterThanOrEqualTo(2));
    for (final segment in p.segments) {
      expect(
        segment.every((point) => point.x < 0) ||
            segment.every((point) => point.x > 0),
        isTrue,
      );
    }
    final sqrt = parser.parse('y=sqrt(x)').model!;
    expect(sqrt.evaluate({'x': -1}), isNull);
    expect(
      sqrt
          .plot('x', sqrt.samples)!
          .segments
          .every((s) => s.every((p) => p.x >= 0)),
      isTrue,
    );
  });
  test('reject unsafe, malformed, ambiguous and unbounded input', () {
    for (final text in [
      'y=evil(x)',
      'y=system(1)',
      'F=m**g',
      'F=mg*',
      'y=y+1',
      'y=secret',
      'y=1/0',
      'y=x+',
      'y=(x',
      'y=x!',
      'y=foo(x)',
      'y=1;delete()',
      'F=mvz',
    ]) {
      expect(parser.parse(text).valid, isFalse, reason: text);
    }
  });
  test(
    'graph domain can be narrowed; trigonometric and off-grid gaps are handled',
    () {
      final p = parser.parse('y = sin(x)').model!;
      expect(p.evaluate({'x': 0}), closeTo(0, 1e-12));
      final narrowed = p.plot('x', {'x': 0}, domainMin: -2, domainMax: 2)!;
      expect(narrowed.minX, -2);
      expect(narrowed.maxX, 2);
      expect(p.plot('x', {'x': 0}, domainMin: 2, domainMax: -2), isNull);
      final rational = parser.parse('y = 1/(x-0.013)').model!;
      final graph = rational.plot('x', {'x': 1})!;
      for (final segment in graph.segments) {
        expect(
          segment.every((point) => point.x < .013) ||
              segment.every((point) => point.x > .013),
          isTrue,
        );
      }
    },
  );
}
