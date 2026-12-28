import 'atomic_weight_reference.dart';

class ElementContribution {
  const ElementContribution(this.symbol, this.count, this.weight);
  final String symbol;
  final int count;
  final AtomicWeight weight;
  double get mass => count * weight.value;
  double get referenceVariation => count * weight.uncertainty;
}

class ChemicalComposition {
  ChemicalComposition._(this.formula, Map<String, int> counts)
    : counts = Map.unmodifiable(counts),
      elements = List.unmodifiable(
        counts.entries.map(
          (e) => ElementContribution(e.key, e.value, atomicWeights[e.key]!),
        ),
      );

  final String formula;
  final Map<String, int> counts;
  final List<ElementContribution> elements;
  int get totalAtoms => counts.values.fold(0, (a, b) => a + b);
  double get molarMass => elements.fold(0.0, (sum, e) => sum + e.mass);
  double get referenceVariation =>
      elements.fold(0.0, (sum, e) => sum + e.referenceVariation);
  double percent(ElementContribution e) => 100 * e.mass / molarMass;

  static const maxQuantity = 1e6;
  static const maxFormulaLength = 128;
  static const maxAtomCount = 10000;
  static final _request = RegExp(
    r'^(?:molar\s+mass|composition)(?:\s+of\s+|\s*:\s*)(.+)$',
    caseSensitive: false,
  );
  static final _prefix = RegExp(
    r'^(?:molar\s+mass|composition)\b',
    caseSensitive: false,
  );
  static bool looksLikeRequest(String text) => _prefix.hasMatch(text.trim());

  static ChemicalComposition parseRequest(String text) {
    if (text.length > 512)
      throw const FormatException(
        'Choose one complete formula request under 512 characters.',
      );
    final match = _request.firstMatch(text.trim());
    if (match == null)
      throw const FormatException(
        'Use “molar mass of H2O” or “composition of Ca(OH)2”.',
      );
    return parse(match[1]!);
  }

  static ChemicalComposition parse(String raw) {
    var formula = raw.trim();
    const sub = '₀₁₂₃₄₅₆₇₈₉';
    for (var i = 0; i < sub.length; i++) {
      formula = formula.replaceAll(sub[i], '$i');
    }
    if (formula.isEmpty ||
        formula.length > maxFormulaLength ||
        !RegExp(r'^[A-Za-z0-9()]+$').hasMatch(formula)) {
      throw const FormatException(
        'Use one case-sensitive formula, up to 128 characters. Charges, hydrates and isotope labels are unsupported.',
      );
    }
    final parser = _CompositionParser(formula);
    final counts = parser.sequence(0);
    if (parser.offset != formula.length)
      throw const FormatException('Unmatched parentheses.');
    return ChemicalComposition._(formula, counts);
  }

  double? gramsToMoles(double grams) =>
      _validQuantity(grams) ? grams / molarMass : null;
  double? molesToGrams(double moles) =>
      _validQuantity(moles) ? moles * molarMass : null;
  static bool _validQuantity(double v) =>
      v.isFinite && v >= 0 && v <= maxQuantity;
}

class _CompositionParser {
  _CompositionParser(this.input);
  final String input;
  int offset = 0;
  static final _symbol = RegExp(r'[A-Z][a-z]?');
  static final _digits = RegExp(r'[0-9]+');

  Map<String, int> sequence(int depth) {
    if (depth > 4)
      throw const FormatException(
        'Use at most four nested parenthesized groups.',
      );
    final counts = <String, int>{};
    var atomTotal = 0;
    void merge(Map<String, int> part, int multiplier) {
      for (final e in part.entries) {
        final add = e.value * multiplier;
        atomTotal += add;
        if (atomTotal > ChemicalComposition.maxAtomCount)
          throw const FormatException(
            'Formula exceeds 10000 atoms per formula unit.',
          );
        counts.update(e.key, (old) => old + add, ifAbsent: () => add);
      }
    }

    while (offset < input.length && input[offset] != ')') {
      if (input[offset] == '(') {
        offset++;
        final group = sequence(depth + 1);
        if (offset >= input.length || input[offset] != ')')
          throw const FormatException('Close every parenthesized group.');
        offset++;
        merge(group, count());
      } else {
        final match = _symbol.matchAsPrefix(input, offset);
        if (match == null)
          throw const FormatException(
            'Use correctly capitalized element symbols and positive subscripts; no leading coefficients.',
          );
        final symbol = match[0]!;
        if (noStandardAtomicWeight.contains(symbol))
          throw FormatException(
            '$symbol has no listed standard atomic weight. Isotope-specific mass is unsupported.',
          );
        if (!atomicWeights.containsKey(symbol))
          throw FormatException(
            'Unknown element symbol $symbol. Check capitalization.',
          );
        offset = match.end;
        merge({symbol: 1}, count());
      }
    }
    if (counts.isEmpty)
      throw const FormatException('Empty formula or parenthesized group.');
    return counts;
  }

  int count() {
    final match = _digits.matchAsPrefix(input, offset);
    if (match == null) return 1;
    final s = match[0]!;
    if (s.length > 3 || s.startsWith('0'))
      throw const FormatException(
        'Use integer subscripts from 1 to 999 without leading zeroes.',
      );
    offset = match.end;
    return int.parse(s);
  }
}
