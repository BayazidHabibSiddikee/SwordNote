import 'dart:math' as math;

import 'package:math_expressions/math_expressions.dart';

import 'bangla_numerals.dart';
import 'formula_domain.dart';

enum FormulaScene {
  weight,
  force,
  kinetic,
  potential,
  circuit,
  power,
  momentum,
  density,
  speed,
  elastic,
  pressure,
  wave,
  frequency,
  concentration,
  amount,
  generic,
}

class FormulaVariable {
  const FormulaVariable(
    this.symbol,
    this.label,
    this.unit,
    this.initial,
    this.min,
    this.max,
  );
  final String symbol, label, unit;
  final double initial, min, max;
}

typedef FormulaPoint = ({double x, double y});

class FormulaPlot {
  const FormulaPlot(
    this.segments,
    this.minX,
    this.maxX,
    this.minY,
    this.maxY,
    this.hasGaps,
  );
  final List<List<FormulaPoint>> segments;
  final double minX, maxX, minY, maxY;
  final bool hasGaps;
}

class FormulaModel {
  FormulaModel({
    required this.equation,
    required this.output,
    required this.title,
    required this.unit,
    required this.description,
    required this.scene,
    required List<FormulaVariable> variables,
    required Expression expression,
  }) : variables = List.unmodifiable(variables),
       _expression = expression;
  final String equation, output, title, unit, description;
  final FormulaScene scene;
  final List<FormulaVariable> variables;
  final Expression _expression;
  late final FormulaDomain _domain = FormulaDomain(_expression);
  Map<String, double> get samples => {
    for (final v in variables) v.symbol: v.initial,
  };

  double? evaluate(Map<String, double> values) {
    try {
      final context = ContextModel();
      for (final v in variables) {
        final n = values[v.symbol];
        if (n == null || !n.isFinite || n < v.min || n > v.max) return null;
        context.bindVariableName(v.symbol, Number(n));
      }
      if (!_domain.allows(context)) return null;
      final result = _expression.evaluate(EvaluationType.REAL, context);
      return result is num && result.isFinite ? result.toDouble() : null;
    } catch (_) {
      return null;
    }
  }

  /// Real input structural coefficients for supported inverse solving.
  /// Fixed values are checked against the same model bounds as evaluation.
  ({List<double> numerator, List<double> denominator})? rationalQuadratic(
    String axis,
    Map<String, double> values,
  ) {
    if (!variables.any((v) => v.symbol == axis)) return null;
    for (final v in variables.where((v) => v.symbol != axis)) {
      final n = values[v.symbol];
      if (n == null || !n.isFinite || n < v.min || n > v.max) return null;
    }
    return _domain.rationalQuadratic(_expression, axis, values);
  }

  ExactPolynomial? exactQuadratic(String axis) {
    if (scene != FormulaScene.generic ||
        variables.length != 1 ||
        variables.single.symbol != axis)
      return null;
    final rhs = equation.split(' = ').last;
    if (!RegExp(r'^[aAbBcCxXyYzZ0-9+.\-*/^()]+$').hasMatch(rhs)) return null;
    // Check the actual normalized literal tokens, not only their binary64
    // values. Longer decimals may round to a short representable value.
    for (final token in RegExp(
      r'[0-9]+(?:\.[0-9]*)?|\.[0-9]+',
    ).allMatches(rhs)) {
      if (token[0]!.split('.').any((part) => part.length > 6)) return null;
    }
    return _domain.exactQuadratic(_expression, axis);
  }

  /// Detect known domain breaks before connecting a curve or estimating
  /// an ordinary integral/rate. Bounded evidence, not symbolic proof.
  bool crossesKnownDomainBreak(
    String axis,
    Map<String, double> values,
    double a,
    double b,
  ) {
    final selected = variables.where((v) => v.symbol == axis).firstOrNull;
    if (selected == null ||
        !a.isFinite ||
        !b.isFinite ||
        a < selected.min ||
        a > selected.max ||
        b < selected.min ||
        b > selected.max)
      return true;
    if (evaluate({...values, axis: a}) == null ||
        evaluate({...values, axis: b}) == null)
      return true;
    return _domain.crosses(axis, values, math.min(a, b), math.max(a, b));
  }

