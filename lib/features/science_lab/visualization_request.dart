import 'dart:math' as math;

import 'science_models.dart';

enum VisualizationKind { projectile, pendulum, molecule, reaction }

/// Only validated requests reach the renderer. No generated code or network calls.
class VisualizationRequest {
  const VisualizationRequest._(
    this.kind,
    this.description, {
    this.projectile,
    this.pendulum,
    this.moleculeIndex,
    this.reaction,
  });
  final VisualizationKind kind;
  final String description;
  final Projectile? projectile;
  final Pendulum? pendulum;
  final int? moleculeIndex;
  final BalancedReaction? reaction;
}

class VisualizationParseResult {
  const VisualizationParseResult.success(this.request) : error = null;
  const VisualizationParseResult.failure(this.error) : request = null;
  final VisualizationRequest? request;
  final String? error;
}

String _asciiDigits(String input) {
  const sub = '₀₁₂₃₄₅₆₇₈₉';
  for (var i = 0; i < sub.length; i++) {
    input = input.replaceAll(sub[i], '$i');
  }
  return input.replaceAll('−', '-');
}

String _subscripts(String input) => input.replaceAllMapped(
  RegExp(r'\d'),
  (m) => '₀₁₂₃₄₅₆₇₈₉'[int.parse(m[0]!)],
);

/// Bounded, case-sensitive formulas. Parenthesized groups, ions, and state
/// labels are out of scope until their grammar is implemented.
class ReactionSpecies {
  ReactionSpecies(this.coefficient, this.formula, List<String> atoms)
    : atoms = List.unmodifiable(atoms);
  final int coefficient;
  final String formula;
  final List<String> atoms;
  String get display =>
      '${coefficient == 1 ? '' : coefficient}${_subscripts(formula)}';
}

typedef ReactionParticle = ({String symbol, double x, double y});

class BalancedReaction {
  BalancedReaction._(
    List<ReactionSpecies> left,
    List<ReactionSpecies> right,
    Map<String, int> counts,
  ) : reactants = List.unmodifiable(left),
      products = List.unmodifiable(right),
      atomCounts = Map.unmodifiable(counts);
  final List<ReactionSpecies> reactants;
  final List<ReactionSpecies> products;
  final Map<String, int> atomCounts;
  String get equation =>
      '${reactants.map((s) => s.display).join(' + ')} → ${products.map((s) => s.display).join(' + ')}';

  static const _elements = {
    'H',
    'He',
    'Li',
    'Be',
    'B',
    'C',
    'N',
    'O',
    'F',
    'Ne',
    'Na',
    'Mg',
    'Al',
    'Si',
    'P',
    'S',
    'Cl',
    'Ar',
    'K',
    'Ca',
    'Sc',
    'Ti',
    'V',
    'Cr',
    'Mn',
    'Fe',
    'Co',
    'Ni',
    'Cu',
    'Zn',
    'Ga',
    'Ge',
    'As',
    'Se',
    'Br',
    'Kr',
    'Rb',
    'Sr',
    'Y',
    'Zr',
    'Nb',
    'Mo',
    'Tc',
    'Ru',
    'Rh',
    'Pd',
    'Ag',
    'Cd',
    'In',
    'Sn',
    'Sb',
    'Te',
    'I',
    'Xe',
    'Cs',
    'Ba',
    'La',
    'Ce',
    'Pr',
    'Nd',
    'Pm',
    'Sm',
    'Eu',
    'Gd',
    'Tb',
    'Dy',
    'Ho',
    'Er',
    'Tm',
    'Yb',
    'Lu',
    'Hf',
    'Ta',
    'W',
    'Re',
    'Os',
    'Ir',
    'Pt',
    'Au',
    'Hg',
    'Tl',
    'Pb',
    'Bi',
    'Po',
    'At',
    'Rn',
    'Fr',
    'Ra',
    'Ac',
    'Th',
    'Pa',
    'U',
    'Np',
    'Pu',
    'Am',
    'Cm',
    'Bk',
    'Cf',
    'Es',
    'Fm',
    'Md',
    'No',
    'Lr',
    'Rf',
    'Db',
    'Sg',
    'Bh',
    'Hs',
    'Mt',
    'Ds',
    'Rg',
    'Cn',
    'Nh',
    'Fl',
    'Mc',
    'Lv',
    'Ts',
    'Og',
  };

