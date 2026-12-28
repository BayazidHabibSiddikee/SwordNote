import 'bangla_numerals.dart';

/// Exact, bounded decimal and proportional reasoning. All input digits are
/// retained; only diagram proportions use floating-point values.
enum NumeracyOperation {
  compare('Compare decimals'),
  multiply('Multiply decimals'),
  percent('Percentage of a whole'),
  change('Percentage change'),
  ratio('Ratio shares'),
  split('Divide a total in a ratio'),
  scale('Scale an equivalent ratio');

  const NumeracyOperation(this.label);
  final String label;
}

class ExactNumber {
  factory ExactNumber(BigInt n, BigInt d) {
    if (d == BigInt.zero) throw const FormatException('Cannot divide by zero.');
    if (d.isNegative) {
      n = -n;
      d = -d;
    }
    final g = n.gcd(d);
    return ExactNumber._(n ~/ g, d ~/ g);
  }
  ExactNumber._(this.n, this.d);
  final BigInt n, d;
  static final hundred = ExactNumber(BigInt.from(100), BigInt.one);
  static final one = ExactNumber(BigInt.one, BigInt.one);
  static const digits = r'\d{1,6}(?:\.\d{1,6})?';
  factory ExactNumber.parse(String s) {
    if (!RegExp('^$digits\$').hasMatch(s)) {
      throw const FormatException(
        'Enter a nonnegative decimal with up to six digits on either side of the point.',
      );
    }
    final p = s.split('.');
    return ExactNumber(
      BigInt.parse(p.join()),
      BigInt.from(10).pow(p.length == 2 ? p[1].length : 0),
    );
  }
  ExactNumber operator +(ExactNumber b) =>
      ExactNumber(n * b.d + b.n * d, d * b.d);
  ExactNumber operator -(ExactNumber b) =>
      ExactNumber(n * b.d - b.n * d, d * b.d);
  ExactNumber operator *(ExactNumber b) => ExactNumber(n * b.n, d * b.d);
  ExactNumber operator /(ExactNumber b) => ExactNumber(n * b.d, d * b.n);
  int compareTo(ExactNumber b) => (n * b.d).compareTo(b.n * d);
  String get percentText =>
      d != BigInt.one && text.contains('/') ? '($text)%' : '$text%';
  double get approximate => n.toDouble() / d.toDouble();
  String get text {
    var x = d, twos = 0, fives = 0;
    final two = BigInt.from(2), five = BigInt.from(5);
    while (x % two == BigInt.zero) {
      x ~/= two;
      twos++;
    }
    while (x % five == BigInt.zero) {
      x ~/= five;
      fives++;
    }
    if (x != BigInt.one) return '$n/$d';
    final places = twos > fives ? twos : fives;
    final units = (n.abs() * BigInt.from(10).pow(places)) ~/ d;
    final sign = n.isNegative ? '-' : '';
    if (places == 0) return '$sign$units';
    final raw = units.toString().padLeft(places + 1, '0');
    return '$sign${raw.substring(0, raw.length - places)}.${raw.substring(raw.length - places)}';
  }
}

class NumeracyStudy {
  NumeracyStudy({
    required this.operation,
    required this.a,
    required this.b,
    this.c,
  }) : x = ExactNumber.parse(a),
       y = ExactNumber.parse(b),
       z = c == null ? null : ExactNumber.parse(c) {
    final needsC =
        operation == NumeracyOperation.split ||
        operation == NumeracyOperation.scale;
    if (needsC != (c != null)) {
      throw const FormatException(
        'Supply the required values for this operation.',
      );
    }
    if (isRatio && (x.n == BigInt.zero || y.n == BigInt.zero)) {
      throw const FormatException('Both ratio parts must be positive.');
    }
    if (operation == NumeracyOperation.change && x.n == BigInt.zero) {
      throw const FormatException(
        'Percentage change requires a positive initial value.',
      );
    }
    if (operation == NumeracyOperation.percent &&
        x.compareTo(ExactNumber.hundred) > 0) {
      throw const FormatException('For a part of the whole, enter 0–100%.');
    }
  }
  final NumeracyOperation operation;
  final String a, b;
  final String? c;
  final ExactNumber x, y;
  final ExactNumber? z;
  bool get isRatio =>
      operation == NumeracyOperation.ratio ||
      operation == NumeracyOperation.split ||
      operation == NumeracyOperation.scale;
  ExactNumber get firstShare => x / (x + y);
  ExactNumber get secondShare => y / (x + y);
  ExactNumber? get result => switch (operation) {
    NumeracyOperation.compare => null,
    NumeracyOperation.multiply => x * y,
    NumeracyOperation.percent => x * y / ExactNumber.hundred,
    NumeracyOperation.change => (y - x) / x * ExactNumber.hundred,
    NumeracyOperation.ratio => firstShare * ExactNumber.hundred,
    NumeracyOperation.split => firstShare * z!,
    NumeracyOperation.scale => z! * y / x,
  };
  ExactNumber? get secondResult => switch (operation) {
    NumeracyOperation.ratio => secondShare * ExactNumber.hundred,
    NumeracyOperation.split => secondShare * z!,
    _ => null,
  };
  String get relation => x.compareTo(y) < 0
      ? '<'
      : x.compareTo(y) > 0
      ? '>'
      : '=';
  String get equation => switch (operation) {
    NumeracyOperation.compare => '$a $relation $b',
    NumeracyOperation.multiply => '$a × $b = ${result!.text}',
    NumeracyOperation.percent => '$a% of $b = ${result!.text}',
    NumeracyOperation.change =>
      '$a → $b: ${result!.n.isNegative || result!.n == BigInt.zero ? '' : '+'}${result!.percentText}',
    NumeracyOperation.ratio =>
      '$a : $b — first ${result!.percentText}, second ${secondResult!.percentText}',
    NumeracyOperation.split =>
      '$c in $a : $b = ${result!.text} and ${secondResult!.text}',
    NumeracyOperation.scale => '$a : $b = $c : ${result!.text}',
  };
  String get explanation {
    final placesA = a.contains('.') ? a.split('.')[1].length : 0;
    final placesB = b.contains('.') ? b.split('.')[1].length : 0;
    final places = placesA > placesB ? placesA : placesB;
    String align(String s) => places == 0
        ? s
        : (s.contains('.') ? s : '$s.').padRight(
            (s.split('.')[0].length) + 1 + places,
            '0',
          );
    return switch (operation) {
      NumeracyOperation.compare =>
        'Align place values: ${align(a)} $relation ${align(b)}.',
      NumeracyOperation.multiply =>
        'Multiply the exact decimal values without rounding.',
      NumeracyOperation.percent => 'Whole = $b. Multiply $b by $a/100.',
      NumeracyOperation.change =>
        'Initial value = $a. Change = ${(y - x).text}. Divide by the initial value, then multiply by 100.',
      NumeracyOperation.ratio =>
        'First share = $a/($a + $b); second share = $b/($a + $b). Both are shares of the same whole.',
      NumeracyOperation.split =>
        'Total = $c. Divide in the proportions $a/($a + $b) and $b/($a + $b). Treat quantities as divisible, not discrete objects.',
      NumeracyOperation.scale =>
        'First amount = $c. Scale both parts by the same factor $c/$a.',
    };
  }

