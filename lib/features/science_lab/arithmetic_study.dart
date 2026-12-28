import 'bangla_numerals.dart';

enum ArithmeticOperation {
  add('+', 'Add'),
  subtract('−', 'Subtract'),
  multiply('×', 'Multiply'),
  divide('÷', 'Share equally');

  const ArithmeticOperation(this.symbol, this.label);
  final String symbol, label;
}

/// Small whole-number arithmetic model. Values are exactly integers; this is
/// not an expression evaluator, fraction solver, or negative-number model.
class ArithmeticStudy {
  ArithmeticStudy({required this.operation, required this.a, required this.b}) {
    if (a < 0 || a > 100 || b < 0 || b > 100)
      throw const FormatException('Use whole numbers from 0 to 100.');
    if (operation == ArithmeticOperation.add && a + b > 100)
      throw const FormatException(
        'Keep the total at most 100 in this counting model.',
      );
    if (operation == ArithmeticOperation.subtract && b > a)
      throw const FormatException(
        'Take away no more than the starting amount in this whole-number worksheet.',
      );
    if (operation == ArithmeticOperation.multiply && (a > 10 || b > 10))
      throw const FormatException(
        'Use 0–10 rows and 0–10 objects per row in this array.',
      );
    if (operation == ArithmeticOperation.divide && (b < 1 || b > 10))
      throw const FormatException(
        'Share into 1–10 equal groups. Division by zero is not defined.',
      );
  }
  final ArithmeticOperation operation;
  final int a, b;
  int get result => switch (operation) {
    ArithmeticOperation.add => a + b,
    ArithmeticOperation.subtract => a - b,
    ArithmeticOperation.multiply => a * b,
    ArithmeticOperation.divide => a ~/ b,
  };
  int get remainder => operation == ArithmeticOperation.divide ? a % b : 0;
  String get equation =>
      '$a ${operation.symbol} $b = $result${remainder == 0 ? '' : ' remainder $remainder'}';
  static const addExample = 'Arithmetic: 8 + 4';
  static const subtractExample = 'Arithmetic: 13 − 5';
  static const multiplyExample = 'Arithmetic: 6 × 4';
  static const divideExample = 'Arithmetic: 27 ÷ 3';
  static final _explicit = RegExp(r'^\s*arithmetic\s*:', caseSensitive: false);
  // A bare slash remains fraction notation unless the user explicitly opens
  // the Arithmetic worksheet. Bare whole-number operations are unambiguous.
  static final _bare = RegExp(
    r'^\s*\d{1,3}\s*[+−\-×x*÷]\s*\d{1,3}(?:\s*=\s*\d{1,3})?\s*$',
  );
  static bool looksLikeRequest(String text) =>
      _explicit.hasMatch(text) || _bare.hasMatch(normalizeBanglaNumerals(text));
  static int parseNumber(String raw) {
    final text = normalizeBanglaNumerals(raw).trim();
    if (!RegExp(r'^\d{1,3}$').hasMatch(text))
      throw const FormatException('Enter a whole number from 0 to 100.');
    final n = int.parse(text);
    if (n > 100)
      throw const FormatException('Enter a whole number from 0 to 100.');
    return n;
  }

  factory ArithmeticStudy.parse(String text) {
    if (text.length > 128 || !looksLikeRequest(text))
      throw const FormatException(
        'Use Arithmetic: 8 + 4, or a single whole-number operation.',
      );
    final body = normalizeBanglaNumerals(text).replaceFirst(_explicit, '');
    final m = RegExp(
      r'^\s*(\d{1,3})\s*([+−\-×x*÷/])\s*(\d{1,3})(?:\s*=\s*(\d{1,3}))?\s*$',
    ).firstMatch(body);
    if (m == null)
      throw const FormatException('Enter two whole numbers with +, −, × or ÷.');
    final op = switch (m[2]!) {
      '+' => ArithmeticOperation.add,
      '−' || '-' => ArithmeticOperation.subtract,
      '×' || 'x' || '*' => ArithmeticOperation.multiply,
      _ => ArithmeticOperation.divide,
    };
    final study = ArithmeticStudy(
      operation: op,
      a: parseNumber(m[1]!),
      b: parseNumber(m[3]!),
    );
    if (m[4] != null &&
        (study.remainder != 0 || int.parse(m[4]!) != study.result))
      throw FormatException(
        'The written answer does not match the calculation. Review ${study.equation}, or remove the answer to explore.',
      );
    return study;
  }
}
