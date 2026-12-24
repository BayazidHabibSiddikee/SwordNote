import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/biology/diffusion_study.dart';
import 'package:swordnote/features/biology/enzyme_study.dart';
import 'package:swordnote/features/science_lab/binomial_study.dart';
import 'package:swordnote/features/science_lab/chemistry_snapshot.dart';
import 'package:swordnote/features/science_lab/concentration_study.dart';
import 'package:swordnote/features/science_lab/experiment_snapshot.dart';
import 'package:swordnote/features/science_lab/formula_engine.dart';
import 'package:swordnote/features/science_lab/formula_snapshot.dart';
import 'package:swordnote/features/science_lab/ideal_gas_study.dart';
import 'package:swordnote/features/science_lab/integral_snapshot.dart';
import 'package:swordnote/features/science_lab/kinetics_study.dart';
import 'package:swordnote/features/science_lab/ph_study.dart';
import 'package:swordnote/features/science_lab/rc_charge_study.dart';
import 'package:swordnote/features/science_lab/spring_oscillator.dart';
import 'package:swordnote/features/science_lab/vector_snapshot.dart';
import 'package:swordnote/features/science_lab/vector_study.dart';
import 'package:swordnote/features/science_lab/saved_study_index.dart';
import 'package:swordnote/features/science_lab/saved_study_comparison.dart';
import 'package:swordnote/features/science_lab/visual_study_library_screen.dart';
import 'package:swordnote/features/study/data_analysis/data_study.dart';

import 'chemical_composition_screen_test.dart' show reveal;

SavedStudyEntry entry(String id, String payload) => SavedStudyEntry.fromPin(
  SavedFormulaPin(id: id, payload: payload, createdAt: DateTime.utc(2026)),
);
FormulaSnapshot formula(
  String text,
  Map<String, double> values,
  String axis, {
  double? min,
  double? max,
}) {
  final model = FormulaParser().parse(text).model!,
      v = model.variables.firstWhere((v) => v.symbol == axis);
  return FormulaSnapshot.capture(
    source: text,
    model: model,
    values: values,
    axis: axis,
    domainMin: min ?? v.min,
    domainMax: max ?? v.max,
  );
}

SavedStudyEntry weight(String id, double mass) =>
    entry(id, formula('F=mg', {'m': mass, 'g': 8}, 'm').encode());
SavedStudyEntry enzyme(String id, double substrate) => entry(
  id,
  ExperimentSnapshot.enzyme(
    source: EnzymeStudy.example,
    study: EnzymeStudy(substrate: substrate, km: 2, vmax: 8, range: 20),
  ).encode(),
);
StudyComparisonRow row(SavedStudyComparison c, String key) =>
    c.rows.singleWhere((r) => r.a.key == key);

ExperimentSnapshot kinetics(KineticsOrder order) => ExperimentSnapshot.kinetics(
  source: KineticsStudy.example,
  study: KineticsStudy(
    order: order,
    initialConcentration: 2,
    rateConstant: .25,
    duration: 8,
  ),
  fraction: .25,
);