  static const compareExample = 'Decimal: compare 0.6 and 0.58';
  static const multiplyExample = 'Decimal: 2.5 × 3.2';
  static const percentExample = 'Percentage: 15% of 80';
  static const changeExample = 'Percentage change: 80 to 100';
  static const ratioExample = 'Ratio: 3:2';
  static const splitExample = 'Ratio: 3:2, total=35';
  static const scaleExample = 'Ratio: 2:3, first=8';
  static const _n = '(${ExactNumber.digits})';
  static final _prefix = RegExp(
    r'^\s*(?:decimals?|percentage(?: change)?|ratios?)\s*:',
    caseSensitive: false,
  );
  static final _multiply = RegExp('^$_n\\s*[×*]\\s*$_n\$');
  static final _percent = RegExp(
    '^$_n\\s*%\\s+of\\s+$_n\$',
    caseSensitive: false,
  );
  static final _writtenComparison = RegExp('^$_n\\s*([<>=])\\s*$_n\$');
  static String _clean(String source) =>
      normalizeBanglaNumerals(source)
          .trim()
          .replaceFirst(RegExp(r'^find\s+', caseSensitive: false), '')
          .replaceFirst(RegExp(r'[.?]$'), '')
          .trim();
  static bool looksLikeRequest(String source) {
    final t = _clean(source);
    return _prefix.hasMatch(t) ||
        _percent.hasMatch(t) ||
        _writtenComparison.hasMatch(t) ||
        (_multiply.hasMatch(t) && t.contains('.'));
  }

  factory NumeracyStudy.parse(String source) {
    if (source.length > 128 || !looksLikeRequest(source)) {
      throw const FormatException(
        'Use Decimal: compare 0.6 and 0.58, Percentage: 15% of 80, or Ratio: 3:2.',
      );
    }
    final t = _clean(source);
    final prefix = _prefix.firstMatch(t)?.group(0)?.toLowerCase();
    final body = t.replaceFirst(_prefix, '').trim();
    NumeracyStudy? match(
      String pattern,
      NumeracyOperation op, {
      bool third = false,
    }) {
      final m = RegExp(pattern, caseSensitive: false).firstMatch(body);
      return m == null
          ? null
          : NumeracyStudy(
              operation: op,
              a: m[1]!,
              b: m[2]!,
              c: third ? m[3] : null,
            );
    }

    final comparison = _writtenComparison.firstMatch(body);
    if (comparison != null && (prefix == null || prefix.contains('decimal'))) {
      final study = NumeracyStudy(
        operation: NumeracyOperation.compare,
        a: comparison[1]!,
        b: comparison[3]!,
      );
      if (comparison[2] != study.relation) {
        throw FormatException(
          'The written comparison does not match the calculation. Review ${study.equation}, or use Decimal: compare the two numbers.',
        );
      }
      return study;
    }
    NumeracyStudy? result;
    if (prefix?.contains('decimal') == true) {
      result =
          match('^compare\\s+$_n\\s+and\\s+$_n\$', NumeracyOperation.compare) ??
          match(_multiply.pattern, NumeracyOperation.multiply);
    } else if (prefix?.contains('change') == true) {
      result = match('^$_n\\s+to\\s+$_n\$', NumeracyOperation.change);
    } else if (prefix?.contains('ratio') == true) {
      result =
          match(
            '^$_n\\s*:\\s*$_n\\s*,\\s*total\\s*=\\s*$_n\$',
            NumeracyOperation.split,
            third: true,
          ) ??
          match(
            '^$_n\\s*:\\s*$_n\\s*,\\s*first\\s*=\\s*$_n\$',
            NumeracyOperation.scale,
            third: true,
          ) ??
          match('^$_n\\s*:\\s*$_n\$', NumeracyOperation.ratio);
    } else if (prefix?.contains('percentage') == true ||
        _percent.hasMatch(body)) {
      result = match(_percent.pattern, NumeracyOperation.percent);
    } else {
      result = match(_multiply.pattern, NumeracyOperation.multiply);
    }
    if (result == null) {
      throw const FormatException(
        'Use one supported decimal, percentage or ratio operation.',
      );
    }
    return result;
  }
}
