import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/archive/domain/study_archive.dart';
import 'package:swordnote/features/biology/diffusion_study.dart';
import 'package:swordnote/features/biology/enzyme_study.dart';
import 'package:swordnote/features/canvas/models/study_content.dart';
import 'package:swordnote/features/science_lab/binomial_study.dart';
import 'package:swordnote/features/science_lab/arithmetic_study.dart';
import 'package:swordnote/features/science_lab/fraction_study.dart';
import 'package:swordnote/features/science_lab/numeracy_study.dart';
import 'package:swordnote/features/science_lab/category_counts.dart';
import 'package:swordnote/features/science_lab/geometry_study.dart';
import 'package:swordnote/features/science_lab/chemistry_snapshot.dart';
import 'package:swordnote/features/science_lab/concentration_study.dart';
import 'package:swordnote/features/science_lab/experiment_snapshot.dart';
import 'package:swordnote/features/science_lab/ideal_gas_study.dart';
import 'package:swordnote/features/science_lab/integral_snapshot.dart';
import 'package:swordnote/features/science_lab/kinetics_study.dart';
import 'package:swordnote/features/science_lab/measurement_uncertainty.dart';
import 'package:swordnote/features/science_lab/ph_study.dart';
import 'package:swordnote/features/science_lab/rc_charge_study.dart';
import 'package:swordnote/features/science_lab/saved_study_comparison.dart';
import 'package:swordnote/features/science_lab/saved_study_index.dart';
import 'package:swordnote/features/science_lab/spring_oscillator.dart';
import 'package:swordnote/features/science_lab/study_report.dart';
import 'package:swordnote/features/science_lab/thermal_study.dart';
import 'package:swordnote/features/science_lab/unit_conversion.dart';
import 'package:swordnote/features/science_lab/vector_snapshot.dart';
import 'package:swordnote/features/science_lab/vector_study.dart';
import 'package:swordnote/features/science_lab/wave_superposition.dart';
import 'package:swordnote/features/study/data_analysis/data_csv_import.dart';
import 'package:swordnote/features/study/domain/study_search.dart';

import 'learning_workspace_test.dart' show openHost, makeNote, forceModel;

