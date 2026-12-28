import 'dart:convert';

import 'atomic_weight_reference.dart';
import 'chemical_composition.dart';
import 'concentration_study.dart';
import 'written_chemistry_problem.dart';

/// Versioned user inputs, not a stored result or executable model. The
/// reference edition and canonical formula must still match on reopen.
class ChemistrySnapshot {
  ChemistrySnapshot._({
    required this.source,
    required this.composition,
    required this.amount,
    required this.amountUnit,
    this.initialVolume,
    this.initialUnit,
    this.finalVolume,
    this.finalUnit,
  });

  static const schemaVersion = 1;
  static const maxPayloadLength = 4096;
  final String source;
  final ChemicalComposition composition;
  final double amount;
  final AmountUnit amountUnit;
  final double? initialVolume, finalVolume;
  final SolutionVolumeUnit? initialUnit, finalUnit;
  bool get isDilution => initialVolume != null;

  static ChemicalComposition _compositionForSource(
    String source, {
    required bool dilution,
  }) {
    final written = WrittenChemistryProblem.tryParse(source);
    if (written != null && written.isConcentration == dilution) {
      return written.composition;
    }
    return dilution
        ? ConcentrationStudy.parse(source).composition
        : ChemicalComposition.parseRequest(source);
  }

  factory ChemistrySnapshot.composition({
    required String source,
    required double amount,
    required AmountUnit amountUnit,
  }) => ChemistrySnapshot.decode(
    ChemistrySnapshot._(
      source: source,
      composition: _compositionForSource(source, dilution: false),
      amount: amount,
      amountUnit: amountUnit,
    ).encode(),
  );

  factory ChemistrySnapshot.dilution({
    required String source,
    required double amount,
    required AmountUnit amountUnit,
    required double initialVolume,
    required SolutionVolumeUnit initialUnit,
    required double finalVolume,
    required SolutionVolumeUnit finalUnit,
  }) => ChemistrySnapshot.decode(
    ChemistrySnapshot._(
      source: source,
      composition: _compositionForSource(source, dilution: true),
      amount: amount,
      amountUnit: amountUnit,
      initialVolume: initialVolume,
      initialUnit: initialUnit,
      finalVolume: finalVolume,
      finalUnit: finalUnit,
    ).encode(),
  );

  double? get convertedAmount => amountUnit == AmountUnit.grams
      ? composition.gramsToMoles(amount)
      : composition.molesToGrams(amount);

  ConcentrationResult? get concentration => !isDilution
      ? null
      : ConcentrationStudy(composition).calculate(
          amount: amount,
          amountUnit: amountUnit,
          initialVolume: initialVolume!,
          initialUnit: initialUnit!,
          finalVolume: finalVolume!,
          finalUnit: finalUnit!,
        );

  String encode() => jsonEncode({
    'version': schemaVersion,
    'kind': 'chemistry',
    'worksheet': isDilution ? 'dilution' : 'composition',
    'source': source,
    'formula': composition.formula,
    'reference': atomicWeightEdition,
    'amount': amount.toString(),
    'amountUnit': amountUnit.name,
    if (isDilution) ...{
      'initialVolume': initialVolume.toString(),
      'initialUnit': initialUnit!.name,
      'finalVolume': finalVolume.toString(),
      'finalUnit': finalUnit!.name,
    },
  });

  static ChemistrySnapshot decode(String payload) {
    Never invalid() => throw const FormatException(
      'Unsupported or invalid saved chemistry study.',
    );
    if (payload.length > maxPayloadLength) invalid();
    final data = jsonDecode(payload);
    if (data is! Map<String, dynamic> ||
        data['version'] is! int ||
        data['version'] != schemaVersion ||
        data['kind'] != 'chemistry' ||
        data['reference'] != atomicWeightEdition)
      invalid();
    final worksheet = data['worksheet'];
    if (worksheet != 'composition' && worksheet != 'dilution') invalid();
    final dilution = worksheet == 'dilution';
    final expected = {
      'version',
      'kind',
      'worksheet',
      'source',
      'formula',
      'reference',
      'amount',
      'amountUnit',
      if (dilution) ...{
        'initialVolume',
        'initialUnit',
        'finalVolume',
        'finalUnit',
      },
    };
    if (data.keys.toSet().length != expected.length ||
        !data.keys.every(expected.contains))
      invalid();
    final source = data['source'];
    if (source is! String || source.length > 512) invalid();
    final composition = _compositionForSource(source, dilution: dilution);
    if (data['formula'] != composition.formula) invalid();

    double number(String key) {
      final raw = data[key];
      if (raw is! String || raw.length > 32) invalid();
      final n = ConcentrationStudy.parseNumber(raw);
      if (n == null || n.toString() != raw) invalid();
      return n;
    }

    T enumValue<T extends Enum>(String key, List<T> values) {
      final value = values.where((v) => v.name == data[key]).firstOrNull;
      return value ?? invalid();
    }

    final amount = number('amount');
    final amountUnit = enumValue('amountUnit', AmountUnit.values);
    final snapshot = ChemistrySnapshot._(
      source: source,
      composition: composition,
      amount: amount,
      amountUnit: amountUnit,
      initialVolume: dilution ? number('initialVolume') : null,
      initialUnit: dilution
          ? enumValue('initialUnit', SolutionVolumeUnit.values)
          : null,
      finalVolume: dilution ? number('finalVolume') : null,
      finalUnit: dilution
          ? enumValue('finalUnit', SolutionVolumeUnit.values)
          : null,
    );
    if (dilution) {
      snapshot.concentration; // Revalidate all unit conversions and domain.
    } else {
      final result = snapshot.convertedAmount;
      if (result == null || !result.isFinite || (amount != 0 && result == 0))
        invalid();
    }
    return snapshot;
  }
}
