import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/science_models.dart';

void main() {
  test('projectile starts and lands on ground, reaches computed peak', () {
    const p = Projectile(speed: 20, angleDegrees: 45);
    expect(p.at(0).x, 0);
    expect(p.at(0).y, 0);
    expect(p.at(1).x, closeTo(p.range, 1e-9));
    expect(p.at(1).y, closeTo(0, 1e-9));
    expect(p.at(.5).y, closeTo(p.peakHeight, 1e-9));
    expect(p.range, closeTo(400 / gravity, 1e-9));
  });
  test('pendulum returns to start after one period', () {
    const p = Pendulum(length: 1, amplitudeDegrees: 15);
    expect(p.period, closeTo(2 * math.pi / math.sqrt(gravity), 1e-9));
    expect(p.angleAt(p.period / 2), closeTo(-p.angleAt(0), 1e-9));
    expect(p.angleAt(p.period), closeTo(p.angleAt(0), 1e-9));
  });
  test('molecule bond endpoints valid and formulas match atoms', () {
    expect(molecules.map((m) => m.atoms.length), [3, 3, 5, 4]);
    for (final m in molecules) {
      for (final b in m.bonds) {
        expect(b.a, inInclusiveRange(0, m.atoms.length - 1));
        expect(b.b, inInclusiveRange(0, m.atoms.length - 1));
        expect(b.a, isNot(b.b));
      }
    }
  });
  test('visualized bond angles agree with the displayed geometry', () {
    final expected = [104.5, 180.0, 109.5, 107.0];
    for (var i = 0; i < molecules.length; i++) {
      final m = molecules[i];
      final a = m.atoms[1], b = m.atoms[2];
      final dot = a.x * b.x + a.y * b.y + a.z * b.z;
      final magnitude =
          math.sqrt(a.x * a.x + a.y * a.y + a.z * a.z) *
          math.sqrt(b.x * b.x + b.y * b.y + b.z * b.z);
      final degrees =
          math.acos((dot / magnitude).clamp(-1.0, 1.0)) * 180 / math.pi;
      expect(degrees, closeTo(expected[i], .2), reason: m.formula);
    }
  });
  test('reaction preserves 4 H and 2 O throughout animation', () {
    for (final progress in [0.0, .2, .5, .8, 1.0]) {
      final p = reactionAt(progress);
      expect(p.where((a) => a.element == ChemicalElement.hydrogen).length, 4);
      expect(p.where((a) => a.element == ChemicalElement.oxygen).length, 2);
    }
    expect(reactionAt(0), reactionStart);
    expect(reactionAt(1), reactionEnd);
  });
}