  /// Approximate bounded sampling for a visual graph. Undefined, clipped,
  /// or suspiciously discontinuous intervals are separated rather than joined.
  FormulaPlot? plot(
    String axis,
    Map<String, double> values, {
    int sampleCount = 241,
    double? domainMin,
    double? domainMax,
    // Optional exact coordinates and reference levels for solver overlays.
    // The ordinary graph has the same default sampling and viewport.
    List<double> anchorX = const [],
    List<double> includeY = const [],
  }) {
    final selected = variables.where((v) => v.symbol == axis).firstOrNull;
    if (selected == null ||
        sampleCount < 21 ||
        sampleCount > 501 ||
        anchorX.length > 2 ||
        includeY.length > 3)
      return null;
    final minX = domainMin ?? selected.min;
    final maxX = domainMax ?? selected.max;
    if (!minX.isFinite ||
        !maxX.isFinite ||
        minX < selected.min ||
        maxX > selected.max ||
        maxX - minX < 1e-6)
      return null;
    final step = (maxX - minX) / (sampleCount - 1);
    final raw = <FormulaPoint?>[];
    double? at(double x) => evaluate({...values, axis: x});
    if (anchorX.any((x) => !x.isFinite || x < minX || x > maxX) ||
        includeY.any((y) => !y.isFinite || y.abs() > 1e8))
      return null;
    final coordinates = [
      for (var i = 0; i < sampleCount; i++)
        i == sampleCount - 1 ? maxX : minX + step * i,
    ];
    if (anchorX.isNotEmpty) {
      coordinates.addAll(anchorX.where((x) => !coordinates.contains(x)));
      coordinates.sort();
    }
    for (final x in coordinates) {
      final y = at(x);
      raw.add(y == null || y.abs() > 1e8 ? null : (x: x, y: y));
    }
    final finite = raw.whereType<FormulaPoint>().map((p) => p.y).toList();
    if (finite.length < 2) return null;
    // Robust plotting window prevents near-pole outliers flattening the curve.
    final sorted = List<double>.of(finite)..sort();
    final trim = scene == FormulaScene.generic
        ? (sorted.length * .025).floor()
        : 0;
    var lo = sorted[trim], hi = sorted[sorted.length - 1 - trim];
    for (final level in includeY) {
      lo = math.min(lo, level);
      hi = math.max(hi, level);
    }
    final span = math.max(hi - lo, .0001);
    final margin = math.max(span * .12, .001);
    final minY = lo - margin, maxY = hi + margin;
    final segments = <List<FormulaPoint>>[];
    var current = <FormulaPoint>[];
    bool gaps = false;
    void cut() {
      if (current.length >= 2) segments.add(List.unmodifiable(current));
      current = [];
      gaps = true;
    }

    for (final p in raw) {
      if (p == null || p.y < minY || p.y > maxY) {
        cut();
        continue;
      }
      if (current.isNotEmpty) {
        final prev = current.last, mid = at((prev.x + p.x) / 2);
        final discontinuous =
            _domain.crosses(axis, values, prev.x, p.x) ||
            mid == null ||
            mid < minY ||
            mid > maxY ||
            ((p.y - prev.y).abs() > (maxY - minY) * .55 &&
                (mid - (p.y + prev.y) / 2).abs() > (maxY - minY) * .12);
        if (discontinuous) cut();
      }
      current.add(p);
    }
    if (current.length >= 2) segments.add(List.unmodifiable(current));
    if (segments.isEmpty) return null;
    return FormulaPlot(
      List.unmodifiable(segments),
      minX,
      maxX,
      minY,
      maxY,
      gaps,
    );
  }
}