  static BalancedReaction parse(String text) {
    final sides = _asciiDigits(text).split(RegExp(r'\s*(?:→|->|=>)\s*'));
    if (sides.length != 2)
      throw const FormatException('Enter one chemical equation with → or ->.');
    List<ReactionSpecies> parseSide(String side) {
      final species = <ReactionSpecies>[];
      var groups = 0, atomsTotal = 0;
      for (final raw in side.split('+')) {
        final token = raw.trim().replaceAll(RegExp(r'\s+'), '');
        final m = RegExp(r'^(\d{0,2})([A-Z][A-Za-z0-9]*)$').firstMatch(token);
        if (m == null)
          throw const FormatException(
            'Use simple, case-sensitive formulas, e.g. 2H2 + O2.',
          );
        final coefficient = m[1]!.isEmpty ? 1 : int.parse(m[1]!);
        if (coefficient < 1 || coefficient > 8)
          throw const FormatException('Coefficients must be between 1 and 8.');
        final formula = m[2]!;
        final atoms = <String>[];
        var offset = 0;
        while (offset < formula.length) {
          final element = RegExp(r'([A-Z][a-z]?)(\d{0,2})')
              .matchAsPrefix(formula, offset);
          if (element == null || !_elements.contains(element[1])) {
            throw const FormatException(
              'Unknown or unsupported chemical symbol. Preserve formula capitalization.',
            );
          }
          final count = element[2]!.isEmpty ? 1 : int.parse(element[2]!);
          if (count < 1 || atoms.length + count > 8) {
            throw const FormatException(
              'Each formula may contain at most eight atoms in this animation.',
            );
          }
          atoms.addAll(List.filled(count, element[1]!));
          offset = element.end;
        }
        groups += coefficient;
        atomsTotal += coefficient * atoms.length;
        if (groups > 8 || atomsTotal > 32) {
          throw const FormatException(
            'This visualizer supports at most eight groups and 32 atoms on each side.',
          );
        }
        species.add(ReactionSpecies(coefficient, formula, atoms));
      }
      if (species.isEmpty)
        throw const FormatException('Both sides of the equation are required.');
      return species;
    }

    Map<String, int> count(List<ReactionSpecies> side) {
      final totals = <String, int>{};
      for (final s in side) {
        for (final a in s.atoms) {
          totals.update(
            a,
            (v) => v + s.coefficient,
            ifAbsent: () => s.coefficient,
          );
        }
      }
      return totals;
    }

    final left = parseSide(sides[0]), right = parseSide(sides[1]);
    final a = count(left), b = count(right);
    if (a.length != b.length || a.entries.any((e) => b[e.key] != e.value)) {
      final mismatch = {...a.keys, ...b.keys}
          .where((e) => a[e] != b[e])
          .map((e) => '$e: ${a[e] ?? 0} → ${b[e] ?? 0}')
          .join(', ');
      throw FormatException(
        'Equation is not balanced ($mismatch). Balance it before visualizing.',
      );
    }
    return BalancedReaction._(left, right, a);
  }

  /// Illustrative grouping, not molecular geometry or reaction dynamics.
  List<ReactionParticle> _layout(List<ReactionSpecies> side) {
    final groups = <ReactionSpecies>[
      for (final species in side) ...List.filled(species.coefficient, species),
    ];
    final columns = math.min(groups.length, 3);
    final rows = (groups.length / columns).ceil();
    final result = <ReactionParticle>[];
    for (var i = 0; i < groups.length; i++) {
      final atoms = groups[i].atoms;
      final cx = (i % columns + .5) / columns;
      final cy = (i ~/ columns + .5) / rows;
      final rx = .27 / columns, ry = .30 / rows;
      for (var j = 0; j < atoms.length; j++) {
        final theta = -math.pi / 2 + 2 * math.pi * j / atoms.length;
        result.add((
          symbol: atoms[j],
          x: cx + (atoms.length == 1 ? 0 : rx * math.cos(theta)),
          y: cy + (atoms.length == 1 ? 0 : ry * math.sin(theta)),
        ));
      }
    }
    return result;
  }

  List<ReactionParticle> particlesAt(double fraction) {
    final t = fraction.clamp(0.0, 1.0);
    final a = _layout(reactants), b = _layout(products);
    final targets = <String, List<ReactionParticle>>{};
    for (final particle in b) {
      (targets[particle.symbol] ??= []).add(particle);
    }
    final next = <String, int>{};
    return [
      for (final particle in a)
        () {
          final index = next.update(
            particle.symbol,
            (v) => v + 1,
            ifAbsent: () => 0,
          );
          final target = targets[particle.symbol]![index];
          return (
            symbol: particle.symbol,
            x: particle.x + (target.x - particle.x) * t,
            y: particle.y + (target.y - particle.y) * t,
          );
        }(),
    ];
  }
}

