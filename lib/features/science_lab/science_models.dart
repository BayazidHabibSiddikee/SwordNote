import 'dart:math' as math;

const gravity = 9.80665;

class Projectile {
  const Projectile({required this.speed, required this.angleDegrees});
  final double speed;
  final double angleDegrees;
  double get _angle => angleDegrees * math.pi / 180;
  double get flightTime => 2 * speed * math.sin(_angle) / gravity;
  double get range => speed * math.cos(_angle) * flightTime;
  double get peakHeight =>
      math.pow(speed * math.sin(_angle), 2) / (2 * gravity);
  ({double x, double y}) at(double fraction) {
    final t = flightTime * fraction.clamp(0.0, 1.0);
    return (
      x: speed * math.cos(_angle) * t,
      y: math.max(0.0, speed * math.sin(_angle) * t - gravity * t * t / 2),
    );
  }
}

class Pendulum {
  const Pendulum({required this.length, required this.amplitudeDegrees});
  final double length;
  final double amplitudeDegrees;
  double get period => 2 * math.pi * math.sqrt(length / gravity);
  double angleAt(double seconds) =>
      amplitudeDegrees *
      math.pi /
      180 *
      math.cos(2 * math.pi * seconds / period);
}

enum ChemicalElement { hydrogen, oxygen, carbon, nitrogen }

typedef Atom = ({ChemicalElement element, double x, double y, double z});
typedef Bond = ({int a, int b, int order});

class Molecule {
  const Molecule(
    this.name,
    this.formula,
    this.geometry,
    this.angle,
    this.atoms,
    this.bonds,
  );
  final String name;
  final String formula;
  final String geometry;
  final String angle;
  final List<Atom> atoms;
  final List<Bond> bonds;
}

const molecules = [
  Molecule(
    'Water',
    'H₂O',
    'Bent',
    '104.5°',
    [
      (element: ChemicalElement.oxygen, x: 0.0, y: 0.0, z: 0.0),
      (element: ChemicalElement.hydrogen, x: -0.791, y: 0.612, z: 0.0),
      (element: ChemicalElement.hydrogen, x: 0.791, y: 0.612, z: 0.0),
    ],
    [(a: 0, b: 1, order: 1), (a: 0, b: 2, order: 1)],
  ),
  Molecule(
    'Carbon dioxide',
    'CO₂',
    'Linear',
    '180°',
    [
      (element: ChemicalElement.carbon, x: 0.0, y: 0.0, z: 0.0),
      (element: ChemicalElement.oxygen, x: -1.2, y: 0.0, z: 0.0),
      (element: ChemicalElement.oxygen, x: 1.2, y: 0.0, z: 0.0),
    ],
    [(a: 0, b: 1, order: 2), (a: 0, b: 2, order: 2)],
  ),
  Molecule(
    'Methane',
    'CH₄',
    'Tetrahedral',
    '109.5°',
    [
      (element: ChemicalElement.carbon, x: 0.0, y: 0.0, z: 0.0),
      (element: ChemicalElement.hydrogen, x: 0.65, y: 0.65, z: 0.65),
      (element: ChemicalElement.hydrogen, x: -0.65, y: -0.65, z: 0.65),
      (element: ChemicalElement.hydrogen, x: -0.65, y: 0.65, z: -0.65),
      (element: ChemicalElement.hydrogen, x: 0.65, y: -0.65, z: -0.65),
    ],
    [
      (a: 0, b: 1, order: 1),
      (a: 0, b: 2, order: 1),
      (a: 0, b: 3, order: 1),
      (a: 0, b: 4, order: 1),
    ],
  ),
  Molecule(
    'Ammonia',
    'NH₃',
    'Trigonal pyramidal',
    '107°',
    [
      (element: ChemicalElement.nitrogen, x: 0.0, y: 0.0, z: 0.0),
      (element: ChemicalElement.hydrogen, x: 0.928, y: 0.372, z: 0.0),
      (element: ChemicalElement.hydrogen, x: -0.464, y: 0.372, z: 0.804),
      (element: ChemicalElement.hydrogen, x: -0.464, y: 0.372, z: -0.804),
    ],
    [(a: 0, b: 1, order: 1), (a: 0, b: 2, order: 1), (a: 0, b: 3, order: 1)],
  ),
];

typedef Particle = ({ChemicalElement element, double x, double y});
const reactionStart = <Particle>[
  (element: ChemicalElement.hydrogen, x: .12, y: .27),
  (element: ChemicalElement.hydrogen, x: .25, y: .27),
  (element: ChemicalElement.hydrogen, x: .12, y: .73),
  (element: ChemicalElement.hydrogen, x: .25, y: .73),
  (element: ChemicalElement.oxygen, x: .66, y: .5),
  (element: ChemicalElement.oxygen, x: .86, y: .5),
];
const reactionEnd = <Particle>[
  (element: ChemicalElement.hydrogen, x: .17, y: .54),
  (element: ChemicalElement.hydrogen, x: .41, y: .54),
  (element: ChemicalElement.hydrogen, x: .59, y: .54),
  (element: ChemicalElement.hydrogen, x: .83, y: .54),
  (element: ChemicalElement.oxygen, x: .29, y: .39),
  (element: ChemicalElement.oxygen, x: .71, y: .39),
];
List<Particle> reactionAt(double progress) {
  final t = progress.clamp(0.0, 1.0);
  if (t == 0) return reactionStart;
  if (t == 1) return reactionEnd;
  return List.generate(reactionStart.length, (index) {
    final a = reactionStart[index];
    final b = reactionEnd[index];
    return (
      element: a.element,
      x: a.x + (b.x - a.x) * t,
      y: a.y + (b.y - a.y) * t,
    );
  });
}
