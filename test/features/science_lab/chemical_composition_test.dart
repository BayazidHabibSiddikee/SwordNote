import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/atomic_weight_reference.dart';
import 'package:swordnote/features/science_lab/chemical_composition.dart';

void main() {
  test('2024 reference coverage and revised weights; no invented values', () {
    expect(atomicWeights.length, 84);
    expect(
      atomicWeights.keys.toSet().intersection(noStandardAtomicWeight),
      isEmpty,
    );
    expect(atomicWeights.length + noStandardAtomicWeight.length, 118);
    expect(atomicWeights['Zr']!.value, 91.222);
    expect(atomicWeights['Gd']!.value, 157.25);
    expect(atomicWeights['Lu']!.value, 174.97);
    for (final weight in atomicWeights.values) {
      expect(weight.value.isFinite && weight.value > 0, true);
      expect(weight.uncertainty.isFinite && weight.uncertainty > 0, true);
    }
  });
  test(
    'real molar mass, counts, contributions, percentage sum and conversion',
    () {
      final water = ChemicalComposition.parseRequest('molar mass of H₂O');
      expect(water.formula, 'H2O');
      expect(water.counts, {'H': 2, 'O': 1});
      expect(water.totalAtoms, 3);
      expect(water.molarMass, closeTo(18.015, 1e-10));
      expect(water.referenceVariation, closeTo(.0014, 1e-10));
      expect(
        water.elements.fold(0.0, (s, e) => s + water.percent(e)),
        closeTo(100, 1e-10),
      );
      expect(water.gramsToMoles(36.03), closeTo(2, 1e-10));
      expect(water.molesToGrams(2), closeTo(36.03, 1e-10));
      expect(water.molesToGrams(0), 0);
      expect(water.gramsToMoles(-1), isNull);
      expect(water.molesToGrams(double.nan), isNull);
      expect(water.gramsToMoles(1e6 + 1), isNull);
      expect(
        ChemicalComposition.parse('CO2').molarMass,
        closeTo(44.009, 1e-10),
      );
      expect(
        ChemicalComposition.parseRequest('Composition of NaCl').molarMass,
        closeTo(58.44, 1e-10),
      );
    },
  );
  test(
    'parentheses, nested grouping, repeat elements and symbol capitalization',
    () {
      final calcium = ChemicalComposition.parse('Ca(OH)2');
      expect(calcium.counts, {'Ca': 1, 'O': 2, 'H': 2});
      expect(calcium.molarMass, closeTo(74.092, 1e-10));
      expect(ChemicalComposition.parse('Al2(SO4)3').counts, {
        'Al': 2,
        'S': 3,
        'O': 12,
      });
      expect(ChemicalComposition.parse('(Ca(OH)2)2').counts, {
        'Ca': 2,
        'O': 4,
        'H': 4,
      });
      expect(ChemicalComposition.parse('CH3COOH').counts, {
        'C': 2,
        'H': 4,
        'O': 2,
      });
      expect(ChemicalComposition.parse('Co').molarMass, 58.933);
      expect(ChemicalComposition.parse('CO').molarMass, closeTo(28.010, 1e-10));
    },
  );
  test(
    'unknown, unavailable weights, ambiguous forms and unbounded input rejected',
    () {
      for (final invalid in [
        '',
        'h2o',
        'Xx2',
        'Tc',
        'Pm',
        '2H2O',
        '235U',
        'U-235',
        'H0',
        'H01',
        'H1000',
        'Ca(OH',
        'Ca)OH(',
        'Ca()2',
        'Ca(OH)0',
        'CuSO4·5H2O',
        'NH4+',
        'Na Cl',
        'H2O(aq)',
        '(((((H)))))',
        '(H999)999',
        'H2O\nNaCl',
        List.filled(129, 'H').join(),
      ]) {
        expect(
          () => ChemicalComposition.parse(invalid),
          throwsFormatException,
          reason: invalid,
        );
      }
      expect(
        () => ChemicalComposition.parseRequest('molar mass of '),
        throwsFormatException,
      );
      expect(ChemicalComposition.looksLikeRequest('H2O'), false);
      expect(ChemicalComposition.looksLikeRequest('Molar mass of H2O'), true);
    },
  );
}