class VisualizationParser {
  static const examples = [
    'Projectile at 20 m/s at 30 degrees',
    'Pendulum length 1.5 m, amplitude 10 degrees',
    'Show the molecular geometry of NH3',
    'N2 + 3H2 -> 2NH3',
    'CH4 + 2O2 -> CO2 + 2H2O',
  ];

  VisualizationParseResult parse(String input) {
    // This older English prose parser extracts numeric values and could
    // otherwise ignore unrecognized Bangla words or extra Bangla digits.
    // Only the specifically validated math worksheets support those digits.
    if (RegExp(r'[\u0980-\u09FF]').hasMatch(input)) {
      return const VisualizationParseResult.failure(
        'Bangla prose and numerals in this science request are not supported yet. Use an explicit supported math equation, or English science wording and digits.',
      );
    }
    final raw = _asciiDigits(input.trim());
    if (raw.isEmpty)
      return const VisualizationParseResult.failure(
        'Enter a STEM question or equation.',
      );
    if (raw.length > 512)
      return const VisualizationParseResult.failure(
        'Keep one request under 512 characters.',
      );
    if (RegExp(r'→|->|=>').hasMatch(raw)) {
      try {
        // Accept an explicit text prefix; don't extract partial equations.
        final equation = raw.replaceFirst(
          RegExp(
            r'^(?:visualize|animate|show)\s+(?:the\s+)?(?:reaction\s*:?[ ]*)?',
            caseSensitive: false,
          ),
          '',
        );
        final reaction = BalancedReaction.parse(equation);
        return VisualizationParseResult.success(
          VisualizationRequest._(
            VisualizationKind.reaction,
            'Balanced atom rearrangement; no mechanism, rate, energy, or conditions implied.',
            reaction: reaction,
          ),
        );
      } on FormatException catch (e) {
        return VisualizationParseResult.failure(e.message);
      }
    }
    final text = raw.toLowerCase();
    final projectile = RegExp(
      r'\b(projectile|throw|thrown|launch|launched|ball)\b',
    ).hasMatch(text);
    final pendulum = RegExp(r'\bpendulum\b').hasMatch(text);
    if (projectile && pendulum) {
      return const VisualizationParseResult.failure(
        'Choose one experiment at a time.',
      );
    }
    if (projectile || pendulum) {
      final conditions = text
          .replaceAll(
            RegExp(
              r'\b(?:no|without|ignore|neglect)\s+(?:air resistance|drag|friction|damping)\b',
            ),
            '',
          )
          .replaceAll(RegExp(r'\b(?:maximum|max|peak)\s+height\b'), '')
          .replaceAll(
            RegExp(r'\b(?:above|to|with)\s+(?:the\s+)?horizontal\b'),
            '',
          );
      if (RegExp(
        r'\b(?:drag|resistance|wind|friction|damping|incline|height|cliff|moon|mars|jupiter|saturn|venus|mercury|gravity|mass|force|horizontal|vertical|roof|tower|slope|bounce|bounces|rebound|temperature|celsius|fahrenheit|radians?)\b',
      ).hasMatch(conditions)) {
        return const VisualizationParseResult.failure(
          'This model supports ideal Earth gravity and level-ground launches or small-angle pendulums only. Remove unsupported conditions.',
        );
      }
      final angleMatches = RegExp(r'(-?\d+(?:\.\d+)?)\s*(?:°|degrees?\b|deg\b)')
          .allMatches(text)
          .toList();
      if (angleMatches.length != 1)
        return const VisualizationParseResult.failure(
          'Specify exactly one angle in degrees.',
        );
      final angle = double.parse(angleMatches.single[1]!);
      final matcher = projectile
          ? RegExp(
              r'(-?\d+(?:\.\d+)?)\s*(m\s*/\s*s\b|km\s*/\s*h\b|m\s*s\s*\^?\s*-1\b)',
            )
          : RegExp(r'(-?\d+(?:\.\d+)?)\s*(cm\b|m\b|met(?:re|er)s?\b)');
      final measurements = matcher.allMatches(text).toList();
      if (measurements.length != 1)
        return VisualizationParseResult.failure(
          projectile
              ? 'Specify exactly one launch speed in m/s or km/h.'
              : 'Specify exactly one pendulum length in m or cm.',
        );
      final numericLeft = text.replaceRange(
        angleMatches.single.start,
        angleMatches.single.end,
        ' ',
      );
      final remaining = numericLeft.replaceFirst(matcher, '');
      if (RegExp(r'\d').hasMatch(remaining))
        return const VisualizationParseResult.failure(
          'There are additional numeric values. Use only the speed/length and angle for this model.',
        );
      const allowedWords = {
        'a',
        'an',
        'the',
        'is',
        'was',
        'be',
        'to',
        'at',
        'with',
        'of',
        'for',
        'on',
        'from',
        'in',
        'and',
        'please',
        'show',
        'visualize',
        'animate',
        'simulate',
        'model',
        'calculate',
        'find',
        'what',
        'how',
        'projectile',
        'throw',
        'thrown',
        'launch',
        'launched',
        'ball',
        'motion',
        'path',
        'trajectory',
        'initial',
        'speed',
        'velocity',
        'angle',
        'degrees',
        'above',
        'horizontal',
        'earth',
        'level',
        'ground',
        'range',
        'maximum',
        'max',
        'peak',
        'height',
        'flight',
        'time',
        'distance',
        'far',
        'does',
        'it',
        'go',
        'pendulum',
        'simple',
        'length',
        'amplitude',
        'period',
        'oscillates',
        'oscillation',
        'swing',
        'swings',
        'small',
        'no',
        'without',
        'ignore',
        'neglect',
        'air',
        'resistance',
        'drag',
        'friction',
        'damping',
        'seconds',
        'second',
        'degree',
        'deg',
        'position',
        'plot',
        'graph',
      };
      final unknown = RegExp(r'[a-z]+')
          .allMatches(remaining)
          .map((m) => m[0]!)
          .where((word) => !allowedWords.contains(word))
          .toSet();
      if (unknown.isNotEmpty) {
        return const VisualizationParseResult.failure(
          'The description includes conditions this model cannot interpret. Try the supported example format.',
        );
      }
      var value = double.parse(measurements.single[1]!);
      final unit = measurements.single[2]!.replaceAll(RegExp(r'\s+'), '');
      if (projectile && unit == 'km/h') value /= 3.6;
      if (!projectile && unit == 'cm') value /= 100;
      if (projectile) {
        if (value < 1 || value > 100 || angle < 1 || angle > 89) {
          return const VisualizationParseResult.failure(
            'Supported launch speed is 1–100 m/s and angle is 1–89°.',
          );
        }
        return VisualizationParseResult.success(
          VisualizationRequest._(
            VisualizationKind.projectile,
            'Ideal projectile: level ground, Earth gravity, no air resistance.',
            projectile: Projectile(speed: value, angleDegrees: angle),
          ),
        );
      }
      if (value < .1 || value > 10 || angle < 1 || angle > 20) {
        return const VisualizationParseResult.failure(
          'Supported pendulum length is 0.1–10 m and amplitude is 1–20° (small-angle model).',
        );
      }
      return VisualizationParseResult.success(
        VisualizationRequest._(
          VisualizationKind.pendulum,
          'Ideal small-angle pendulum: Earth gravity, no damping.',
          pendulum: Pendulum(length: value, amplitudeDegrees: angle),
        ),
      );
    }
    const names = [
      ['h2o', 'water'],
      ['co2', 'carbon dioxide'],
      ['ch4', 'methane'],
      ['nh3', 'ammonia'],
    ];
    // Require a whole formula/name and allow only documented introductory words.
    final cleaned = text
        .replaceAll(
          RegExp(
            r'\b(?:show|visualize|animate|the|molecular|geometry|of|molecule|structure|please)\b',
          ),
          ' ',
        )
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim()
        .replaceFirst(RegExp(r'[?.!]$'), '')
        .trim();
    for (var i = 0; i < names.length; i++) {
      if (names[i].contains(cleaned)) {
        return VisualizationParseResult.success(
          VisualizationRequest._(
            VisualizationKind.molecule,
            'Idealized ball-and-stick geometry; bond lengths and atom sizes are schematic.',
            moleculeIndex: i,
          ),
        );
      }
    }
    return const VisualizationParseResult.failure(
      'Not supported yet. Try a projectile, pendulum, H2O/CO2/CH4/NH3 geometry, or a balanced chemical equation.',
    );
  }
}
