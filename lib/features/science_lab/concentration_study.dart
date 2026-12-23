import 'chemical_composition.dart';

enum AmountUnit { grams, moles }

enum SolutionVolumeUnit { litres, millilitres }

/// Ideal concentration arithmetic for a specified solute amount and total
/// solution volumes. No solubility, activity, reaction or lab procedure model.
class ConcentrationStudy {
  const ConcentrationStudy(this.composition);
  final ChemicalComposition composition;

  static final _prefix = RegExp(
    r'^(?:concentration|dilution)\b',
    caseSensitive: false,
  );
  static bool looksLikeRequest(String text) => _prefix.hasMatch(text.trim());

  static ConcentrationStudy parse(String text) {
    if (text.length > 512)
      throw const FormatException('Choose one formula under 512 characters.');
    final match = RegExp(
      r'^(?:concentration|dilution)(?:\s+of\s+|\s*:\s*)(.+)$',
      caseSensitive: false,
    ).firstMatch(text.trim());
    if (match == null)
      throw const FormatException(
        'Use “concentration of NaCl” or “dilution of C6H12O6”.',
      );
    return ConcentrationStudy(ChemicalComposition.parse(match[1]!));
  }

  static double? parseNumber(String raw) {
    final text = raw.trim();
    if (text.length > 32 ||
        !RegExp(r'^[+-]?(?:\d+(?:\.\d*)?|\.\d+)(?:[eE][+-]?\d+)?$')
            .hasMatch(text))
      return null;
    final v = double.tryParse(text);
    if (v == null || !v.isFinite) return null;
    if (v == 0 && RegExp('[1-9]').hasMatch(text.split(RegExp('[eE]')).first))
      return null;
    return v;
  }

  ConcentrationResult calculate({
    required double amount,
    required AmountUnit amountUnit,
    required double initialVolume,
    required SolutionVolumeUnit initialUnit,
    required double finalVolume,
    required SolutionVolumeUnit finalUnit,
  }) {
    if (!amount.isFinite ||
        amount < 0 ||
        amount > 1e6 ||
        (amount != 0 && amount < 1e-9)) {
      throw const FormatException(
        'Use an amount from 0 to 1000000, with a nonzero amount at least 1e-9.',
      );
    }
    double litres(double volume, SolutionVolumeUnit unit) {
      final l = unit == SolutionVolumeUnit.millilitres ? volume / 1000 : volume;
      if (!l.isFinite || l < 1e-6 || l > 1e6) {
        throw const FormatException(
          'Each solution volume must be from 0.000001 to 1000000 L after conversion.',
        );
      }
      return l;
    }

    final before = litres(initialVolume, initialUnit);
    final after = litres(finalVolume, finalUnit);
    if (after < before)
      throw const FormatException(
        'Final solution volume must be at least the initial volume for dilution.',
      );
    final mass = composition.molarMass;
    final moles = amountUnit == AmountUnit.grams ? amount / mass : amount;
    final grams = amountUnit == AmountUnit.grams ? amount : amount * mass;
    return ConcentrationResult._(moles, grams, before, after);
  }
}

class ConcentrationResult {
  const ConcentrationResult._(
    this.moles,
    this.grams,
    this.initialLitres,
    this.finalLitres,
  );
  final double moles, grams, initialLitres, finalLitres;
  double get initialMolarity => moles / initialLitres;
  double get finalMolarity => moles / finalLitres;
  double get initialMassConcentration => grams / initialLitres;
  double get finalMassConcentration => grams / finalLitres;
  double get dilutionFactor => finalLitres / initialLitres;
  double molarityAtFraction(double t) {
    if (!t.isFinite || t < 0 || t > 1)
      throw const FormatException(
        'Choose a position within the plotted interval.',
      );
    return moles / (initialLitres + (finalLitres - initialLitres) * t);
  }
}
