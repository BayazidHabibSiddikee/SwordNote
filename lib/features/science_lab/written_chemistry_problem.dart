import 'bangla_numerals.dart';
import 'chemical_composition.dart';
import 'concentration_study.dart';

enum WrittenChemistryIntent { moles, mass, molarity, dilution }

/// Bounded English textbook calculations, not chemical identification or an
/// experimental procedure. Formula case and explicit quantity units survive.
class WrittenChemistryProblem {
  const WrittenChemistryProblem._({
    required this.source,
    required this.intent,
    required this.composition,
    required this.amount,
    required this.amountUnit,
    this.initialVolume,
    this.initialUnit,
    this.finalVolume,
    this.finalUnit,
  });

  final String source;
  final WrittenChemistryIntent intent;
  final ChemicalComposition composition;
  final double amount;
  final AmountUnit amountUnit;
  final double? initialVolume, finalVolume;
  final SolutionVolumeUnit? initialUnit, finalUnit;
  bool get isConcentration => initialVolume != null;

  String get title => switch (intent) {
    WrittenChemistryIntent.moles => 'Amount of substance: n = m / M',
    WrittenChemistryIntent.mass => 'Mass: m = n × M',
    WrittenChemistryIntent.molarity => 'Molarity: c = n / V',
    WrittenChemistryIntent.dilution =>
      'Final molarity: conserved n / final total V',
  };

  static String volumeLabel(SolutionVolumeUnit unit) =>
      unit == SolutionVolumeUnit.litres ? 'L' : 'mL';

  String get request {
    final input =
        '${composition.formula} · $amount ${amountUnit == AmountUnit.grams ? 'g' : 'mol'}';
    if (!isConcentration) return input;
    if (intent == WrittenChemistryIntent.molarity) {
      return '$input · total solution volume $initialVolume ${volumeLabel(initialUnit!)} (one point, no dilution)';
    }
    return '$input · initial total solution volume $initialVolume ${volumeLabel(initialUnit!)} · final total solution volume $finalVolume ${volumeLabel(finalUnit!)}';
  }

  static const _n = r'([0-9০-৯]{1,6}(?:\.[0-9০-৯]{1,6})?)';
  static const _formula = r'([A-Za-z0-9()₀-₉]{1,128})';
  static const _unit = r'(g|mol)';
  static const _volume = r'(L|mL)';

  // Restrict the new solution-question lane to ordinary school solutes.
  // Formula-unit mass conversion is purely theoretical for supported formulas.
  static const _schoolSolutes = {
    'NaCl',
    'KCl',
    'C6H12O6',
    'C12H22O11',
    'NaHCO3',
  };

  static WrittenChemistryProblem? tryParse(String source) {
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

    // Bangla digits are normalized for numeric amounts, not formula strings.
    double quantity(String raw) =>
        ConcentrationStudy.parseNumber(normalizeBanglaNumerals(raw)) ??
        (throw const FormatException('Invalid quantity.'));

    AmountUnit amountUnit(String raw) =>
        raw == 'g' ? AmountUnit.grams : AmountUnit.moles;
    SolutionVolumeUnit volumeUnit(String raw) =>
        raw == 'L' ? SolutionVolumeUnit.litres : SolutionVolumeUnit.millilitres;

    WrittenChemistryProblem? conversion(
      WrittenChemistryIntent intent,
      String rawAmount,
      String formula,
      AmountUnit unit,
    ) {
      final c = ChemicalComposition.parse(formula);
      final a = quantity(rawAmount);
      final result = unit == AmountUnit.grams
          ? c.gramsToMoles(a)
          : c.molesToGrams(a);
      if (result == null || !result.isFinite || (a != 0 && result == 0))
        return null;
      return WrittenChemistryProblem._(
        source: source,
        intent: intent,
        composition: c,
        amount: a,
        amountUnit: unit,
      );
    }

    WrittenChemistryProblem? solution(
      WrittenChemistryIntent intent,
      String formula,
      String rawAmount,
      String rawUnit,
      String rawInitial,
      String rawInitialUnit,
      String rawFinal,
      String rawFinalUnit,
    ) {
      final c = ChemicalComposition.parse(formula);
      if (!_schoolSolutes.contains(c.formula)) return null;
      final a = quantity(rawAmount),
          initial = quantity(rawInitial),
          finalV = quantity(rawFinal);
      final au = amountUnit(rawUnit),
          iu = volumeUnit(rawInitialUnit),
          fu = volumeUnit(rawFinalUnit);
      final result = ConcentrationStudy(c).calculate(
        amount: a,
        amountUnit: au,
        initialVolume: initial,
        initialUnit: iu,
        finalVolume: finalV,
        finalUnit: fu,
      );
      if (intent == WrittenChemistryIntent.dilution &&
          result.finalLitres <= result.initialLitres)
        return null;
      return WrittenChemistryProblem._(
        source: source,
        intent: intent,
        composition: c,
        amount: a,
        amountUnit: au,
        initialVolume: initial,
        initialUnit: iu,
        finalVolume: finalV,
        finalUnit: fu,
      );
    }

    try {
      if (match('[Hh]ow many moles are in $_n g of $_formula') case final m?) {
        return conversion(
          WrittenChemistryIntent.moles,
          m[1]!,
          m[2]!,
          AmountUnit.grams,
        );
      }
      if (match('[Cc]alculate the mass in grams of $_n mol of $_formula')
          case final m?) {
        return conversion(
          WrittenChemistryIntent.mass,
          m[1]!,
          m[2]!,
          AmountUnit.moles,
        );
      }
      if (match(
            '[Cc]alculate the molarity of $_n $_unit of $_formula in $_n $_volume of total solution',
          )
          case final m?) {
        return solution(
          WrittenChemistryIntent.molarity,
          m[3]!,
          m[1]!,
          m[2]!,
          m[4]!,
          m[5]!,
          m[4]!,
          m[5]!,
        );
      }
      if (match(
            '[Aa] solution contains $_n $_unit of $_formula in $_n $_volume of total solution\\. [Ww]hat is its molarity',
          )
          case final m?) {
        return solution(
          WrittenChemistryIntent.molarity,
          m[3]!,
          m[1]!,
          m[2]!,
          m[4]!,
          m[5]!,
          m[4]!,
          m[5]!,
        );
      }
      if (match(
            '[Ww]hat is the final molarity when $_n $_unit of $_formula in $_n $_volume of total solution is diluted to $_n $_volume of total solution',
          )
          case final m?) {
        return solution(
          WrittenChemistryIntent.dilution,
          m[3]!,
          m[1]!,
          m[2]!,
          m[4]!,
          m[5]!,
          m[6]!,
          m[7]!,
        );
      }
    } on FormatException {
      return null;
    }
    return null;
  }
}
