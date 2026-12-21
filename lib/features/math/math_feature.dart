import 'package:math_expressions/math_expressions.dart';
import '../../services/model/models.dart';

class MathGraphResult {
  final String expression;
  final ChartOutput chart;

  const MathGraphResult({required this.expression, required this.chart});
}

/// Detects simple functions in recognized handwriting and samples them for a graph.
class MathFeature {
  static const double _minX = -10;
  static const double _maxX = 10;
  static const int _sampleCount = 201;

  MathGraphResult? graphRecognizedText(String recognizedText) {
    final expression = _extractFunction(recognizedText);
    if (expression == null) return null;

    try {
      final parsed = GrammarParser().parse(expression);
      final spots = <ChartSpot>[];
      for (var index = 0; index < _sampleCount; index++) {
        final x = _minX + (_maxX - _minX) * index / (_sampleCount - 1);
        try {
          final context = ContextModel()..bindVariableName('x', Number(x));
          final value = parsed.evaluate(EvaluationType.REAL, context);
          if (value is num && value.isFinite) {
            spots.add(ChartSpot(x, value.toDouble()));
          }
        } on Object {
          // Undefined values such as a vertical asymptote are gaps in the graph.
        }
      }

      if (spots.length < 2) return null;
      return MathGraphResult(
        expression: expression,
        chart: ChartOutput(spots: spots, latex: expression),
      );
    } on Object {
      return null;
    }
  }

  String? _extractFunction(String input) {
    var expression = input.trim().toLowerCase();
    if (expression.isEmpty) return null;

    expression = expression
        .replaceAll('×', '*')
        .replaceAll('⋅', '*')
        .replaceAll('·', '*')
        .replaceAll('÷', '/')
        .replaceAll('−', '-')
        .replaceAll('–', '-')
        .replaceAll('²', '^2')
        .replaceAll('³', '^3')
        .replaceAll('⁴', '^4')
        .replaceAll('⁵', '^5')
        .replaceAll('⁶', '^6')
        .replaceAll('⁷', '^7')
        .replaceAll('⁸', '^8')
        .replaceAll('⁹', '^9')
        .replaceAll('⁰', '^0')
        .replaceAll(RegExp(r'\s+'), '');

    final assignment = RegExp(r'^(?:y(?:\(x\))?|f\(x\))=(.+)$');
    final match = assignment.firstMatch(expression);
    if (match != null) {
      expression = match.group(1)!;
    } else if (!expression.contains('x') ||
        !RegExp(r'[x+*/^()-]').hasMatch(expression)) {
      return null;
    }

    expression = expression
        .replaceAllMapped(RegExp(r'(\d)(x)'), (match) => '${match[1]}*${match[2]}')
        .replaceAllMapped(RegExp(r'(x)(\d)'), (match) => '${match[1]}^${match[2]}');
    return expression;
  }
}
