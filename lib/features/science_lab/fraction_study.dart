import 'bangla_numerals.dart';

/// Exact, bounded nonnegative rational arithmetic for a visual worksheet.
/// A part is always a fraction of one common whole.
enum FractionOperation {
  show('Show parts'),
  compare('Compare'),
  add('Add'),
  subtract('Subtract');

  const FractionOperation(this.label);
  final String label;
}

class StudyFraction {
  StudyFraction(this.numerator, this.denominator) {
    if (denominator < 1 ||
        denominator > 144 ||
        numerator < 0 ||
        numerator > 288) {
      throw const FormatException('Fraction is outside worksheet bounds.');
    }
  }
  final int numerator, denominator;
  StudyFraction get reduced {
    final g = numerator.gcd(denominator);
    return StudyFraction(numerator ~/ g, denominator ~/ g);
  }

  String get text => '$numerator/$denominator';
}

class FractionStudy {
  FractionStudy({required this.operation, required this.a, this.b}) {
    for (final f in [a, if (b != null) b!]) {
      if (f.denominator > 12 || f.numerator > f.denominator) {
        throw const FormatException(
          'Choose 0 to 12 equal parts, with numerator no greater than the denominator. Denominator must be 1–12.',
        );
      }
    }
    if ((operation == FractionOperation.show) != (b == null)) {
      throw const FormatException(
        'Choose one fraction to show or two fractions to compare, add or subtract.',
      );
    }
    if (operation == FractionOperation.subtract && comparison < 0) {
      throw const FormatException(
        'This worksheet does not model negative differences.',
      );
    }
  }
  final FractionOperation operation;
  final StudyFraction a;
  final StudyFraction? b;
  int get commonDenominator => b == null
      ? a.denominator
      : a.denominator * b!.denominator ~/ a.denominator.gcd(b!.denominator);
  int get commonA => a.numerator * (commonDenominator ~/ a.denominator);
  int? get commonB =>
      b == null ? null : b!.numerator * (commonDenominator ~/ b!.denominator);
  int get comparison => commonA.compareTo(commonB ?? 0);
  StudyFraction? get result => switch (operation) {
    FractionOperation.show => a,
    FractionOperation.compare => null,
    FractionOperation.add => StudyFraction(
      commonA + commonB!,
      commonDenominator,
    ),
    FractionOperation.subtract => StudyFraction(
      commonA - commonB!,
      commonDenominator,
    ),
  };
  String get equation => switch (operation) {
    FractionOperation.show => a.text,
    FractionOperation.compare =>
      '${a.text} ${comparison < 0
          ? '<'
          : comparison > 0
          ? '>'
          : '='} ${b!.text}',
    FractionOperation.add => '${a.text} + ${b!.text} = ${result!.reduced.text}',
    FractionOperation.subtract =>
      '${a.text} − ${b!.text} = ${result!.reduced.text}',
  };
  static const showExample = 'Fraction: 3/8';
  static const compareExample = 'Fraction: compare 2/3 and 3/4';
  static const addExample = 'Fraction: 1/3 + 1/4';
  static const subtractExample = 'Fraction: 5/6 − 1/3';
  static final _prefix = RegExp(r'^\s*fractions?\s*:', caseSensitive: false);
  static const _pair = r'(\d{1,3})\s*/\s*(\d{1,3})';
  static final _binary = RegExp('^\\s*$_pair\\s*([+−-])\\s*$_pair\\s*\$');
  static bool looksLikeRequest(String text) {
    final normalized = normalizeBanglaNumerals(text);
    return _prefix.hasMatch(normalized) ||
        _binary.hasMatch(normalized) ||
        RegExp('^$_pair\$').hasMatch(normalized.trim());
  }

  factory FractionStudy.parse(String source) {
    if (source.length > 128 || !looksLikeRequest(source)) {
      throw const FormatException('Use Fraction: 3/8 or Fraction: 1/3 + 1/4.');
    }
    final text = normalizeBanglaNumerals(source)
        .replaceFirst(_prefix, '')
        .trim();
    StudyFraction read(RegExpMatch m, int i) =>
        StudyFraction(int.parse(m[i]!), int.parse(m[i + 1]!));
    final single = RegExp('^$_pair\$').firstMatch(text);
    if (single != null)
      return FractionStudy(
        operation: FractionOperation.show,
        a: read(single, 1),
      );
    final compare = RegExp(
      '^compare\\s+$_pair\\s+and\\s+$_pair\$',
      caseSensitive: false,
    ).firstMatch(text);
    if (compare != null)
      return FractionStudy(
        operation: FractionOperation.compare,
        a: read(compare, 1),
        b: read(compare, 3),
      );
    final pair = _binary.firstMatch(text);
    if (pair != null)
      return FractionStudy(
        operation: pair[3] == '+'
            ? FractionOperation.add
            : FractionOperation.subtract,
        a: read(pair, 1),
        b: read(pair, 4),
      );
    throw const FormatException(
      'Use one fraction, compare two fractions, or join two fractions with + or −.',
    );
  }
}
