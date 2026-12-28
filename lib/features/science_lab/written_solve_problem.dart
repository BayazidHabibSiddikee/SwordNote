import 'bangla_numerals.dart';
import 'formula_engine.dart';
import 'unit_conversion.dart';

/// Reviewed, bounded equation-solving requests. Never infers missing fixed
/// values, physical units, or an unknown from a multi-variable math expression.
class WrittenSolveProblem {
  WrittenSolveProblem._(
    this.source,
    this.formulaSource,
    this.model,
    this.unknown,
    this.target,
    Map<String, double> values, {
    this.sides,
  }) : values = Map.unmodifiable(values);

  final String source, formulaSource, unknown;
  final FormulaModel model;
  final double target;
  final Map<String, double> values;
  final ({FormulaModel left, FormulaModel right})? sides;
  bool get isBalance => sides != null;
  FormulaVariable get variable =>
      model.variables.firstWhere((v) => v.symbol == unknown);
  double get lower => variable.min;
  double get upper => variable.max;
  String get request => isBalance
      ? '${model.equation}\nSolve for $unknown · left − right = 0 (fixed)\n'
            'Model interval: $lower to $upper'
      : '${model.equation}\nSolve for $unknown · target ${model.output} = $target ${model.unit}\n'
            '${model.variables.where((v) => v.symbol != unknown).map((v) => '${v.symbol} = ${values[v.symbol]} ${v.unit}').join(' · ')}'
            '\nModel interval: $lower to $upper';

  static bool looksLikeRequest(String source) =>
      RegExp(r'^\s*solve\b', caseSensitive: false).hasMatch(source);
  static const _number =
      r'[+\-]?(?:[0-9]+(?:\.[0-9]*)?|\.[0-9]+)(?:[eE][+\-]?[0-9]+)?';
  static const _n = r'([0-9]{1,6}(?:\.[0-9]{1,6})?)';
  static const _acceleration = r'm/s(?:²|\^2)';