class FormulaParseResult {
  const FormulaParseResult(this.model, this.error);
  final FormulaModel? model;
  final String? error;
  bool get valid => model != null;
}

class FormulaParser {
  static const examples = [
    'F = mg',
    'K = ½mv²',
    'W = 1/2 mv²',
    'V = IR',
    'y = x²',
    'y = 1/x',
    'z = 2*x + a',
    'P = F/A',
    'v = fλ',
    'c = n/V',
    'n = m/M',
  ];
  static const _mass = FormulaVariable('m', 'Mass', 'kg', 5, .1, 20);
  static const _gravity = FormulaVariable(
    'g',
    'Gravity',
    'm/s²',
    9.81,
    1.62,
    20,
  );
  static const _speed = FormulaVariable('v', 'Speed', 'm/s', 3, 0, 30);
  static const _current = FormulaVariable('I', 'Current', 'A', 2, 0, 10);
  static const _voltage = FormulaVariable('V', 'Voltage', 'V', 6, 0, 24);

  /// These are explicit recognized educational relationships, not guesses
  /// about unfamiliar physical symbols. Nonmatching explicit math can use the
  /// generic graph with unspecified units.
  static final _catalog =
      <
        ({
          Set<String> forms,
          String equation,
          String output,
          String title,
          String unit,
          String info,
          FormulaScene scene,
          List<FormulaVariable> variables,
          String rhs,
        })
      >[
        (
          forms: {'F=m*g', 'F=g*m', 'Fg=m*g', 'F_g=m*g'},
          equation: 'F = mg',
          output: 'F',
          title: 'Weight & gravity',
          unit: 'N',
          info: 'Interpret F as gravitational weight acting downward. Values below are editable samples.',
          scene: FormulaScene.weight,
          variables: [_mass, _gravity],
          rhs: 'm*g',
        ),
        (
          forms: {'F=m*a', 'F=a*m'},
          equation: 'F = ma',
          output: 'F',
          title: 'Newton’s second law',
          unit: 'N',
          info: 'Net force magnitude for a mass and acceleration in the illustrated direction.',
          scene: FormulaScene.force,
          variables: [
            _mass,
            const FormulaVariable('a', 'Acceleration', 'm/s²', 2, 0, 20),
          ],
          rhs: 'm*a',
        ),
        (
          forms: {
            'K=1/2*m*v^2',
            'K=(1/2)*m*v^2',
            'K=0.5*m*v^2',
            'K=m*v^2/2',
            'KE=1/2*m*v^2',
            'KE=(1/2)*m*v^2',
            'KE=0.5*m*v^2',
            'KE=m*v^2/2',
            'E_k=1/2*m*v^2',
            'E_k=(1/2)*m*v^2',
            'Ek=1/2*m*v^2',
            'Ek=(1/2)*m*v^2',
          },
          equation: 'K = ½mv²',
          output: 'K',
          title: 'Kinetic energy',
          unit: 'J',
          info: 'Translational kinetic energy. The graph shows energy versus speed at the chosen mass.',
          scene: FormulaScene.kinetic,
          variables: [
            const FormulaVariable('m', 'Mass', 'kg', 2, .1, 20),
            _speed,
          ],
          rhs: '0.5*m*v^2',
        ),
        (
          forms: {'W=1/2*m*v^2', 'W=(1/2)*m*v^2', 'W=0.5*m*v^2', 'W=m*v^2/2'},
          equation: 'W = ½mv²',
          output: 'W',
          title: 'Net work from rest',
          unit: 'J',
          info: 'This is a conditional interpretation: net work equals the change in kinetic energy only if the initial speed is zero. It is not a general work formula.',
          scene: FormulaScene.kinetic,
          variables: [
            const FormulaVariable('m', 'Mass', 'kg', 2, .1, 20),
            _speed,
          ],
          rhs: '0.5*m*v^2',
        ),
        (
          forms: {'E=m*g*h', 'U=m*g*h', 'PE=m*g*h'},
          equation: 'E = mgh',
          output: 'E',
          title: 'Gravitational potential energy',
          unit: 'J',
          info: 'Near-surface potential energy relative to the chosen zero-height reference.',
          scene: FormulaScene.potential,
          variables: [
            _mass,
            _gravity,
            const FormulaVariable('h', 'Height', 'm', 2, 0, 20),
          ],
          rhs: 'm*g*h',
        ),
        (
          forms: {'V=I*R', 'V=R*I'},
          equation: 'V = IR',
          output: 'V',
          title: 'Ohm’s law',
          unit: 'V',
          info: 'Ideal resistance relationship at constant conditions; not a circuit design or safety rating.',
          scene: FormulaScene.circuit,
          variables: [
            _current,
            const FormulaVariable('R', 'Resistance', 'Ω', 3, .1, 30),
          ],
          rhs: 'I*R',
        ),
        (
          forms: {'P=V*I', 'P=I*V'},
          equation: 'P = VI',
          output: 'P',
          title: 'Electrical power',
          unit: 'W',
          info: 'DC electrical power from potential difference and current; ideal relationship.',
          scene: FormulaScene.power,
          variables: [_voltage, _current],
          rhs: 'V*I',
        ),
        (
          forms: {'p=m*v', 'p=v*m'},
          equation: 'p = mv',
          output: 'p',
          title: 'Linear momentum',
          unit: 'kg·m/s',
          info: 'Magnitude of momentum for one-dimensional motion.',
          scene: FormulaScene.momentum,
          variables: [_mass, _speed],
          rhs: 'm*v',
        ),
        (
          forms: {'ρ=m/V', 'rho=m/V'},
          equation: 'ρ = m/V',
          output: 'ρ',
          title: 'Density',
          unit: 'kg/m³',
          info: 'Mass divided by a strictly positive volume.',
          scene: FormulaScene.density,
          variables: [
            _mass,
            const FormulaVariable('V', 'Volume', 'm³', 2, .1, 20),
          ],
          rhs: 'm/V',
        ),
        (
          forms: {'v=d/t'},
          equation: 'v = d/t',
          output: 'v',
          title: 'Average speed',
          unit: 'm/s',
          info: 'Distance divided by elapsed positive time; a magnitude, not a directed velocity.',
          scene: FormulaScene.speed,
          variables: [
            const FormulaVariable('d', 'Distance', 'm', 12, 0, 100),
            const FormulaVariable('t', 'Time', 's', 4, .1, 30),
          ],
          rhs: 'd/t',
        ),
        (
          forms: {'F=k*x', 'F=x*k'},
          equation: 'F = kx',
          output: 'F',
          title: 'Spring force magnitude',
          unit: 'N',
          info: 'Ideal Hooke-law magnitude for nonnegative displacement; the restoring force opposes displacement.',
          scene: FormulaScene.elastic,
          variables: [
            const FormulaVariable('k', 'Spring constant', 'N/m', 10, .1, 100),
            const FormulaVariable('x', 'Displacement', 'm', .2, 0, 2),
          ],
          rhs: 'k*x',
        ),
        (
          forms: {'P=F/A', 'p=F/A'},
          equation: 'P = F/A',
          output: 'P',
          title: 'Average contact pressure',
          unit: 'Pa',
          info: 'Normal force spread uniformly over a positive contact area. Pressure is force per unit area, not a structural safety rating.',
          scene: FormulaScene.pressure,
          variables: [
            const FormulaVariable('F', 'Normal force', 'N', 20, 0, 200),
            const FormulaVariable('A', 'Contact area', 'm²', .5, .01, 5),
          ],
          rhs: 'F/A',
        ),
        (
          forms: {'v=f*λ', 'v=λ*f', 'v=f*lambda', 'v=lambda*f', 'v=f*L'},
          equation: 'v = fλ',
          output: 'v',
          title: 'Wave speed',
          unit: 'm/s',
          info: 'For a periodic traveling wave, speed equals frequency times wavelength. The diagram is a schematic spatial wave, not wave propagation over time.',
          scene: FormulaScene.wave,
          variables: [
            const FormulaVariable('f', 'Frequency', 'Hz', 5, .1, 100),
            const FormulaVariable('L', 'Wavelength λ', 'm', 2, .01, 10),
          ],
          rhs: 'f*L',
        ),
        (
          forms: {'f=1/T'},
          equation: 'f = 1/T',
          output: 'f',
          title: 'Frequency and period',
          unit: 'Hz',
          info: 'Period is the positive duration of one cycle. Frequency is cycles per second.',
          scene: FormulaScene.frequency,
          variables: [const FormulaVariable('T', 'Period', 's', .5, .01, 10)],
          rhs: '1/T',
        ),
        (
          forms: {'c=n/V', 'C=n/V'},
          equation: 'c = n/V',
          output: 'c',
          title: 'Molar concentration',
          unit: 'mol/L',
          info: 'Amount of solute in moles divided by total solution volume in liters. This is analytical concentration, not activity or chemical equilibrium.',
          scene: FormulaScene.concentration,
          variables: [
            const FormulaVariable('n', 'Solute amount', 'mol', .5, 0, 5),
            const FormulaVariable('V', 'Solution volume', 'L', .25, .01, 5),
          ],
          rhs: 'n/V',
        ),
        (
          forms: {'n=m/M'},
          equation: 'n = m/M',
          output: 'n',
          title: 'Amount of substance',
          unit: 'mol',
          info: 'Mass in grams divided by the positive molar mass in grams per mole. Enter a molar mass from your textbook; no element identification is inferred.',
          scene: FormulaScene.amount,
          variables: [
            const FormulaVariable('m', 'Mass', 'g', 18, 0, 500),
            const FormulaVariable('M', 'Molar mass', 'g/mol', 18, 1, 500),
          ],
          rhs: 'm/M',
        ),
        (
          forms: {'m=n*M', 'm=M*n'},
          equation: 'm = nM',
          output: 'm',
          title: 'Mass from moles',
          unit: 'g',
          info: 'Amount in moles times molar mass in grams per mole. Use a known molar mass; this example does not identify a substance.',
          scene: FormulaScene.amount,
          variables: [
            const FormulaVariable('n', 'Amount', 'mol', 2, 0, 10),
            const FormulaVariable('M', 'Molar mass', 'g/mol', 18, 1, 500),
          ],
          rhs: 'n*M',
        ),
      ];

