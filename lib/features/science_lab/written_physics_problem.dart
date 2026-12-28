import 'bangla_numerals.dart';
import 'formula_engine.dart';

/// Explicit SI question templates only. The actual values, requested output,
/// named physical quantity and model bounds must all agree.
class WrittenPhysicsProblem {
  WrittenPhysicsProblem._(this.source, this.model, Map<String, double> values)
    : values = Map.unmodifiable(values);

  final String source;
  final FormulaModel model;
  final Map<String, double> values;

  String get axis => switch (model.scene) {
    FormulaScene.kinetic => 'v',
    FormulaScene.circuit => 'I',
    _ => model.variables.first.symbol,
  };

  String get request =>
      '${model.equation}\n${model.variables.map((v) => '${v.symbol} = ${values[v.symbol]} ${v.unit}').join(' · ')}';

  static const _n = r'([0-9]{1,6}(?:\.[0-9]{1,6})?)';
  static const _acceleration = r'm/s(?:²|\^2)';

  static WrittenPhysicsProblem? tryParse(String source) {
    if (source.length > 256 ||
        RegExp(r'[\r\n\x00-\x08\x0b-\x1f\x7f]').hasMatch(source)) {
      return null;
    }
    final text = normalizeBanglaNumerals(source)
        .trim()
        .replaceAll(RegExp(r'[ \t]+'), ' ')
        .replaceFirst(RegExp(r'[.?]$'), '')
        .trim();

    RegExpMatch? match(String p) {
      // Preserve unit case (A is amperes, mA is not); only initial sentence
      // capitalization has explicit alternatives in this small grammar.
      final m = RegExp('^$p\$').firstMatch(text);
      return m != null && m.end == text.length ? m : null;
    }

    WrittenPhysicsProblem? build(
      String equation,
      Map<String, String> raw,
      FormulaScene scene,
    ) {
      final model = FormulaParser().parse(equation).model;
      if (model == null ||
          model.scene != scene ||
          raw.length != model.variables.length)
        return null;
      final values = <String, double>{};
      for (final v in model.variables) {
        final n = double.tryParse(raw[v.symbol] ?? '');
        if (n == null || !n.isFinite || n < v.min || n > v.max) return null;
        values[v.symbol] = n;
      }
      if (model.evaluate(values) == null) return null;
      return WrittenPhysicsProblem._(source, model, values);
    }

    if (match(
          '[Cc]alculate the weight of a mass of $_n kg at gravitational acceleration $_n $_acceleration',
        )
        case final m?) {
      return build('F=mg', {'m': m[1]!, 'g': m[2]!}, FormulaScene.weight);
    }
    if (match(
          '[Aa] $_n kg mass is in a region where gravitational acceleration is $_n $_acceleration\\. [Cc]alculate its weight',
        )
        case final m?) {
      return build('F=mg', {'m': m[1]!, 'g': m[2]!}, FormulaScene.weight);
    }
    if (match(
          '[Cc]alculate the net force on a $_n kg mass accelerating at $_n $_acceleration',
        )
        case final m?) {
      return build('F=ma', {'m': m[1]!, 'a': m[2]!}, FormulaScene.force);
    }
    if (match(
          '[Cc]alculate the kinetic energy of a $_n kg mass moving at $_n m/s',
        )
        case final m?) {
      return build('K=1/2*m*v^2', {
        'm': m[1]!,
        'v': m[2]!,
      }, FormulaScene.kinetic);
    }
    if (match(
          '[Cc]alculate the voltage across a $_n (?:ohm|Ω) resistor carrying $_n A',
        )
        case final m?) {
      return build('V=IR', {'R': m[1]!, 'I': m[2]!}, FormulaScene.circuit);
    }
    return null;
  }
}
