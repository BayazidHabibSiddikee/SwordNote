import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/vector_study.dart';
import 'package:swordnote/features/science_lab/recognized_candidates.dart';

void main() {
  test('reference Cartesian addition, dot, cross, magnitude and angles', () {
    final v = VectorStudy.parse('Vectors (3, 4) + (−1, 2)');
    expect(v.a.magnitude, 5);
    expect(v.b.magnitude, closeTo(math.sqrt(5), 1e-12));
    expect(v.sumX, 2);
    expect(v.sumY, 6);
    expect(v.dot, 5);
    expect(v.crossZ, 10);
    expect(v.sumMagnitude, closeTo(math.sqrt(40), 1e-12));
    expect(v.sumDirectionDegrees, closeTo(71.565051177, 1e-8));
    expect(v.angleBetweenDegrees, closeTo(63.434948823, 1e-8));
    expect(v.diagramRange, 6);
  });

  test('opposite, parallel, orthogonal and zero vectors are distinct', () {
    final opposite = VectorStudy.parse('vectors (3, 4) + (-3, -4)');
    expect(opposite.sumMagnitude, 0);
    expect(opposite.sumDirectionDegrees, isNull);
    expect(opposite.angleBetweenDegrees, 180);
    final parallel = VectorStudy.parse('vectors (1, 2) + (2, 4)');
    expect(parallel.angleBetweenDegrees, 0);
    final perpendicular = VectorStudy.parse('vectors (2, 0) + (0, -4)');
    expect(perpendicular.angleBetweenDegrees, 90);
    expect(perpendicular.crossZ, -8);
    final zero = VectorStudy.parse('vectors (0, 0) + (0, 0)');
    expect(zero.a.directionDegrees, isNull);
    expect(zero.angleBetweenDegrees, isNull);
    expect(zero.diagramRange, 1);
  });

  test('scientific notation, small and large components remain finite', () {
    final tiny = VectorStudy.parse('vectors (1e-9, 0) + (0, 1e-9)');
    expect(tiny.angleBetweenDegrees, 90);
    expect(tiny.sumMagnitude, closeTo(math.sqrt(2) * 1e-9, 1e-20));
    final large = VectorStudy.parse('vectors (1e6, 1e6) + (1e6, 1e6)');
    expect(large.sumX, 2e6);
    expect(large.dot, 2e12);
    expect(large.sumMagnitude, closeTo(math.sqrt(8e12), 1e-8));
  });

  test(
    'reject malformed, unbounded and ambiguous requests rather than guess',
    () {
      for (final invalid in [
        'vectors (1, 2, 3) + (4, 5)',
        'vectors (1, 2) / (3, 4)',
        'vectors (1e-400, 0) + (0, 0)',
        'vectors (1e-10, 0) + (0, 0)',
        'vectors (NaN, 1) + (3, 4)',
        'vectors (1e309, 0) + (0, 0)',
        'vectors (1000001, 0) + (0, 0)',
        'vectors (1, 2) + (3, 4) N',
        'vectors (1, 2) + (3, 4) + (5, 6)',
        'vectors (1/2, 0) + (0, 0)',
      ]) {
        expect(
          () => VectorStudy.parse(invalid),
          throwsFormatException,
          reason: invalid,
        );
      }
      expect(
        recognizedCandidates(
          'notes\nVectors (3, 4) + (-1, 2)\nComposition of NaCl',
        ).map((c) => c.lineNumber),
        [2, 3],
      );
    },
  );
}