  // A star in a declared catalog form marks one genuine factor boundary.
  // It is optional for familiar textbook implicit products, but not allowed
  // inside a number, identifier, exponent or the output variable.
  static RegExp _catalogPattern(String form) {
    final pattern = StringBuffer('^');
    for (final character in form.split('')) {
      if (character == '*') {
        pattern.write(r'\s*\*?\s*');
      } else if ('=/^()'.contains(character)) {
        pattern.write(r'\s*');
        pattern.write(RegExp.escape(character));
        pattern.write(r'\s*');
      } else {
        pattern.write(RegExp.escape(character));
      }
    }
    pattern.write(r'$');
    return RegExp(pattern.toString());
  }

  static final _catalogPatterns = [
    for (final entry in _catalog) entry.forms.map(_catalogPattern).toList(),
  ];

  // Expand compact scientific notation as an atomic decimal literal before
  // implicit multiplication. Previously 1e-3 became 1*e-3 (Euler's number).
  // Preserve exact decimal text rather than converting/re-rounding through
  // binary64; bound the expansion so graph/parser work stays predictable.
  static String? _expandScientificLiterals(String source) {
    final malformed = RegExp(
      r'[0-9]\s+[eE]\s*[+\-]?\s*[0-9]|'
      r'[0-9][eE]\s+[+\-]?\s*[0-9]|'
      r'[0-9][eE][+\-]\s+[0-9]|'
      r'[0-9][eE][+\-]?[0-9]+\.',
    );
    if (malformed.hasMatch(source)) return null;
    final pattern = RegExp(
      r'(^|[^A-Za-z0-9_.])([0-9]+(?:\.[0-9]*)?|\.[0-9]+)[eE]([+\-]?[0-9]+)(?![0-9.])',
    );
    var invalid = false;
    final expanded = source.replaceAllMapped(pattern, (m) {
      final mantissa = m[2]!, exponent = int.tryParse(m[3]!);
      final raw = mantissa.replaceAll('.', '');
      if (exponent == null || exponent.abs() > 24 || raw.length > 24) {
        invalid = true;
        return m[0]!;
      }
      // Reject a second exponent marker rather than interpreting it as a
      // new product with Euler's constant. Use an explicit * for that.
      if (m.end < source.length && RegExp(r'[eE]').hasMatch(source[m.end])) {
        invalid = true;
        return m[0]!;
      }
      final dot = mantissa.indexOf('.');
      final position = (dot == -1 ? mantissa.length : dot) + exponent;
      String decimal;
      if (position <= 0) {
        decimal = '0.' + '0' * -position + raw;
      } else if (position >= raw.length) {
        decimal = raw + '0' * (position - raw.length);
      } else {
        decimal = '${raw.substring(0, position)}.${raw.substring(position)}';
      }
      final parts = decimal.split('.');
      final whole = parts.first.replaceFirst(RegExp(r'^0+(?=[0-9])'), '');
      final fraction = parts.length == 2
          ? parts.last.replaceFirst(RegExp(r'0+$'), '')
          : '';
      return '${m[1]}$whole${fraction.isEmpty ? "" : ".$fraction"}';
    });
    return invalid ? null : expanded;
  }

