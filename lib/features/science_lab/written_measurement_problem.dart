import 'bangla_numerals.dart';
import 'measurement_uncertainty.dart';
import 'unit_conversion.dart';

/// Narrow reviewed grammar for measurement questions. The source retains
/// exact unit case, the intended quantity and stated uncertainty semantics.
class WrittenMeasurementProblem {
  const WrittenMeasurementProblem._({
    required this.source,
    required this.title,
    this.conversion,
    this.uncertainty,
  });

  final String source, title;
  final UnitConversion? conversion;
  final MeasurementUncertainty? uncertainty;

  String get request {
    if (conversion case final u?) {
      return '${u.value} ${u.from.symbol} → ${u.to.symbol} · ${u.quantity.label}';
    }
    final u = uncertainty!;
    return '${u.operation.expression} · a = ${u.a} ± ${u.ua} ${u.unitA.symbol}, b = ${u.b} ± ${u.ub} ${u.unitB.symbol}, ρ = ${u.rho} (standard uncertainties)';
  }

  static const _digits = r'[0-9০-৯]';
  static const _n =
      r'([+−-]?(?:' +
      _digits +
      r'+(?:\.' +
      _digits +
      r'*)?|\.' +
      _digits +
      r'+)(?:[eE][+−-]?' +
      _digits +
      r'+)?)';
  static const _unit = r'([^\s,]+)';

  static WrittenMeasurementProblem? tryParse(String source) {
    if (source.length > 256 ||
        RegExp(r'[\r\n\x00-\x08\x0b-\x1f\x7f]').hasMatch(source))
      return null;
    final text = source
        .trim()
        .replaceAll(RegExp(r'[ \t]+'), ' ')
        .replaceFirst(RegExp(r'[.?]$'), '')
        .trim();

    RegExpMatch? match(String p) {
      final m = RegExp('^$p\$').firstMatch(text);
      return m != null && m.end == text.length ? m : null;
    }

    double number(String raw) =>
        UnitConversion.parseNumber(normalizeBanglaNumerals(raw));

    StudyUnit unit(String raw) =>
        StudyUnit.fromSymbol(raw) ??
        (throw const FormatException('Unsupported unit.'));

    StudyUnit difference(StudyUnit u) => switch (u) {
      StudyUnit.kelvin || StudyUnit.deltaKelvin => StudyUnit.deltaKelvin,
      StudyUnit.celsius || StudyUnit.deltaCelsius => StudyUnit.deltaCelsius,
      StudyUnit.fahrenheit ||
      StudyUnit.deltaFahrenheit => StudyUnit.deltaFahrenheit,
      _ => throw const FormatException('Expected a temperature unit.'),
    };

    WrittenMeasurementProblem convert(
      RegExpMatch m, {
      UnitQuantity? expected,
      bool isRise = false,
    }) {
      final value = number(m[1]!);
      var from = unit(m[2]!), to = unit(m[3]!);
      if (expected == UnitQuantity.temperatureDifference) {
        from = difference(from);
        to = difference(to);
      }
      final c = UnitConversion(value: value, from: from, to: to);
      if ((expected != null && c.quantity != expected) ||
          (isRise && value < 0)) {
        throw const FormatException('Wrong temperature quantity or sign.');
      }
      return WrittenMeasurementProblem._(
        source: source,
        title: c.quantity.label,
        conversion: c,
      );
    }

    WrittenMeasurementProblem propagate(
      RegExpMatch m, {
      required bool independent,
    }) {
      final verb = m[1]!.toLowerCase(), connector = m[4]!.toLowerCase();
      final operation = switch (verb) {
        'add' when connector == 'and' => UncertaintyOperation.add,
        'subtract' when connector == 'from' => UncertaintyOperation.subtract,
        'multiply' when connector == 'by' => UncertaintyOperation.multiply,
        'divide' when connector == 'by' => UncertaintyOperation.divide,
        _ => throw const FormatException('Unsupported operation wording.'),
      };
      final x = number(m[2]!), ux = number(m[7]!);
      final y = number(m[5]!), uy = number(m[9]!);
      final unitX = unit(m[3]!), unitY = unit(m[6]!);
      // The source states uncertainties in the same input-unit roles. Do not
      // guess whether an unlike unit is an error or a separate quantity.
      if (unitX != unit(m[8]!) || unitY != unit(m[10]!)) {
        throw const FormatException(
          'Uncertainty and measurement units must match.',
        );
      }
      final reverse = operation == UncertaintyOperation.subtract;
      final u = MeasurementUncertainty(
        operation: operation,
        a: reverse ? y : x,
        ua: reverse ? uy : ux,
        unitA: reverse ? unitY : unitX,
        b: reverse ? x : y,
        ub: reverse ? ux : uy,
        unitB: reverse ? unitX : unitY,
        rho: independent ? 0 : number(m[11]!),
      );
      return WrittenMeasurementProblem._(
        source: source,
        title: 'Supplied standard uncertainties · ${u.operation.label}',
        uncertainty: u,
      );
    }

    try {
      if (match('[Cc]onvert an absolute temperature of $_n $_unit to $_unit')
          case final m?) {
        return convert(m, expected: UnitQuantity.absoluteTemperature);
      }
      if (match(
            '[Cc]onvert a temperature (?:difference|change) of $_n $_unit to $_unit',
          )
          case final m?) {
        return convert(m, expected: UnitQuantity.temperatureDifference);
      }
      if (match(
            '[Aa] temperature rises by $_n $_unit\\. [Ee]xpress the rise in $_unit',
          )
          case final m?) {
        return convert(
          m,
          expected: UnitQuantity.temperatureDifference,
          isRise: true,
        );
      }
      if (match('[Cc]onvert $_n $_unit to $_unit') case final m?) {
        return convert(m);
      }
      const prefix = r'([Aa]dd|[Ss]ubtract|[Mm]ultiply|[Dd]ivide) ';
      const operands = '$_n $_unit (and|from|by) $_n $_unit';
      if (match(
            '$prefix$operands with independent standard uncertainties $_n $_unit and $_n $_unit',
          )
          case final m?) {
        return propagate(m, independent: true);
      }
      if (match(
            '$prefix$operands with standard uncertainties $_n $_unit and $_n $_unit, correlation coefficient $_n',
          )
          case final m?) {
        return propagate(m, independent: false);
      }
    } on FormatException {
      return null;
    }
    return null;
  }
}
