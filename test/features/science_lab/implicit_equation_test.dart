import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/formula_engine.dart';
import 'package:swordnote/features/science_lab/implicit_equation.dart';

void main() {
  test('ordinary classroom notation evaluates as products, not words', () {
    final parser = FormulaParser();
    final cases = {
      'z=sin(xy)': math.sin(6),
      'z=sin(x*y)': math.sin(6),
      'z=2x(y+1)': 16.0,
      'z=(x+1)(y-1)': 6.0,
      'z=x y': 6.0,
    };
    for (final entry in cases.entries) {
      final model = parser.parse(entry.key).model;
      expect(model, isNotNull, reason: entry.key);
      expect(model!.evaluate({'x': 2, 'y': 3}), closeTo(entry.value, 1e-9));
    }
    for (final invalid in [
      'z=secret',
      'z=s in(x)',
      'z=p i',
      'z=x2',
      'z=1 2',
      'z=evil(x)',
    ]) {
      expect(parser.parse(invalid).valid, isFalse, reason: invalid);
    }
  });

  test('the reported implicit equation has multiple y solutions and actual verified samples', () {
    final relation = ImplicitEquation.tryParse('y = sin(xy)')!;
    final points = relation.sample(extent: 2);
    expect(points.length, greaterThan(100));
    expect(points.any((p) => p.x > 1 && p.y > .5), isTrue);
    expect(points.any((p) => p.x > 1 && p.y < -.5), isTrue);
    expect(points.any((p) => p.x == 0 && p.y == 0), isTrue);
    for (final p in points) {
      expect(p.y, closeTo(math.sin(p.x * p.y), 1e-7));
    }
    expect(relation.sample(extent: 11), isEmpty);
  });

  test(
    'residual samples never claim a sign change across a pole as a solution',
    () {
      final relation = ImplicitEquation.tryParse('y = y+1/x')!;
      expect(relation.sample(extent: 2), isEmpty);
      expect(ImplicitEquation.tryParse('y=evil(xy)'), isNull);
    },
  );
}