void main() {
  test('all saved model kinds coexist with reports and preserve evidence through a mixed notebook archive', () async {
    final repo = await openHost();
    await repo.save(makeNote('mixed', 'Polymath notebook', 'alice'));
    await repo.save(makeNote('private', 'Private unrelated notebook', 'bob'));
    final formula = forceModel();
    await repo.saveFormulaPin('mixed', 'alice', formula);
    const vectorSource = 'Vectors (3,4) + (-1,2)';
    await repo.saveVectorPin(
      'mixed',
      'alice',
      VectorSnapshot.capture(
        source: vectorSource,
        model: VectorStudy.parse(vectorSource),
      ),
    );
    await repo.saveChemistryPin(
      'mixed',
      'alice',
      ChemistrySnapshot.composition(
        source: 'Molar mass of H2O',
        amount: 18,
        amountUnit: AmountUnit.grams,
      ),
    );
    await repo.saveChemistryPin(
      'mixed',
      'alice',
      ChemistrySnapshot.dilution(
        source: 'Dilution of NaCl',
        amount: 1,
        amountUnit: AmountUnit.moles,
        initialVolume: 1,
        initialUnit: SolutionVolumeUnit.litres,
        finalVolume: 2,
        finalUnit: SolutionVolumeUnit.litres,
      ),
    );
    final csv = DataCsvImport.parse(
      'Time (s),Distance (m)\n0,0\n1,2\n2,3',
      hasHeader: true,
    );
    final models = [
      ExperimentSnapshot.diffusion(
        source: DiffusionStudy.example,
        study: DiffusionStudy.parse(DiffusionStudy.example),
        step: 4,
      ),
      ExperimentSnapshot.data(
        source: csv.raw,
        pairs: csv.pairs,
        xLabel: csv.xLabel,
        yLabel: csv.yLabel,
        showFit: true,
        csvHeader: true,
      ),
      ExperimentSnapshot.spring(
        source: SpringOscillator.example,
        study: SpringOscillator.parse(SpringOscillator.example),
        phase: .25,
      ),
      ExperimentSnapshot.rc(
        source: RcChargeStudy.example,
        study: RcChargeStudy.parse(RcChargeStudy.example),
        fraction: .25,
      ),
      ExperimentSnapshot.gas(
        source: IdealGasStudy.example,
        study: IdealGasStudy.parse(IdealGasStudy.example),
        axis: GasAxis.volume,
      ),
      ExperimentSnapshot.ph(
        source: PhStudy.example,
        study: PhStudy.parse(PhStudy.example),
      ),
      ExperimentSnapshot.binomial(
        source: BinomialStudy.example,
        study: BinomialStudy.parse(BinomialStudy.example),
      ),
      ExperimentSnapshot.integral(
        study: IntegralStudySnapshot.capture(
          formula: formula,
          start: 5,
          end: 10,
          rectangles: 16,
        ),
      ),
      ExperimentSnapshot.kinetics(
        source: KineticsStudy.example,
        study: KineticsStudy.parse(KineticsStudy.example),
        fraction: .5,
      ),
      ExperimentSnapshot.enzyme(
        source: EnzymeStudy.example,
        study: EnzymeStudy.parse(EnzymeStudy.example),
      ),
      ExperimentSnapshot.thermal(
        source: ThermalStudy.example,
        study: ThermalStudy.parse(ThermalStudy.example),
        fraction: .5,
      ),
      ExperimentSnapshot.waves(
        source: WaveSuperposition.example,
        study: WaveSuperposition.parse(WaveSuperposition.example),
        fraction: .25,
        probe: .125,
      ),
      ExperimentSnapshot.units(
        source: UnitConversion.example,
        study: UnitConversion.parse(UnitConversion.example),
      ),
      ExperimentSnapshot.categoryCounts(
        source: CategoryCounts.fruitExample,
        study: CategoryCounts.parse(CategoryCounts.sportsExample),
      ),
      ExperimentSnapshot.numeracy(
        source: NumeracyStudy.scaleExample,
        study: NumeracyStudy.parse(NumeracyStudy.scaleExample),
      ),
      ExperimentSnapshot.geometry(
        source: GeometryStudy.rectangleExample,
        study: GeometryStudy.parse(GeometryStudy.rectangleExample),
      ),
      ExperimentSnapshot.fractions(
        source: FractionStudy.addExample,
        study: FractionStudy.parse(FractionStudy.addExample),
      ),
      ExperimentSnapshot.arithmetic(
        source: ArithmeticStudy.addExample,
        study: ArithmeticStudy.parse(ArithmeticStudy.addExample),
      ),
      ExperimentSnapshot.uncertainty(
        source: MeasurementUncertainty.example,
        study: MeasurementUncertainty.parse(MeasurementUncertainty.example),
      ),
      ExperimentSnapshot.units(
        source: 'Convert: 36 km/h to m/s',
        study: UnitConversion.parse('Convert: 36 km/h to m/s'),
      ),
    ];
    for (final model in models) {
      await repo.saveExperimentPin('mixed', 'alice', model);
    }
    final pins = await repo.listFormulaPins('mixed', 'alice');
    expect(pins, hasLength(24));
    expect(await repo.listFormulaPins('mixed', 'bob'), isEmpty);
    final entries = pins.map(SavedStudyEntry.fromPin).toList();
    expect(entries.every((e) => e.available), true);
    expect(
      entries.map((e) => e.subject).toSet(),
      SavedStudySubject.values
          .where((s) => s != SavedStudySubject.unavailable)
          .toSet(),
    );
    final reports = <StudySection>[];
    for (final entry in entries) {
      final report = StudyReport.fromEntry(entry)!
          .section('Evidence reviewed.');
      if (entry.experiment?.isUnits == true ||
          entry.experiment?.isArithmetic == true ||
          entry.experiment?.isFractions == true ||
          entry.experiment?.isNumeracy == true)
        continue;
      reports.add(report);
      await repo.appendStudySection('mixed', 'alice', report);
    }
    final conversions =
        entries.where((e) => e.experiment?.isUnits ?? false).toList()..sort(
          (a, b) => a.experiment!.units!.canonical.compareTo(
            b.experiment!.units!.canonical,
          ),
        );
    final comparison = SavedStudyComparison.compare(
      conversions.first,
      conversions.last,
    );
    expect(comparison.comparable, true);
    expect(comparison.rows.single.delta, 10);
    final comparisonReport = StudyReport.fromComparison(comparison)
        .section('Same units after normalization.');
    reports.add(comparisonReport);
    await repo.appendStudySection('mixed', 'alice', comparisonReport);
    expect(reports.length, StudyContent.maxSections);
    await expectLater(
      repo.appendStudySection(
        'mixed',
        'alice',
        const StudySection(title: 'Overflow', text: 'Do not replace anything.'),
      ),
      throwsFormatException,
    );
    final original = await repo.getById('mixed', ownerId: 'alice');
    expect(
      original!.studyContent.sections.map((s) => s.text),
      reports.map((s) => s.text),
    );
    final archive = await repo.archive.capture('alice');
    expect(archive.counts['note_formula_pins'], 24);
    expect(archive.counts['canvas_notes'], 1);
    // One corrupt model must reject the archive as a whole, not silently omit a study.
    final corrupt = jsonDecode(utf8.decode(archive.bytes));
    final bad = (corrupt['tables']['note_formula_pins'] as List).firstWhere(
      (r) => jsonDecode(r['payload'])['worksheet'] == 'uncertainty',
    );
    bad['payload'] = jsonEncode({...jsonDecode(bad['payload']), 'rho': '2.0'});
    expect(
      () => StudyArchive.parse(utf8.encode(jsonEncode(corrupt))),
      throwsFormatException,
    );
    await repo.archive.restore(StudyArchive.parse(archive.bytes), 'bob');
    final notes = await repo.listNotesForUser('bob');
    expect(notes.map((n) => n.title).toSet(), {
      'Private unrelated notebook',
      'Polymath notebook',
    });
    final restored = notes.singleWhere((n) => n.title == 'Polymath notebook');
    expect(restored.id, isNot('mixed'));
    expect(restored.strokes.single.points.single.x, 15);
    expect(
      restored.studyContent.sections.map((s) => s.text),
      reports.map((s) => s.text),
    );
    final restoredPins = await repo.listFormulaPins(restored.id, 'bob');
    expect(
      restoredPins.map((p) => p.payload).toSet(),
      pins.map((p) => p.payload).toSet(),
    );
    expect(
      restoredPins.every((p) => SavedStudyEntry.fromPin(p).available),
      true,
    );
    expect(await repo.listFormulaPins(restored.id, 'alice'), isEmpty);
    expect(await repo.listFormulaPins('private', 'bob'), isEmpty);
    final search = await StudySearch(repo).run(
      'measurement uncertainty study',
      'bob',
      current: () => true,
      kind: StudyMatchKind.visual,
    );
    expect(search!.matches.single.noteId, restored.id);
    final found = restoredPins
        .map(SavedStudyEntry.fromPin)
        .where((p) => p.experiment?.isWaves ?? false)
        .single;
    expect(
      StudyReport.fromEntry(found)!.evidence,
      contains('Complete cancellation'),
    );
  });
}