void main() {
  test('identical canonical formula compares precise inputs and output, reversing swaps sign', () {
    final first = weight('a', 5), second = weight('b', 7.125);
    final c = SavedStudyComparison.compare(first, second);
    expect(c.comparable, true);
    expect(row(c, 'input:m').delta, 2.125);
    expect(row(c, 'result').a.value, 40);
    expect(row(c, 'result').b.value, 57);
    expect(row(c, 'result').delta, 17);
    expect(row(c, 'result').a.unit, 'N');
    expect(
      row(SavedStudyComparison.compare(second, first), 'result').delta,
      -17,
    );
    final alias = entry(
      'alias',
      formula('F = m*g', {'m': 7.125, 'g': 8}, 'm').encode(),
    );
    expect(SavedStudyComparison.compare(first, alias).comparable, true);
  });
  test('same unit is not enough, different reaction order and duplicate or unavailable pins reject numeric comparison', () {
    final accel = entry(
      'accel',
      formula('F=ma', {'m': 5, 'a': 2}, 'm').encode(),
    );
    expect(
      SavedStudyComparison.compare(weight('weight', 5), accel).comparable,
      false,
    );
    final zero = entry('zero', kinetics(KineticsOrder.zero).encode()),
        first = entry('first', kinetics(KineticsOrder.first).encode());
    expect(SavedStudyComparison.compare(zero, first).rows, isEmpty);
    final invalid = entry('bad', '{}');
    expect(
      () => SavedStudyComparison.compare(zero, invalid),
      throwsFormatException,
    );
    expect(
      () => SavedStudyComparison.compare(zero, zero),
      throwsFormatException,
    );
    final data = ExperimentSnapshot.data(
      source: DataStudy.example,
      pairs: DataStudy.example,
      xLabel: '',
      yLabel: '',
      showFit: true,
    );
    expect(
      SavedStudyComparison.compare(
        entry('d1', data.encode()),
        entry('d2', data.encode()),
      ).comparable,
      false,
    );
  });
  test('undefined values stay unavailable, enzyme and integral changes use actual saved state', () {
    final a = entry('a', formula('y=1/x', {'x': 0}, 'x').encode()),
        b = entry('b', formula('y=1/x', {'x': 2}, 'x').encode());
    final c = SavedStudyComparison.compare(a, b);
    expect(row(c, 'result').a.value, isNull);
    expect(row(c, 'result').b.value, .5);
    expect(row(c, 'result').delta, isNull);
    final e = SavedStudyComparison.compare(enzyme('e1', 2), enzyme('e2', 6));
    expect(row(e, 'rate').a.value, 4);
    expect(row(e, 'rate').b.value, 6);
    expect(row(e, 'rate').delta, 2);
    final f = formula('y=x^2', {'x': 1}, 'x');
    SavedStudyEntry integ(String id, double start, double end) => entry(
      id,
      ExperimentSnapshot.integral(
        study: IntegralStudySnapshot.capture(
          formula: f,
          start: start,
          end: end,
          rectangles: 16,
        ),
      ).encode(),
    );
    final i = SavedStudyComparison.compare(
      integ('i1', -1, 1),
      integ('i2', 1, -1),
    );
    expect(row(i, 'signed').delta, closeTo(-4 / 3, 1e-9));
    expect(row(i, 'area').delta, 0);
  });

  test(
    'all other supported worksheets provide structured compatible metrics',
    () {
      final studies = [
        ExperimentSnapshot.diffusion(
          source: DiffusionStudy.example,
          study: DiffusionStudy(left: 80, right: 20, exchange: .1),
          step: 3,
        ),
        ExperimentSnapshot.spring(
          source: SpringOscillator.example,
          study: SpringOscillator(mass: 8, stiffness: 8, amplitude: .5),
          phase: .25,
        ),
        ExperimentSnapshot.rc(
          source: RcChargeStudy.example,
          study: RcChargeStudy(
            voltage: 5,
            resistance: 1000,
            capacitanceUf: 1000,
          ),
          fraction: .2,
        ),
        ExperimentSnapshot.gas(
          source: IdealGasStudy.example,
          study: IdealGasStudy(amount: 1, temperature: 300, volume: 24),
          axis: GasAxis.volume,
        ),
        ExperimentSnapshot.ph(
          source: PhStudy.example,
          study: PhStudy(kind: PhKind.acid, concentration: .001, dilution: 10),
        ),
        ExperimentSnapshot.binomial(
          source: BinomialStudy.example,
          study: BinomialStudy(trials: 10, probability: .5, lower: 2, upper: 5),
        ),
        kinetics(KineticsOrder.second),
        ExperimentSnapshot.data(
          source: DataStudy.example,
          pairs: DataStudy.example,
          xLabel: 'Time',
          yLabel: 'Distance',
          showFit: true,
        ),
      ];
      for (final s in studies) {
        final c = SavedStudyComparison.compare(
          entry('a', s.encode()),
          entry('b', s.encode()),
        );
        expect(c.comparable, true, reason: s.source);
        expect(c.rows.any((r) => r.a.output), true);
        expect(c.rows.every((r) => r.delta == 0 || r.delta == null), true);
      }
      final v1 = VectorSnapshot.capture(
        source: 'Vectors (3, 4) + (-1, 2)',
        model: VectorStudy(StudyVector(0, 0), StudyVector(1, 2)),
      );
      final v2 = VectorSnapshot.capture(
        source: 'Vectors (3, 4) + (-1, 2)',
        model: VectorStudy(StudyVector(1, 0), StudyVector(1, 2)),
      );
      final vc = SavedStudyComparison.compare(
        entry('a', v1.encode()),
        entry('b', v2.encode()),
      );
      expect(row(vc, 'angle').delta, isNull);
      expect(row(vc, 'sumx').delta, 1);
      final composition = ChemistrySnapshot.composition(
        source: 'Molar mass of H2O',
        amount: 18,
        amountUnit: AmountUnit.grams,
      );
      final same = ChemistrySnapshot.composition(
        source: 'Molar mass of H2O',
        amount: 1,
        amountUnit: AmountUnit.moles,
      );
      final c = SavedStudyComparison.compare(
        entry('a', composition.encode()),
        entry('b', same.encode()),
      );
      expect(c.comparable, true);
      expect(row(c, 'amountMol').a.unit, 'mol');
      final dilution = ChemistrySnapshot.dilution(
        source: 'Dilution of NaCl',
        amount: 1,
        amountUnit: AmountUnit.moles,
        initialVolume: 1,
        initialUnit: SolutionVolumeUnit.litres,
        finalVolume: 2,
        finalUnit: SolutionVolumeUnit.litres,
      );
      expect(
        SavedStudyComparison.compare(
          entry('d1', dilution.encode()),
          entry('d2', dilution.encode()),
        ).comparable,
        true,
      );
    },
  );

  testWidgets(
    'compact library selects two studies through search, swaps numeric delta and refuses incompatible comparison',
    (t) async {
      t.view.physicalSize = const Size(360, 760);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final entries = [
        weight('weight-a', 5),
        weight('weight-b', 7.125),
        enzyme('enzyme', 2),
        entry('bad', '{}'),
      ];
      var writes = 0;
      await t.pumpWidget(
        MaterialApp(
          home: VisualStudyLibraryScreen(
            noteTitle: 'Mixed study',
            load: () async => entries.map((e) => e.pin).toList(),
            save: (_) async {
              writes++;
            },
            remove: (_) async {
              writes++;
            },
          ),
        ),
      );
      await t.pumpAndSettle();
      Future<void> tap(Finder f) async {
        await reveal(t, f);
        await t.tap(f);
        await t.pumpAndSettle();
      }

      await tap(find.byKey(const ValueKey('compare-saved-studies')));
      await tap(find.byKey(const ValueKey('compare-select-A')));
      expect(find.byKey(const ValueKey('compare-choice-bad')), findsNothing);
      final search = find.byKey(const ValueKey('compare-search'));
      await t.enterText(search, '5.0 kg');
      t.testTextInput.hide();
      await t.pumpAndSettle();
      await tap(find.byKey(const ValueKey('compare-choice-weight-a')));
      await tap(find.byKey(const ValueKey('compare-select-B')));
      expect(
        find.byKey(const ValueKey('compare-choice-weight-a')),
        findsNothing,
      );
      await tap(find.byKey(const ValueKey('compare-choice-weight-b')));
      final delta = find.byKey(const ValueKey('comparison-delta-result'));
      await reveal(t, delta);
      expect(t.widget<Text>(delta).data, 'B − A: 17.0 N');
      await tap(find.byKey(const ValueKey('compare-swap')));
      expect(t.widget<Text>(delta).data, 'B − A: -17.0 N');
      await tap(find.byKey(const ValueKey('compare-select-B')));
      await tap(find.byKey(const ValueKey('compare-choice-enzyme')));
      expect(find.textContaining('No numeric difference:'), findsOneWidget);
      expect(delta, findsNothing);
      await tap(find.byKey(const ValueKey('comparison-evidence-B')));
      expect(
        find.textContaining('Computed initial rate: 4.0 mM/s'),
        findsOneWidget,
      );
      await t.pageBack();
      await t.pumpAndSettle();
      expect(find.text('4 of 4 saved studies'), findsOneWidget);
      expect(writes, 0);
      expect(t.takeException(), isNull);
    },
  );
}