  static String? _naturalMathProducts(String source) {
    const functions = {
      'sin',
      'cos',
      'tan',
      'sqrt',
      'abs',
      'ln',
      'arcsin',
      'arccos',
      'arctan',
    };
    const constants = {'pi', 'e', 'theta'};
    // Do not turn arbitrary OCR words such as "secret" into products.
    final classroom = RegExp(r'^[abcxyzuvmknghtr]{2}$');
    final coordinates = RegExp(r'^[abcxyz]{3}$');
    final tokenPattern = RegExp(
      r'[A-Za-z][A-Za-z0-9_]*|[0-9]+(?:\.[0-9]*)?|\.[0-9]+|[+*/^().-]',
    );
    final tokens = <String>[];
    var position = 0;
    for (final token in tokenPattern.allMatches(source)) {
      if (source.substring(position, token.start).trim().isNotEmpty)
        return null;
      final word = token[0]!;
      position = token.end;
      if (RegExp(r'^[A-Za-z]').hasMatch(word) &&
          !functions.contains(word) &&
          !constants.contains(word) &&
          word.length > 1) {
        // A number after a variable is an ambiguous subscript, not x*2.
        if (classroom.hasMatch(word) || coordinates.hasMatch(word)) {
          tokens.addAll(word.split(''));
        } else {
          return null;
        }
      } else {
        tokens.add(word);
      }
    }
    if (source.substring(position).trim().isNotEmpty || tokens.isEmpty)
      return null;
    bool identifier(String value) => RegExp(r'^[A-Za-z]').hasMatch(value);
    bool number(String value) => RegExp(r'^(?:[0-9]|\.[0-9])').hasMatch(value);
    bool classroomLetter(String value) =>
        RegExp(r'^[abcxyzuvmknghtr]$').hasMatch(value);
    final out = StringBuffer();
    String? previous;
    for (final token in tokens) {
      if (previous != null) {
        final leftValue =
            number(previous) || previous == ')' || identifier(previous);
        final rightValue = identifier(token) || token == '(' || number(token);
        if (leftValue && rightValue) {
          if (functions.contains(previous)) {
            if (token != '(') return null;
          } else {
            if (number(token) && previous != ')') return null;
            if (identifier(previous) &&
                identifier(token) &&
                !((classroomLetter(previous) && classroomLetter(token)) ||
                    (classroomLetter(previous) && functions.contains(token)))) {
              return null;
            }
            out.write('*');
          }
        }
      }
      out.write(token);
      previous = token;
    }
    return out.toString();
  }

