import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/concentration_study.dart';
import 'package:swordnote/features/science_lab/recognized_candidates.dart';

ConcentrationResult compute({
  double n = 1,
  AmountUnit amount = AmountUnit.moles,
  double initial = 1,
  SolutionVolumeUnit initialUnit = SolutionVolumeUnit.litres,
  double finalV = 2,
  SolutionVolumeUnit finalUnit = SolutionVolumeUnit.litres,
}) => ConcentrationStudy.parse('concentration of NaCl').calculate(
  amount: n,
  amountUnit: amount,
  initialVolume: initial,
  initialUnit: initialUnit,
  finalVolume: finalV,
  finalUnit: finalUnit,
);

void main() {
  test('mixed units and measured mass yield conserved theoretical amount', () {
    final study = ConcentrationStudy.parse('concentration of NaCl');
    final result = compute(
      n: study.composition.molarMass,
      amount: AmountUnit.grams,
      initial: 500,
      initialUnit: SolutionVolumeUnit.millilitres,
      finalV: 2,
    );
    expect(result.moles, 1);
    expect(result.initialLitres, .5);
    expect(result.initialMolarity, 2);
    expect(result.finalMolarity, .5);
    expect(result.dilutionFactor, 4);
    expect(result.initialMassConcentration, closeTo(116.88, .01));
    expect(result.finalMassConcentration, closeTo(29.22, .01));
    expect(
      result.initialMolarity * result.initialLitres,
      result.finalMolarity * result.finalLitres,
    );
    expect(result.molarityAtFraction(.5), .8);
  });
  test('zero solute, equal volume and bounded domain remain valid', () {
    final zero = compute(n: 0, finalV: 1);
    expect(zero.initialMolarity, 0);
    expect(zero.finalMolarity, 0);
    expect(zero.dilutionFactor, 1);
    final extreme = compute(n: 1e6, initial: 1e-6, finalV: 1e6);
    expect(extreme.initialMolarity, 1e12);
    expect(extreme.finalMolarity, 1);
    expect(extreme.molarityAtFraction(0), 1e12);
    expect(extreme.molarityAtFraction(1), 1);
    expect(() => extreme.molarityAtFraction(2), throwsFormatException);
  });
  test('reject inverse dilution, nonfinite, invalid volume and unsupported formula', () {
    for (final invalid in [
      () => compute(initial: 0),
      () => compute(initial: -1),
      () => compute(finalV: .5),
      () => compute(n: -1),
      () => compute(n: 1e-10),
      () => compute(n: double.infinity),
      () => compute(initial: 1e-9),
      () => compute(finalV: 1e7),
    ]) {
      expect(invalid, throwsFormatException);
    }
    expect(ConcentrationStudy.parseNumber('1e-400'), isNull);
    expect(ConcentrationStudy.parseNumber('1e400'), isNull);
    expect(ConcentrationStudy.parseNumber('3/4'), isNull);
    expect(ConcentrationStudy.parseNumber('2.5e-3'), .0025);
    expect(
      () => ConcentrationStudy.parse('concentration of Tc'),
      throwsFormatException,
    );
    expect(
      () => ConcentrationStudy.parse('dilution of NaCl 2 M'),
      throwsFormatException,
    );
    expect(
      recognizedCandidates('Notes\ndilution of C6H12O6').single.lineNumber,
      2,
    );
  });
}