  static WrittenSolveProblem? tryParse(String source) {
    if (source.length > 256 ||
        RegExp(r'[\r\n\x00-\x08\x0b-\x1f\x7f]').hasMatch(source))
      return null;
    final text = normalizeBanglaNumerals(source)
        .trim()
        .replaceAll('−', '-')
        .replaceAll(RegExp(r'[ \t]+'), ' ');
    WrittenSolveProblem? build(
      String equation,
      String unknown,
      String rawTarget,
      Map<String, String> fixed,
      FormulaScene scene, {
      ({FormulaModel left, FormulaModel right})? sides,
    }) {
      final model = FormulaParser().parse(equation).model;
      if (model == null ||
          model.scene != scene ||
          !model.variables.any((v) => v.symbol == unknown) ||
          fixed.length != model.variables.length - 1)
        return null;
      final values = Map<String, double>.of(model.samples);
      for (final v in model.variables.where((v) => v.symbol != unknown)) {
        final n = double.tryParse(fixed[v.symbol] ?? '');
        if (n == null || !n.isFinite || n < v.min || n > v.max) return null;
        values[v.symbol] = n;
      }
      try {
        final target = UnitConversion.parseNumber(rawTarget);
        if (model.rationalQuadratic(unknown, values) == null) return null;
        return WrittenSolveProblem._(
          source,
          equation,
          model,
          unknown,
          target,
          values,
          sides: sides,
        );
      } on FormatException {
        return null;
      }
    }

    // Exact SI templates, with case-sensitive units and nonnegative magnitudes.
    final prose = text.replaceFirst(RegExp(r'[.?]$'), '').trim();
    RegExpMatch? match(String p) => RegExp('^$p\$').firstMatch(prose);
    if (match(
          '[Ff]ind the mass of an object with weight $_n N at gravitational acceleration $_n $_acceleration',
        )
        case final m?) {
      return build('F=mg', 'm', m[1]!, {'g': m[2]!}, FormulaScene.weight);
    }
    if (match(
          '[Ff]ind the acceleration of a $_n kg mass under a net force of $_n N',
        )
        case final m?) {
      return build('F=ma', 'a', m[2]!, {'m': m[1]!}, FormulaScene.force);
    }
    if (match('[Ff]ind the speed of a $_n kg mass with kinetic energy $_n J')
        case final m?) {
      return build('K=1/2*m*v^2', 'v', m[2]!, {
        'm': m[1]!,
      }, FormulaScene.kinetic);
    }
    if (match(
          '[Ff]ind the resistance of a resistor with voltage $_n V and current $_n A',
        )
        case final m?) {
      return build('V=IR', 'R', m[1]!, {'I': m[2]!}, FormulaScene.circuit);
    }

    // More explicitly named SI inverse relationships. Keep the model's
    // original bounds and use only the actual measurements in the question.
    if (match(
          '[Ff]ind the contact area of a surface under a normal force of $_n N at a pressure of $_n Pa',
        )
        case final m?) {
      return build('P=F/A', 'A', m[2]!, {'F': m[1]!}, FormulaScene.pressure);
    }
    if (match(
          '[Ff]ind the current of a circuit with electrical power $_n W and voltage $_n V',
        )
        case final m?) {
      return build('P=VI', 'I', m[1]!, {'V': m[2]!}, FormulaScene.power);
    }
    if (match(
          '[Ff]ind the volume of an object with mass $_n kg and density $_n kg/m(?:³|\\^3)',
        )
        case final m?) {
      return build('ρ=m/V', 'V', m[2]!, {'m': m[1]!}, FormulaScene.density);
    }
    if (match(
          '[Ff]ind the mass of an object with momentum $_n kg(?:·| |\\*)m/s and speed $_n m/s',
        )
        case final m?) {
      return build('p=mv', 'm', m[1]!, {'v': m[2]!}, FormulaScene.momentum);
    }
    if (match(
          '[Ff]ind the wavelength of a wave with speed $_n m/s and frequency $_n Hz',
        )
        case final m?) {
      return build('v=fλ', 'L', m[1]!, {'f': m[2]!}, FormulaScene.wave);
    }

    if (!text.contains('=')) return null;
    final explicit = looksLikeRequest(text);
    final body = text
        .replaceFirst(RegExp(r'^solve\s+', caseSensitive: false), '')
        .trim();
    final parts = body.split('=');
    if (parts.length != 2) return null;
    final left = parts[0].trim(), right = parts[1].trim();
    final numeric = RegExp('^$_number\$');
    // The expression must contain an actual symbol. Do not manufacture an
    // unknown for constant equalities or treat units as variables.
    final leftNumber = numeric.hasMatch(left),
        rightNumber = numeric.hasMatch(right);
    if (leftNumber && rightNumber) return null;
    WrittenSolveProblem? balance() {
      // Bounded rational polynomial balances. Do not shift
      // denominators or silently lose a small term during subtraction.
      final allowed = RegExp(r'^[xXyYzZ0-9+.\-*/^() ²½×÷·]+$');
      final symbol = RegExp(r'[xXyYzZ]');
      bool balanced(String side) {
        var depth = 0;
        for (final char in side.split('')) {
          if (char == '(') depth++;
          if (char == ')' && --depth < 0) return false;
        }
        return depth == 0;
      }

      if (!allowed.hasMatch(left) ||
          !allowed.hasMatch(right) ||
          (!leftNumber && !symbol.hasMatch(left)) ||
          (!rightNumber && !symbol.hasMatch(right)) ||
          !balanced(left) ||
          !balanced(right) ||
          RegExp(r'[0-9]{7,}').hasMatch('$left=$right')) {
        return null;
      }
      final equation = 'difference=($left)-($right)';
      final model = FormulaParser().parse(equation).model;
      if (model == null ||
          model.scene != FormulaScene.generic ||
          model.variables.length != 1)
        return null;
      final axis = model.variables.single.symbol;
      if (model.exactQuadratic(axis) == null) return null;
      // Parse each original side separately using exactly the same grammar.
      // Never recover sides by splitting the normalized residual at a minus.
      final a = FormulaParser()
          .parse('leftSide=$left', constantAxis: axis)
          .model;
      final b = FormulaParser()
          .parse('rightSide=$right', constantAxis: axis)
          .model;
      if (a == null ||
          b == null ||
          a.exactQuadratic(axis) == null ||
          b.exactQuadratic(axis) == null)
        return null;
      return build(
        equation,
        axis,
        '0',
        {},
        FormulaScene.generic,
        sides: (left: a, right: b),
      );
    }

    if (!leftNumber && !rightNumber) return balance();
    // Keep the editable numeric target for existing "solve" studies. For
    // plain equations, prefer exact steps when both sides can be verified.
    if (!explicit) {
      final exact = balance();
      if (exact != null) return exact;
    }
    final expression = leftNumber ? right : left;
    final target = leftNumber ? left : right;
    // No free-form units, prose, hidden conditions or multiple symbols.
    // Generic math parser supplies a bounded, unitless single-variable model.
    if (!RegExp(r'^[xXyYzZ0-9+\-*/^(). ²³½×÷·]+$').hasMatch(expression) ||
        !RegExp(r'[xXyYzZ]').hasMatch(expression))
      return null;
    final equation = 'result=$expression';
    final model = FormulaParser().parse(equation).model;
    if (model == null ||
        model.scene != FormulaScene.generic ||
        model.variables.length != 1)
      return null;
    final unknown = model.variables.single.symbol;
    return build(equation, unknown, target, {}, FormulaScene.generic);
  }
}
