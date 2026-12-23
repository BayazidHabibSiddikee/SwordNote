import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/visualization_request.dart';
import 'package:swordnote/features/science_lab/science_models.dart';

void main() {
  final parser = VisualizationParser();
  test('text determines actual projectile parameters and range', () {
    final r = parser
        .parse('A ball is thrown at 72 km/h at 30 degrees')
        .request!;
    expect(r.kind, VisualizationKind.projectile);
    expect(r.projectile!.speed, closeTo(20, 1e-9));
    expect(r.projectile!.angleDegrees, 30);
    expect(r.projectile!.range, closeTo(35.33, .01));
    final other = parser.parse('Projectile at 10 m/s at 60°').request!;
    expect(other.projectile!.range, closeTo(r.projectile!.range / 4, 1e-9));
  });
  test('pendulum length converts cm to m and computes its period', () {
    final r = parser
        .parse('Pendulum length 150 cm amplitude 12 degrees')
        .request!;
    expect(r.kind, VisualizationKind.pendulum);
    expect(r.pendulum!.length, 1.5);
    expect(r.pendulum!.amplitudeDegrees, 12);
    expect(r.pendulum!.period, closeTo(2.46, .01));
  });
  test('unsupported, ambiguous and out-of-range physics is rejected', () {
    for (final text in [
      '',
      'Build a complicated robot',
      'Projectile at 20 m/s',
      'Projectile at 20 m/s at 30° from 10m height',
      'Projectile at 20 m/s at 30° with drag',
      'Projectile at 20 m/s at 30° in water',
      'Projectile at 20 m/s at 30 degrees Celsius',
      'Projectile at 20 m/s at 30 degrees on Jupiter',
      'Projectile at 20 m/s at 30° and 50°',
      'Projectile at -20 m/s at 30°',
      'Projectile at 500 m/s at 30°',
      'Pendulum 1 m 40°',
      'Pendulum 0 m 10°',
      'Pendulum and projectile at 20 m/s at 30°',
      'Projectile at 20 m/s at 30° for 2 seconds',
    ]) {
      expect(parser.parse(text).request, isNull, reason: text);
      expect(parser.parse(text).error, isNotEmpty, reason: text);
    }
  });
  test('formula and name select known geometry rather than guessing', () {
    for (final entry in {
      'H₂O': 0,
      'carbon dioxide': 1,
      'CH4': 2,
      'Show the molecular geometry of NH3': 3,
    }.entries) {
      final r = parser.parse(entry.key).request!;
      expect(r.kind, VisualizationKind.molecule);
      expect(r.moleculeIndex, entry.value);
      expect(molecules[entry.value].atoms, isNotEmpty);
    }
    expect(parser.parse('water and methane').request, isNull);
    expect(parser.parse('C6H12O6 molecular geometry').request, isNull);
  });
  test('new balanced equations generate atom-conserving layouts', () {
    final reactions = {
      'N2 + 3H2 -> 2NH3': {'N': 2, 'H': 6},
      'CH4 + 2O2 -> CO2 + 2H2O': {'C': 1, 'H': 4, 'O': 4},
      '2Na + Cl2 -> 2NaCl': {'Na': 2, 'Cl': 2},
      '2H₂ + O₂ → 2H₂O': {'H': 4, 'O': 2},
    };
    for (final e in reactions.entries) {
      final r = parser.parse(e.key).request!.reaction!;
      expect(r.atomCounts, e.value);
      for (final fraction in [0.0, .25, .5, .75, 1.0]) {
        final atoms = r.particlesAt(fraction);
        final totals = <String, int>{};
        for (final a in atoms) {
          totals.update(a.symbol, (v) => v + 1, ifAbsent: () => 1);
          expect(a.x, inInclusiveRange(0, 1));
          expect(a.y, inInclusiveRange(0, 1));
        }
        expect(totals, e.value);
      }
    }
  });
  test('rejects unbalanced, invalid, unsupported or excessive formulas', () {
    for (final text in [
      'H2 + O2 -> H2O',
      'Cl2 -> NaCl',
      '2Xx -> 2Xx',
      '0H2 -> 0H2',
      '9H2 -> 9H2',
      'H999 -> H999',
      'Ca(OH)2 -> Ca(OH)2',
      'Na+ -> Na+',
      'h2 -> h2',
      'H2 -> H2 -> H2',
      'H0 -> H0',
    ]) {
      expect(parser.parse(text).request, isNull, reason: text);
      expect(parser.parse(text).error, isNotEmpty);
    }
  });
}