  bool looksLikeFormula(String input) {
    final s = normalizeBanglaNumerals(input).trim().replaceFirst(
      RegExp(r'^(?:plot|graph|visualize|show)\s+', caseSensitive: false),
      '',
    );
    return RegExp(r'^(?:[A-Za-zρ][A-Za-z0-9_]*|f\s*\(\s*x\s*\))\s*=')
        .hasMatch(s);
  }

  FormulaParseResult parse(String input) {
    if (input.trim().length > 160)
      return const FormulaParseResult(
        null,
        'Keep one explicit formula under 160 characters.',
      );
    var s = normalizeBanglaNumerals(input).trim().replaceFirst(
      RegExp(r'^(?:plot|graph|visualize|show)\s+', caseSensitive: false),
      '',
    );
    if (RegExp(r'[0-9.]\s*½|½\s*[0-9.]').hasMatch(s)) {
      return const FormulaParseResult(
        null,
        'Write mixed numbers explicitly, for example (2 + 1/2).',
      );
    }
    s = s
        .replaceAll('×', '*')
        .replaceAll('·', '*')
        .replaceAll('÷', '/')
        .replaceAll('−', '-')
        // A fraction glyph is an atomic number. Keep its grouping so that
        // e.g. 2 / ½ remains 2 / (1/2), not 2 / 1 / 2.
        .replaceAll(RegExp(r'\(\s*½\s*\)'), '(1/2)')
        .replaceAll('½', '(1/2)')
        .replaceAll('²', '^2')
        .replaceAll('³', '^3')
        .replaceAll('π', 'pi');
    s = s.replaceAllMapped(
      RegExp(r'([A-Za-z])\s+squared?\b', caseSensitive: false),
      (m) => '${m[1]}^2',
    );
    // Writing .5 and 0.5 is equivalent; an explicit multiplication sign
    // preceding either must survive normalization.
    s = s.replaceAllMapped(
      RegExp(r'(^|[=+\-*/^(]\s*)\.(?=[0-9])'),
      (m) => '${m[1]}0.',
    );
    if (RegExp(r'[0-9.]\s+[0-9.]').hasMatch(s)) {
      return const FormulaParseResult(
        null,
        'Separate numbers with an explicit arithmetic operator.',
      );
    }
    final scientific = _expandScientificLiterals(s);
    if (scientific == null) {
      return const FormulaParseResult(
        null,
        'Use compact scientific notation such as 2e-3 (exponent −24 to 24), or explicit multiplication such as 2*e - 3.',
      );
    }
    s = scientific;
    final noSpace = s.replaceAll(RegExp(r'\s+'), '');
    if (RegExp(r'\*\*|/\*|\*/|=\*|\*$').hasMatch(noSpace)) {
      return const FormulaParseResult(
        null,
        'Check multiplication syntax; use a single * between factors.',
      );
    }
    for (final (index, entry) in _catalog.indexed) {
      if (_catalogPatterns[index].any((pattern) => pattern.hasMatch(s))) {
        return FormulaParseResult(
          FormulaModel(
            equation: entry.equation,
            output: entry.output,
            title: entry.title,
            unit: entry.unit,
            description: entry.info,
            scene: entry.scene,
            variables: entry.variables,
            expression: GrammarParser().parse(entry.rhs),
          ),
          null,
        );
      }
    }
    // Keep named physics relationships distinct from general arithmetic.
    final match = RegExp(
      r'^([A-Za-z][A-Za-z0-9_]*|f\s*\(\s*x\s*\))\s*=\s*(.+)$',
    ).firstMatch(s);
    if (match == null)
      return const FormulaParseResult(
        null,
        'Use one explicit equation, for example y = x^2 or F = mg.',
      );
    final output = match[1]!.replaceAll(RegExp(r'\s+'), '');
    // Tokenize first: never merge whitespace inside identifiers or numbers.
    // Classroom coordinate products (xy, ab, xyz) are explicit products in
    // the interpreted equation. Unknown multi-letter words stay errors.
    final natural = _naturalMathProducts(match[2]!);
    if (natural == null) {
      return const FormulaParseResult(
        null,
        'Use a known function or single-letter variables. Group ambiguous products with parentheses.',
      );
    }
    final rhs = natural;
    if (!RegExp(r'^[A-Za-z0-9_+\-*/^().]+$').hasMatch(rhs) ||
        rhs.length > 160) {
      return const FormulaParseResult(
        null,
        'Only basic real arithmetic and approved mathematical functions are supported.',
      );
    }
    var depth = 0, maxDepth = 0;
    for (final ch in rhs.split('')) {
      if (ch == '(') {
        depth++;
        maxDepth = math.max(maxDepth, depth);
      } else if (ch == ')') {
        depth--;
        if (depth < 0)
          return const FormulaParseResult(null, 'Check the parentheses.');
      }
    }
    if (depth != 0 ||
        maxDepth > 12 ||
        RegExp(r'[+\-*/^]').allMatches(rhs).length > 32) {
      return const FormulaParseResult(
        null,
        'The expression is too complex or parentheses are unbalanced.',
      );
    }
    const functions = {
      'sin',
      'cos',
      'tan',
      'sqrt',
      'abs',
      'ln',
      'arcsin',
      'arccos',
      'arctan',
    };
    const constants = {'e', 'pi'};
    final names = <String>{};
    for (final identifier in RegExp(r'[A-Za-z][A-Za-z0-9_]*').allMatches(rhs)) {
      final word = identifier[0]!;
      if (functions.contains(word)) {
        if (identifier.end >= rhs.length || rhs[identifier.end] != '(')
          return const FormulaParseResult(
            null,
            'Write a function with parentheses, e.g. sin(x).',
          );
      } else if (!constants.contains(word)) {
        if (word.length != 1 && word != 'theta')
          return FormulaParseResult(
            null,
            'Unrecognized symbol $word. Use explicit multiplication (m*g) or a single-letter variable.',
          );
        names.add(word);
      }
    }
    if (names.contains(output))
      return const FormulaParseResult(
        null,
        'This equation contains its output variable on both sides. It needs an implicit equation graph, not a function plot.',
      );
    if (names.length > 6)
      return const FormulaParseResult(
        null,
        'Choose a formula with at most six input variables.',
      );
    if (names.isEmpty) names.add('x');
    final ordered = names.toList()
      ..sort(
        (a, b) => a == b
            ? 0
            : a == 'x'
            ? -1
            : b == 'x'
            ? 1
            : a.compareTo(b),
      );
    try {
      final expression = GrammarParser().parse(rhs);
      final variables = [
        for (final name in ordered) FormulaVariable(name, name, '', 1, -10, 10),
      ];
      final model = FormulaModel(
        equation: '$output = $rhs',
        output: output,
        title: 'Function relationship',
        unit: '',
        description: 'Pure mathematics with unspecified units. Choose the horizontal-axis variable and set the other values. No physical meaning is inferred.',
        scene: FormulaScene.generic,
        variables: variables,
        expression: expression,
      );
      if (model.plot(ordered.first, model.samples, sampleCount: 81) == null &&
          model.evaluate(model.samples) == null) {
        return const FormulaParseResult(
          null,
          'No finite real result was found in the initial sample range.',
        );
      }
      return FormulaParseResult(model, null);
    } catch (_) {
      return const FormulaParseResult(
        null,
        'Could not parse the equation. Check operators, functions and parentheses.',
      );
    }
  }
}
