import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:swordnote/features/science_lab/dc_circuit_study.dart';
import 'package:swordnote/features/science_lab/chemical_composition.dart';
import 'package:swordnote/features/science_lab/text_visualization_screen.dart';
import 'package:swordnote/features/science_lab/formula_visualization_screen.dart';
import 'package:swordnote/features/science_lab/ph_study.dart';
import 'package:swordnote/features/science_lab/rc_charge_study.dart';
import 'package:swordnote/features/science_lab/spring_oscillator.dart';
import 'package:swordnote/features/study/examples/curriculum_examples.dart';
import 'package:swordnote/features/study/examples/curriculum_examples_screen.dart';
import 'package:swordnote/features/study/examples/curriculum_practice_progress.dart';
import 'package:swordnote/features/study/examples/curriculum_practice_screen.dart';
import 'package:swordnote/features/biology/mark_recapture_study.dart';
import 'package:swordnote/features/biology/punnett_square_study.dart';
import 'package:swordnote/features/biology/transcription_study.dart';
import 'package:swordnote/features/biology/mitosis_study.dart';
import 'package:swordnote/features/biology/selection_study.dart';
import 'package:swordnote/features/chemistry/titration_study.dart';
import 'package:swordnote/features/chemistry/limiting_reactant_study.dart';
import 'package:swordnote/features/chemistry/limiting_reactant_study_screen.dart';
import 'package:swordnote/features/chemistry/moles_study.dart';
import 'package:swordnote/features/chemistry/moles_study_screen.dart';
import 'package:swordnote/features/chemistry/particle_count_study.dart';

import '../../science_lab/chemical_composition_screen_test.dart' show reveal;

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('mark-recapture model parses and validates its catch counts', () {
    final study = MarkRecaptureStudy.parse(
      'Mark-recapture: marked=40, caught=50, recaptured=10',
    );
    expect(study.populationEstimate, 200);
    expect(study.markedFractionInSecondCatch, .2);
    expect(
      () => MarkRecaptureStudy(
        marked: 8,
        caught: 6,
        recaptured: 7,
      ),
      throwsFormatException,
    );
    expect(
      () => MarkRecaptureStudy.parse(
        'Mark-recapture: marked=4, caught=50, recaptured=2',
      ),
      throwsFormatException,
    );
  });

  test('limiting-reactant model calculates product and leftovers', () {
    final study = LimitingReactantStudy.parse(LimitingReactantStudy.example);
    expect(study.limitingReactant, 'Oxygen (O₂)');
    expect(study.water, 4);
    expect(study.hydrogenLeft, 1);
    expect(study.oxygenLeft, 0);
    expect(
      () => LimitingReactantStudy(hydrogen: 101, oxygen: 2),
      throwsFormatException,
    );
  });

  test('mass-to-moles model checks valid inputs and calculates n = m / M', () {
    final study = MolesStudy.parse(MolesStudy.example);
    expect(study.amountMoles, 2);
    expect(
      () => MolesStudy(massGrams: 36, molarMass: 0),
      throwsFormatException,
    );
  });

  test('particle-count model uses Avogadro constant and atoms per molecule', () {
    final study = ParticleCountStudy.parse(ParticleCountStudy.example);
    expect(study.molecules, closeTo(1.5055e23, 1e19));
    expect(study.totalAtoms, closeTo(4.5165e23, 1e19));
  });

  test('Punnett model counts the four equally likely allele pairings', () {
    final study = PunnettSquareStudy.parse(PunnettSquareStudy.example);
    expect(study.count('Aa'), 2);
    expect(study.count('aa'), 2);
    expect(study.dominantTraitFraction, .5);
    expect(study.recessiveTraitFraction, .5);
  });

  test('Punnett command accepts mixed case without folding allele case', () {
    for (final command in ['Punnett', 'punnett', 'PUNNETT', 'pUnNeTt']) {
      for (final first in PunnettSquareStudy.genotypes) {
        for (final second in PunnettSquareStudy.genotypes) {
          final request = '$command: parent1=$first, parent2=$second';
          expect(PunnettSquareStudy.looksLikeRequest(request), isTrue);
          final study = PunnettSquareStudy.parse(request);
          expect((study.parent1, study.parent2), (first, second));
        }
      }
    }
    for (final invalid in ['aA', 'AB', 'A', 'AAA']) {
      expect(
        () => PunnettSquareStudy.parse('Punnett: parent1=$invalid, parent2=aa'),
        throwsFormatException,
      );
    }
    final upperLower = PunnettSquareStudy.parse(
      'PUNNETT: parent1=AA, parent2=aa',
    );
    expect(upperLower.count('Aa'), 4);
    expect(upperLower.count('aa'), 0);
  });

  test('titration model calculates the 1:1 equivalence volume', () {
    final study = TitrationStudy.parse(TitrationStudy.example);
    expect(study.acidMoles, closeTo(.0025, 1e-12));
    expect(study.baseVolumeAtEquivalenceMl, closeTo(25, 1e-12));
  });

  test('transcription pairs RNA bases antiparallel to the DNA template', () {
    final study = TranscriptionStudy.parse(TranscriptionStudy.example);
    expect(study.template, 'TAC');
    expect(study.mrna, 'AUG');
    expect(
      () => TranscriptionStudy(template: 'TAX'),
      throwsFormatException,
    );
  });

  test('mitosis model preserves chromosome count in two daughter cells', () {
    final study = MitosisStudy.parse(MitosisStudy.example);
    expect(study.daughterCellCount, 2);
    expect(study.chromosomesPerDaughter, 12);
  });

  test('natural-selection model changes an inherited frequency by generation', () {
    final study = SelectionStudy.parse(SelectionStudy.example);
    expect(study.frequencies.first, .2);
    expect(study.frequencies[1], closeTo(.272727, .000001));
    expect(study.frequencies.last, greaterThan(.2));

    final neutral = SelectionStudy(
      startingFrequency: .4,
      carrierSuccess: 1,
      otherSuccess: 1,
      generations: 8,
    );
    expect(neutral.frequencies.last, closeTo(.4, 1e-12));
  });

  test(
    'curriculum review marks persist without saving written attempts',
    () async {
      final store = CurriculumPracticeProgress(SharedPreferences.getInstance);
      await store.rate('g1-count', needsReview: true);
      await store.rate('g1-count', needsReview: true);
      await store.rate('g1-add', needsReview: true);
      expect(await store.loadReviewIds(), ['g1-add', 'g1-count']);

      await store.rate('g1-count', needsReview: false);
      expect(await store.loadReviewIds(), ['g1-add']);
      final preferences = await SharedPreferences.getInstance();
      expect(preferences.getKeys(), {'curriculum.practice.review_ids.v1'});
    },
  );

  testWidgets(
    'unfiltered practice picks one learning level before starting',
    (t) async {
      t.view.physicalSize = const Size(360, 760);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(const MaterialApp(home: CurriculumExamplesScreen()));
      await t.pumpAndSettle();
      Finder key(String value) => find.byKey(ValueKey(value));
      Future<void> tap(Finder finder) async {
        await reveal(t, finder);
        await t.tap(finder);
        await t.pumpAndSettle();
      }

      await tap(key('start-example-practice'));
      expect(find.text('Choose a learning level'), findsOneWidget);
      expect(find.text('Each practice round stays at one level.'), findsOneWidget);
      final undergraduate = key('practice-level-college');
      await t.ensureVisible(undergraduate);
      await t.pumpAndSettle();
      await t.tap(undergraduate);
      await t.pumpAndSettle();
      expect(find.text('Question 1 of 5'), findsOneWidget);
      for (var question = 0; question < 5; question++) {
        expect(find.textContaining('Undergraduate ·'), findsOneWidget);
        await tap(key('reveal-practice-solution'));
        await tap(key('rate-practice-recalled'));
      }
      expect(find.text('Practice complete'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );

  test('every school grade and college has original examples, stable IDs and honest model flags', () {
    final entries = CurriculumExamples.entries;
    expect(entries.length, 389);
    expect(
      entries.every((example) => example.hint?.trim().isNotEmpty ?? false),
      isTrue,
      reason: 'Every example should have an optional hint before its solution',
    );
    expect(entries.map((e) => e.id).toSet().length, entries.length);
    expect(entries.map((e) => e.level).toSet(), ExampleLevel.values.toSet());
    expect(ExampleLevel.college.label, 'Undergraduate');
    expect(
      entries.map((e) => e.subject).toSet(),
      ExampleSubject.values.toSet(),
    );
    for (final level in ExampleLevel.values) {
      expect(
        CurriculumExamples.find('', level: level).length,
        greaterThanOrEqualTo(10),
      );
      expect(
        entries.any((example) => example.level == level && example.hint != null),
        isTrue,
        reason: '${level.label} should include at least one staged hint',
      );
      if (level != ExampleLevel.college) {
        expect(
          entries
              .where(
                (example) =>
                    example.subject == ExampleSubject.mathematics &&
                    example.level == level,
              )
              .every((example) => example.hint?.trim().isNotEmpty ?? false),
          isTrue,
          reason:
              'Every school mathematics example at ${level.label} should include a staged hint',
        );
      }
    }
    final undergraduate = entries
        .where((example) => example.level == ExampleLevel.college)
        .toList();
    for (final subject in undergraduate.map((example) => example.subject).toSet()) {
      expect(
        undergraduate.any(
          (example) => example.subject == subject && example.hint != null,
        ),
        isTrue,
        reason: '${subject.label} undergraduate examples should include a hint',
      );
    }
    expect(entries.where((e) => e.hasModel).length, 281);
    expect(
      entries.where((e) => e.subject == ExampleSubject.chemistry),
      hasLength(49),
    );
    expect(
      entries
          .where((e) => e.subject == ExampleSubject.chemistry)
          .every((example) => example.hint?.trim().isNotEmpty ?? false),
      isTrue,
      reason: 'Every chemistry example should offer a staged learning hint',
    );
    for (final subject in [
      ExampleSubject.biology,
      ExampleSubject.generalScience,
      ExampleSubject.physics,
      ExampleSubject.computing,
      ExampleSubject.engineering,
      ExampleSubject.humanities,
      ExampleSubject.economics,
      ExampleSubject.earthSpace,
      ExampleSubject.measurementData,
    ]) {
      expect(
        entries
            .where((example) => example.subject == subject)
            .every((example) => example.hint?.trim().isNotEmpty ?? false),
        isTrue,
        reason: 'Every ${subject.label} example should offer a staged hint',
      );
    }
    expect(
      entries.where((e) => e.subject == ExampleSubject.biology),
      hasLength(30),
    );
    expect(
      CurriculumExamples.find('mark recapture').first.id,
      'college-biology-mark-recapture',
    );
    expect(
      CurriculumExamples.find('genetic drift').first.id,
      'college-biology-genetic-drift',
    );
    final ecology = entries.singleWhere(
      (example) => example.id == 'g10-ecology-energy-transfer',
    );
    expect(ecology.hasModel, isTrue);
    expect(ecology.modelKind, ExampleModelKind.energyTransfer);
    final genetics = entries.singleWhere(
      (example) => example.id == 'college-biology-hardy-weinberg',
    );
    expect(genetics.modelKind, ExampleModelKind.hardyWeinberg);
    final markRecapture = entries.singleWhere(
      (example) => example.id == 'college-biology-mark-recapture',
    );
    expect(markRecapture.hasModel, isTrue);
    expect(markRecapture.modelKind, ExampleModelKind.markRecapture);
    expect(
      MarkRecaptureStudy.parse(markRecapture.modelInput!).populationEstimate,
      200,
    );
    final limitingReactant = entries.singleWhere(
      (example) => example.id == 'college-limiting-reactant',
    );
    expect(limitingReactant.modelKind, ExampleModelKind.limitingReactant);
    expect(
      LimitingReactantStudy.parse(limitingReactant.modelInput!).water,
      4,
    );
    final moles = entries.singleWhere((example) => example.id == 'g11-moles');
    expect(moles.modelKind, ExampleModelKind.moles);
    expect(MolesStudy.parse(moles.modelInput!).amountMoles, 2);
    final particles = entries.singleWhere(
      (example) => example.id == 'g10-chem-moles-particles',
    );
    expect(particles.modelKind, ExampleModelKind.particleCount);
    expect(
      ParticleCountStudy.parse(particles.modelInput!).totalAtoms,
      closeTo(4.5165e23, 1e19),
    );
    final punnett = entries.singleWhere(
      (example) => example.id == 'g9-genetics',
    );
    expect(punnett.modelKind, ExampleModelKind.punnettSquare);
    expect(PunnettSquareStudy.parse(punnett.modelInput!).count('Aa'), 2);
    final secondPunnett = entries.singleWhere(
      (example) => example.id == 'g11-biology-punnett-cross',
    );
    expect(secondPunnett.modelKind, ExampleModelKind.punnettSquare);
    expect(
      PunnettSquareStudy.parse(secondPunnett.modelInput!).count('Aa'),
      2,
    );
    final titration = entries.singleWhere(
      (example) => example.id == 'college-chem-titration',
    );
    expect(titration.modelKind, ExampleModelKind.titration);
    expect(
      TitrationStudy.parse(titration.modelInput!).baseVolumeAtEquivalenceMl,
      closeTo(25, 1e-12),
    );
    final transcription = entries.singleWhere(
      (example) => example.id == 'g12-biology-transcription',
    );
    expect(transcription.modelKind, ExampleModelKind.transcription);
    expect(TranscriptionStudy.parse(transcription.modelInput!).mrna, 'AUG');
    final mitosis = entries.singleWhere(
      (example) => example.id == 'g8-biology-mitosis',
    );
    expect(mitosis.modelKind, ExampleModelKind.mitosis);
    expect(
      MitosisStudy.parse(mitosis.modelInput!).chromosomesPerDaughter,
      12,
    );
    final selection = entries.singleWhere(
      (example) => example.id == 'g9-biology-natural-selection',
    );
    expect(selection.modelKind, ExampleModelKind.selection);
    expect(
      SelectionStudy.parse(selection.modelInput!).frequencies.last,
      greaterThan(.2),
    );
    expect(
      entries.where((e) => e.subject == ExampleSubject.physics),
      hasLength(35),
    );
    expect(
      CurriculumExamples.find('thin lens').first.id,
      'g10-physics-thin-lens',
    );
    expect(
      CurriculumExamples.find('angular momentum').first.id,
      'college-phys-angular-momentum',
    );
    expect(
      entries.where((e) => e.subject == ExampleSubject.engineering),
      hasLength(10),
    );
    expect(
      entries.where((e) => e.subject == ExampleSubject.computing),
      hasLength(12),
    );
    final undergraduateStatistics = entries
        .where(
          (example) =>
              example.level == ExampleLevel.college &&
              example.id.startsWith('college-stats-'),
        )
        .toList();
    expect(undergraduateStatistics, hasLength(25));
    expect(
      undergraduateStatistics.every(
        (example) => example.hint?.trim().isNotEmpty ?? false,
      ),
      isTrue,
      reason: 'Every undergraduate statistics example should include a hint',
    );
    final undergraduateMl = entries
        .where(
          (example) =>
              example.level == ExampleLevel.college &&
              example.id.startsWith('college-ml-'),
        )
        .toList();
    expect(undergraduateMl, hasLength(33));
    expect(
      undergraduateMl.every(
        (example) => example.hint?.trim().isNotEmpty ?? false,
      ),
      isTrue,
      reason:
          'Every undergraduate machine-learning example should include a hint',
    );
    for (final topic in [
      'sampling',
      'schur',
      'difference',
      'z',
    ]) {
      final examples = entries
          .where(
            (example) =>
                example.level == ExampleLevel.college &&
                example.id.startsWith('college-control-$topic-'),
          )
          .toList();
      expect(examples, hasLength(6));
      expect(
        examples.every((example) => example.hint?.trim().isNotEmpty ?? false),
        isTrue,
        reason:
            'Every undergraduate control $topic example should include a hint',
      );
    }
    const continuousControlGroups = {
      'locus': 11,
      'margins': 7,
      'resonance': 7,
      'crossover': 4,
      'bode': 5,
      'nyquist': 5,
    };
    for (final group in continuousControlGroups.entries) {
      final examples = entries
          .where(
            (example) =>
                example.level == ExampleLevel.college &&
                example.id.startsWith('college-control-${group.key}-'),
          )
          .toList();
      expect(examples, hasLength(group.value));
      expect(
        examples.every((example) => example.hint?.trim().isNotEmpty ?? false),
        isTrue,
        reason:
            'Every undergraduate control ${group.key} example should include a hint',
      );
    }
    const remainingControlGroups = {
      'criterion': 7,
      'routh': 5,
      'block': 5,
      'performance': 4,
      'transfer': 5,
      'state': 4,
    };
    for (final group in remainingControlGroups.entries) {
      final examples = entries
          .where(
            (example) =>
                example.level == ExampleLevel.college &&
                example.id.startsWith('college-control-${group.key}-'),
          )
          .toList();
      expect(examples, hasLength(group.value));
      expect(
        examples.every((example) => example.hint?.trim().isNotEmpty ?? false),
        isTrue,
        reason:
            'Every undergraduate control ${group.key} example should include a hint',
      );
    }
    for (final e in entries) {
      expect(e.problem.trim(), isNotEmpty);
      expect(e.worked.trim(), isNotEmpty);
      expect(e.title.trim(), isNotEmpty);
      expect(e.keywords.trim(), isNotEmpty);
      expect(e.hasModel, e.modelInstruction != null);
      if (e.hasModel) {
        expect(e.modelInput!.length, lessThanOrEqualTo(512));
        expect(e.modelInstruction!.trim(), isNotEmpty);
      }
    }
  });
  test('electrical study questions open the exact stated circuit values', () {
    final cases = {
      'g12-circuits': (8.0, 3.0, 5.0, DcTopology.series),
      'g12-series-divider': (9.0, 2.0, 4.0, DcTopology.series),
      'g12-parallel-branches': (12.0, 4.0, 6.0, DcTopology.parallel),
      'college-circuit-power-balance': (6.0, 3.0, 6.0, DcTopology.parallel),
    };
    for (final entry in cases.entries) {
      final question = CurriculumExamples.entries.singleWhere(
        (e) => e.id == entry.key,
      );
      final circuit = DcCircuitStudy.parse(question.modelInput!);
      expect((
        circuit.voltage,
        circuit.r1,
        circuit.r2,
        circuit.topology,
      ), entry.value);
      expect(CurriculumExamples.find(question.problem).first.id, entry.key);
    }
  });
  test('strong-acid example opens the exact ideal pH worksheet values', () {
    final question = CurriculumExamples.entries.singleWhere(
      (e) => e.id == 'g12-ph',
    );
    expect(question.hasModel, isTrue);
    expect(PhStudy.parse(question.modelInput!).at(1).ph, closeTo(2, 1e-10));
    expect(CurriculumExamples.find(question.problem).first.id, 'g12-ph');
  });
  test('calcium hydroxide example opens exact formula composition', () {
    final example = CurriculumExamples.entries.singleWhere(
      (item) => item.id == 'g10-calcium-hydroxide-composition',
    );
    expect(example.level, ExampleLevel.grade10);
    expect(example.subject, ExampleSubject.chemistry);
    expect(example.hasModel, isTrue);
    final composition = ChemicalComposition.parseRequest(example.modelInput!);
    expect(composition.counts, {'Ca': 1, 'O': 2, 'H': 2});
    expect(composition.molarMass, closeTo(74.092, .001));
    expect(
      CurriculumExamples.find(example.problem).map((item) => item.id),
      contains(example.id),
    );
    final carbonate = CurriculumExamples.entries.singleWhere(
      (e) => e.id == 'g8-chem-formula-mass',
    );
    expect(carbonate.hasModel, isTrue);
    final carbonateModel = ChemicalComposition.parseRequest(
      carbonate.modelInput!,
    );
    expect(carbonateModel.counts, {'Ca': 1, 'C': 1, 'O': 3});
    expect(carbonateModel.molarMass, closeTo(100.086, .001));
    final carbonDioxide = CurriculumExamples.entries.singleWhere(
      (e) => e.id == 'g10-chem-moles-particles',
    );
    expect(carbonDioxide.hasModel, isTrue);
    expect(carbonDioxide.modelKind, ExampleModelKind.particleCount);
    expect(
      ParticleCountStudy.parse(carbonDioxide.modelInput!).molecules,
      closeTo(1.5055e23, 1e19),
    );
  });
  test(
    'school and college chemistry examples teach the stated assumptions',
    () {
      final empirical = CurriculumExamples.entries.singleWhere(
        (e) => e.id == 'g10-empirical-formula',
      );
      expect(empirical.level, ExampleLevel.grade10);
      expect(empirical.subject, ExampleSubject.chemistry);
      expect(empirical.hasModel, isFalse);
      expect(empirical.worked, contains('CH₂O'));
      final collegeIds = {
        'college-chem-buffer-ph',
        'college-chem-equilibrium-kc',
        'college-chem-cell-potential',
        'college-chem-gibbs-energy',
        'college-chem-titration',
        'college-chem-ksp',
        'college-chem-nernst',
        'college-chem-arrhenius',
        'college-chem-electrolysis',
        'college-chem-first-order',
        'college-chem-freezing-point',
        'college-chem-organic-yield',
      };
      final college = CurriculumExamples.entries
          .where((e) => collegeIds.contains(e.id))
          .toList();
      expect(college, hasLength(collegeIds.length));
      expect(college.every((e) => e.level == ExampleLevel.college), isTrue);
      expect(
        college.every((e) => e.subject == ExampleSubject.chemistry),
        isTrue,
      );
      // The newly linked titration calculator is intentional; the other
      // worked examples remain unlinked until they have matching models.
      expect(
        college.where((e) => e.hasModel).map((e) => e.id).toSet(),
        {'college-chem-titration'},
      );
      final titration = college.singleWhere(
        (e) => e.id == 'college-chem-titration',
      );
      expect(titration.modelKind, ExampleModelKind.titration);
      final model = TitrationStudy.parse(titration.modelInput!);
      expect(model.acidVolumeMl, 25.0);
      expect(model.acidConcentration, 0.1);
      expect(model.baseConcentration, 0.1);
      expect(model.baseVolumeAtEquivalenceMl, closeTo(25, 1e-12));
      expect(college.map((e) => e.worked).join('\n'), contains('4.46'));
      expect(college.map((e) => e.worked).join('\n'), contains('0.0667 mol/L'));
      expect(college.map((e) => e.worked).join('\n'), contains('+1.10 V'));
      expect(college.map((e) => e.worked).join('\n'), contains('−33.0 kJ/mol'));
      final added = college.map((e) => e.worked).join('\n');
      expect(added, contains('25.0 mL'));
      expect(added, contains('1.80×10⁻¹⁰'));
      expect(added, contains('1.04 V'));
      expect(added, contains('55.3 kJ/mol'));
      expect(added, contains('6.36 g'));
      expect(added, contains('30.0 min'));
      expect(added, contains('−0.372 °C'));
      expect(added, contains('80.1%'));
    },
  );
  test(
    'chemistry examples span school and introductory undergraduate topics',
    () {
      final additions = {
        'g6-chem-changes': 'atoms are rearranged',
        'g7-chem-separate-mixture': 'Filter the mixture first',
        'g8-chem-formula-mass': '100 u per formula unit',
        'g9-chem-ph-ratio': '1000 times',
        'g8-ionic-formula': 'Al₂O₃',
        'g10-balance-propane': '3CO₂ + 4H₂O',
        'g11-calorimetry-water': '5.02 kJ',
        'g11-percent-yield': '84%',
        'g12-weak-acid-ka': '2.87',
        'college-beer-lambert': '0.0050 mol/L',
        'college-hess-law': '−890.3 kJ/mol',
        'college-ir-functional-groups': 'carbonyl C=O',
      };
      for (final entry in additions.entries) {
        final example = CurriculumExamples.entries.singleWhere(
          (item) => item.id == entry.key,
        );
        expect(example.subject, ExampleSubject.chemistry);
        expect(example.hasModel, entry.key == 'g8-chem-formula-mass');
        expect(example.worked, contains(entry.value));
      }
      expect(
        CurriculumExamples.find('Beer Lambert concentration').first.id,
        'college-beer-lambert',
      );
      expect(
        CurriculumExamples.find(
          'calorimetry water heat',
          level: ExampleLevel.grade11,
          subject: ExampleSubject.chemistry,
        ).map((e) => e.id),
        contains('g11-calorimetry-water'),
      );
    },
  );
  test('school chemistry adds isotope, mole, gas-law and redox practice', () {
    final workedById = {
      'g9-chem-isotope-average': '10.25 u',
      'g10-chem-moles-particles': '1.51 × 10²³ molecules',
      'g11-chem-boyle-law': '1.00 L',
      'g12-chem-redox-oxidation-number': 'reduced and gains 5 electrons',
    };
    for (final item in workedById.entries) {
      final example = CurriculumExamples.entries.singleWhere(
        (entry) => entry.id == item.key,
      );
      expect(example.subject, ExampleSubject.chemistry);
      expect(example.level, isNot(ExampleLevel.college));
      expect(example.worked, contains(item.value));
      expect(example.hasModel, item.key == 'g10-chem-moles-particles');
    }
  });
  test('undergraduate chemistry includes lab and mechanism interpretation', () {
    final expected = {
      'college-chem-tlc-rf': 'Rf is dimensionless',
      'college-chem-nmr-integration': '3:2',
      'college-chem-sn2-inversion': 'does not have to switch',
    };
    for (final item in expected.entries) {
      final example = CurriculumExamples.entries.singleWhere(
        (entry) => entry.id == item.key,
      );
      expect(example.level, ExampleLevel.college);
      expect(example.subject, ExampleSubject.chemistry);
      expect(example.hasModel, isFalse);
      expect(example.worked, contains(item.value));
    }
  });
  test('undergraduate biology plate count teaches the CFU limitation', () {
    final example = CurriculumExamples.entries.singleWhere(
      (entry) => entry.id == 'college-biology-cfu-count',
    );
    expect(example.level, ExampleLevel.college);
    expect(example.subject, ExampleSubject.biology);
    expect(example.worked, contains('6.3 × 10⁷ CFU/mL'));
    expect(example.worked, contains('not guaranteed individual cells'));
    expect(example.hasModel, isFalse);
  });
  test('college STEM examples have scoped worked results', () {
    final expected = {
      'college-collision-momentum': 'Momentum is conserved',
      'college-coulomb-force': '1.35 N',
      'college-phys-shm-period': '1.01 Hz',
      'college-phys-double-slit': '4.0 mm',
      'college-biology-hardy-weinberg': '0.42',
      'college-biology-logistic-growth': '16 organisms per year',
      'college-biology-chi-square': '0.18',
      'college-biology-competitive-inhibition': '6.0 μmol/min',
      'college-engineering-factor-safety': '4.0',
      'college-engineering-rc-time': '0.47 s',
      'college-engineering-axial-strain': '0.20 mm',
      'college-engineering-beam-moment': '1.2 kN·m',
      'college-computing-search-cost': '20 comparisons',
      'college-computing-cache-latency': '8.0 ns',
    };
    for (final item in expected.entries) {
      final example = CurriculumExamples.entries.singleWhere(
        (candidate) => candidate.id == item.key,
      );
      expect(example.level, ExampleLevel.college);
      expect(example.worked, contains(item.value));
    }
    final rc = CurriculumExamples.entries.singleWhere(
      (item) => item.id == 'college-engineering-rc-time',
    );
    expect(rc.subject, ExampleSubject.engineering);
    expect(rc.hasModel, isTrue);
    expect(RcChargeStudy.parse(rc.modelInput!).tau, closeTo(0.47, 1e-12));
    expect(
      CurriculumExamples.find(rc.problem).map((e) => e.id),
      contains(rc.id),
    );
    final spring = CurriculumExamples.entries.singleWhere(
      (item) => item.id == 'college-phys-shm-period',
    );
    expect(spring.subject, ExampleSubject.physics);
    expect(spring.hasModel, isTrue);
    final oscillator = SpringOscillator.parse(spring.modelInput!);
    expect(oscillator.period, closeTo(0.993, 0.001));
    expect(oscillator.totalEnergy, closeTo(0.1, 1e-12));
    expect(
      CurriculumExamples.find(spring.problem).map((e) => e.id),
      contains(spring.id),
    );
  });
  test('related example retrieval handles exact equation and known arithmetic, topic words, level/subject, unmatched text', () {
    expect(CurriculumExamples.find('F = mg').first.id, 'g9-weight');
    expect(CurriculumExamples.find('8+4').first.id, 'g1-add');
    expect(
      CurriculumExamples.find(
        'A certain mass weighs what under gravity?',
        level: ExampleLevel.grade9,
      ).map((e) => e.id),
      contains('g9-weight'),
    );
    expect(
      CurriculumExamples.find(
        'temperature difference',
        subject: ExampleSubject.mathematics,
      ).map((e) => e.id),
      contains('g6-integers'),
    );
    expect(
      CurriculumExamples.find(
        'reactant concentration half life',
        level: ExampleLevel.college,
      ).map((e) => e.id),
      contains('college-kinetics'),
    );
    expect(
      CurriculumExamples.find(
        'enzyme saturation',
        modelOnly: true,
      ).every((e) => e.hasModel),
      true,
    );
    expect(
      CurriculumExamples.find('alien quantum teleportation xyzzy'),
      isEmpty,
    );
    expect(CurriculumExamples.find('what is the answer'), isEmpty);
    expect(CurriculumExamples.find('x' * 513), isEmpty);
    expect(
      CurriculumExamples.find(' ', level: ExampleLevel.grade1, modelOnly: true),
      hasLength(5),
    );
  });
  test('exact written prompts and validated fractions do not need a worksheet prefix', () {
    for (final query in [
      '1/3 + 1/4',
      'Fraction: 1/3 + 1/4',
      'Find 1/3 + 1/4.',
    ]) {
      expect(CurriculumExamples.find(query).first.id, 'g5-fractions');
    }
    expect(CurriculumExamples.find('3/8 + 2/8').first.id, 'g4-fraction');
    expect(CurriculumExamples.find('Find 15% of 80.').first.id, 'g5-percent');
    expect(
      CurriculumExamples.find('1/3 - 1/4').map((e) => e.id),
      isNot(contains('g5-fractions')),
    );
    expect(CurriculumExamples.find('3 8'), isEmpty);
    expect(
      CurriculumExamples.find('1/3 + 1/4', level: ExampleLevel.grade4),
      isEmpty,
    );
    expect(
      CurriculumExamples.find('1/3 + 1/4', subject: ExampleSubject.physics),
      isEmpty,
    );
    expect(
      CurriculumExamples.find('1/3 + 1/4', modelOnly: true).first.id,
      'g5-fractions',
    );
    expect(CurriculumExamples.find('15% of 80').first.id, 'g5-percent');
    expect(CurriculumExamples.find('2.5 × 3.2').first.id, 'g5-decimal');
    final percent = CurriculumExamples.entries.singleWhere(
      (e) => e.id == 'g5-percent',
    );
    expect(
      CurriculumExamples.find(
        'Find 15% of 80.',
        modelOnly: true,
      ).map((e) => e.id).contains('g5-percent'),
      percent.hasModel,
    );
  });

  test(
    'all bank prompts retrieve their exact exercise and respect model filter',
    () {
      for (final e in CurriculumExamples.entries) {
        final matches = CurriculumExamples.find(
          e.problem,
          level: e.level,
          subject: e.subject,
        );
        expect(matches.first.id, e.id, reason: e.id);
        final modelMatches = CurriculumExamples.find(
          e.problem,
          level: e.level,
          subject: e.subject,
          modelOnly: true,
        );
        expect(
          modelMatches.any((item) => item.id == e.id),
          e.hasModel,
          reason: e.id,
        );
      }
    },
  );

  testWidgets(
    'actual composer opens matching fraction example and preserves draft on Back',
    (t) async {
      const draft = '1/3 + 1/4';
      t.view.physicalSize = const Size(360, 760);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(
        const MaterialApp(home: TextVisualizationScreen(initialText: draft)),
      );
      await t.pumpAndSettle();
      Finder key(String name) => find.byKey(ValueKey(name));
      Future<void> tap(Finder finder) async {
        await reveal(t, finder);
        await t.tap(finder);
        await t.pumpAndSettle();
      }

      await tap(key('visualize-submit'));
      expect(find.text('1/3 + 1/4 = 7/12'), findsOneWidget);
      await t.pageBack();
      await t.pumpAndSettle();
      await tap(key('open-curriculum-examples'));
      expect(
        t.widget<TextField>(key('example-search')).controller!.text,
        draft,
      );
      await reveal(t, key('example-count'));
      expect(find.text('1 example · 1 with model links'), findsOneWidget);
      await reveal(t, key('example-g5-fractions'));
      expect(find.text('Add unlike fractions'), findsOneWidget);
      await t.pageBack();
      await t.pumpAndSettle();
      expect(
        t.widget<TextField>(key('visualization-input')).controller!.text,
        draft,
      );
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('every model link is accepted by the actual composer', (t) async {
    for (final e in CurriculumExamples.entries.where((e) => e.hasModel)) {
      await t.pumpWidget(
        MaterialApp(
          home: TextVisualizationScreen(
            key: ValueKey(e.id),
            initialText: e.modelInput!,
          ),
        ),
      );
      await t.pumpAndSettle();
      final submit = find.byKey(const ValueKey('visualize-submit'));
      await reveal(t, submit);
      expect(
        t.widget<FilledButton>(submit).onPressed,
        isNotNull,
        reason: '${e.id}: ${e.modelInput}',
      );
      expect(find.text('Validated input'), findsOneWidget, reason: e.id);
      expect(t.takeException(), isNull, reason: e.id);
    }
  });

  testWidgets('Grade 10 ecology example opens its adjustable model', (t) async {
    await t.pumpWidget(
      const MaterialApp(
        home: CurriculumExamplesScreen(
          initialQuery: 'energy passed along a food chain',
        ),
      ),
    );
    await t.pumpAndSettle();
    final example =
        find.byKey(const ValueKey('example-g10-ecology-energy-transfer'));
    await reveal(t, example);
    await t.tap(example);
    await t.pumpAndSettle();
    expect(find.text('Explore the energy estimate'), findsOneWidget);
    expect(find.byKey(const ValueKey('example-hint')), findsNothing);
    final hintButton = find.byKey(const ValueKey('reveal-example-hint'));
    await reveal(t, hintButton);
    await t.tap(hintButton);
    await t.pumpAndSettle();
    expect(find.textContaining('Convert 10% to 0.10'), findsOneWidget);
    await t.tap(hintButton);
    await t.pumpAndSettle();
    final openModel = find.byKey(const ValueKey('load-example-model'));
    await reveal(t, openModel);
    await t.tap(openModel);
    await t.pumpAndSettle();
    expect(find.text('Food chain energy'), findsOneWidget);
    expect(find.text('800 kJ estimated for the next level'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('undergraduate chemistry example opens limiting-reactant study', (t) async {
    await t.pumpWidget(
      const MaterialApp(
        home: CurriculumExamplesScreen(initialQuery: 'limiting reactant'),
      ),
    );
    await t.pumpAndSettle();
    final example = find.byKey(
      const ValueKey('example-college-limiting-reactant'),
    );
    await reveal(t, example);
    await t.tap(example);
    await t.pumpAndSettle();
    expect(find.text('Explore the limiting reactant'), findsOneWidget);
    final openModel = find.byKey(const ValueKey('load-example-model'));
    await reveal(t, openModel);
    await t.tap(openModel);
    await t.pumpAndSettle();
    expect(find.text('Limiting reactant: Oxygen (O₂)'), findsOneWidget);
    expect(find.text('Theoretical water: 4.00 mol'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('Grade 11 mass example opens the moles calculation', (t) async {
    await t.pumpWidget(
      const MaterialApp(home: CurriculumExamplesScreen(initialQuery: 'mass and amount of substance')),
    );
    await t.pumpAndSettle();
    final example = find.byKey(const ValueKey('example-g11-moles'));
    await reveal(t, example);
    await t.tap(example);
    await t.pumpAndSettle();
    final openModel = find.byKey(const ValueKey('load-example-model'));
    await reveal(t, openModel);
    await t.tap(openModel);
    await t.pumpAndSettle();
    expect(find.text('36.00 g ÷ 18.00 g/mol = 2.00 mol'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('undergraduate mark-recapture example opens its estimator', (
    t,
  ) async {
    await t.pumpWidget(
      const MaterialApp(
        home: CurriculumExamplesScreen(initialQuery: 'mark recapture'),
      ),
    );
    await t.pumpAndSettle();
    final example =
        find.byKey(const ValueKey('example-college-biology-mark-recapture'));
    await reveal(t, example);
    await t.tap(example);
    await t.pumpAndSettle();
    final openModel = find.byKey(const ValueKey('load-example-model'));
    await reveal(t, openModel);
    await t.tap(openModel);
    await t.pumpAndSettle();
    expect(find.text('Mark–recapture estimate'), findsOneWidget);
    expect(find.textContaining('200.0 fish'), findsOneWidget);
    expect(find.byKey(const ValueKey('mark-recapture-recaptured')), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('Grade 9 inheritance example opens a Punnett square', (t) async {
    await t.pumpWidget(
      const MaterialApp(home: CurriculumExamplesScreen(initialQuery: 'simple inherited allele model')),
    );
    await t.pumpAndSettle();
    final example = find.byKey(const ValueKey('example-g9-genetics'));
    await reveal(t, example);
    await t.tap(example);
    await t.pumpAndSettle();
    final openModel = find.byKey(const ValueKey('load-example-model'));
    await reveal(t, openModel);
    await t.tap(openModel);
    await t.pumpAndSettle();
    expect(find.text('AA: 0/4  ·  Aa: 2/4  ·  aa: 2/4'), findsOneWidget);
    expect(find.textContaining('Dominant trait: 50%'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('undergraduate titration example opens equivalence calculator', (t) async {
    await t.pumpWidget(
      const MaterialApp(home: CurriculumExamplesScreen(initialQuery: 'plan a strong-acid titration')),
    );
    await t.pumpAndSettle();
    final example = find.byKey(const ValueKey('example-college-chem-titration'));
    await reveal(t, example);
    await t.tap(example);
    await t.pumpAndSettle();
    final openModel = find.byKey(const ValueKey('load-example-model'));
    await reveal(t, openModel);
    await t.tap(openModel);
    await t.pumpAndSettle();
    final result = find.byKey(const ValueKey('titration-equivalence-volume'));
    expect(result, findsOneWidget);
    expect(t.widget<Text>(result).data, endsWith('= 25.00 mL'));
    expect(t.takeException(), isNull);
  });

  testWidgets('Grade 12 transcription example opens editable RNA pairing', (t) async {
    await t.pumpWidget(
      const MaterialApp(home: CurriculumExamplesScreen(initialQuery: 'transcribe a short DNA template')),
    );
    await t.pumpAndSettle();
    final example = find.byKey(const ValueKey('example-g12-biology-transcription'));
    await reveal(t, example);
    await t.tap(example);
    await t.pumpAndSettle();
    final openModel = find.byKey(const ValueKey('load-example-model'));
    await reveal(t, openModel);
    await t.tap(openModel);
    await t.pumpAndSettle();
    expect(find.text('3′-TAC-5′'), findsOneWidget);
    expect(find.text('5′-AUG-3′'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('Grade 8 mitosis example opens a cell-count visual', (t) async {
    await t.pumpWidget(
      const MaterialApp(home: CurriculumExamplesScreen(initialQuery: 'daughter cells after mitosis')),
    );
    await t.pumpAndSettle();
    final example = find.byKey(const ValueKey('example-g8-biology-mitosis'));
    await reveal(t, example);
    await t.tap(example);
    await t.pumpAndSettle();
    final openModel = find.byKey(const ValueKey('load-example-model'));
    await reveal(t, openModel);
    await t.tap(openModel);
    await t.pumpAndSettle();
    expect(
      find.text('1 parent cell → 2 daughter cells; each has 12 chromosomes.'),
      findsOneWidget,
    );
    expect(t.takeException(), isNull);
  });

  testWidgets('Grade 9 natural-selection example opens frequency model', (t) async {
    await t.pumpWidget(
      const MaterialApp(home: CurriculumExamplesScreen(initialQuery: 'population changes by natural selection')),
    );
    await t.pumpAndSettle();
    final example = find.byKey(const ValueKey('example-g9-biology-natural-selection'));
    await reveal(t, example);
    await t.tap(example);
    await t.pumpAndSettle();
    final openModel = find.byKey(const ValueKey('load-example-model'));
    await reveal(t, openModel);
    await t.tap(openModel);
    await t.pumpAndSettle();
    expect(find.text('Generation 0: 20.0%'), findsOneWidget);
    expect(find.text('Generation 5: 65.5%'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('practice hint appears before the worked answer', (t) async {
    final example = CurriculumExamples.entries.singleWhere(
      (item) => item.id == 'college-biology-hardy-weinberg',
    );
    await t.pumpWidget(
      MaterialApp(home: CurriculumPracticeScreen(questions: [example])),
    );
    await t.pumpAndSettle();
    final hintButton = find.byKey(const ValueKey('reveal-practice-hint'));
    await reveal(t, hintButton);
    expect(find.byKey(const ValueKey('practice-hint')), findsNothing);
    await t.tap(hintButton);
    await t.pumpAndSettle();
    expect(find.textContaining('Find q from p + q = 1'), findsOneWidget);
    expect(find.byKey(const ValueKey('practice-solution')), findsNothing);
    await t.tap(find.byKey(const ValueKey('reveal-practice-solution')));
    await t.pumpAndSettle();
    expect(find.text(example.worked), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('food-chain model input opens from the visualization composer', (t) async {
    await t.pumpWidget(
      const MaterialApp(
        home: TextVisualizationScreen(
          initialText: 'Food chain energy: 8000 kJ, transfer 10%',
        ),
      ),
    );
    await t.pumpAndSettle();
    final visualize = find.byKey(const ValueKey('visualize-submit'));
    await reveal(t, visualize);
    expect(t.widget<FilledButton>(visualize).onPressed, isNotNull);
    await t.tap(visualize);
    await t.pumpAndSettle();
    expect(find.text('Food chain energy'), findsOneWidget);
    expect(find.text('800 kJ estimated for the next level'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('Hardy–Weinberg input opens from the visualization composer', (t) async {
    await t.pumpWidget(
      const MaterialApp(
        home: TextVisualizationScreen(
          initialText: 'Hardy-Weinberg: p=0.70',
        ),
      ),
    );
    await t.pumpAndSettle();
    final visualize = find.byKey(const ValueKey('visualize-submit'));
    await reveal(t, visualize);
    expect(t.widget<FilledButton>(visualize).onPressed, isNotNull);
    await t.tap(visualize);
    await t.pumpAndSettle();
    expect(find.text('Hardy–Weinberg genetics'), findsOneWidget);
    expect(find.text('Aa (2pq): 42.0%'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets(
    'compact Grade 1 filter shows worked-only example and hides the answer until requested',
    (t) async {
      t.view.physicalSize = const Size(360, 760);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(const MaterialApp(home: CurriculumExamplesScreen()));
      await t.pumpAndSettle();
      Finder key(String s) => find.byKey(ValueKey(s));
      Future<void> tap(Finder f) async {
        await reveal(t, f);
        await t.tap(f);
        await t.pumpAndSettle();
      }

      await tap(key('example-level'));
      await t.tap(find.text('Grade 1').last);
      await t.pumpAndSettle();
      expect(find.text('10 examples · 5 with model links'), findsOneWidget);
      await tap(key('examples-model-only'));
      expect(find.text('5 examples · 5 with model links'), findsOneWidget);
      await tap(key('examples-model-only'));
      await tap(key('example-g1-shapes'));
      expect(key('example-no-model'), findsOneWidget);
      expect(key('reveal-example-hint'), findsOneWidget);
      expect(key('example-solution'), findsNothing);
      expect(key('load-example-model'), findsNothing);
      final attempt = key('example-attempt');
      await t.enterText(attempt, 'Three sides and three corners');
      await t.pumpAndSettle();
      await tap(key('reveal-example-solution'));
      expect(find.textContaining('triangle'), findsOneWidget);
      expect(
        t.widget<TextField>(attempt).controller!.text,
        'Three sides and three corners',
      );
      await tap(key('reveal-example-solution'));
      expect(key('example-solution'), findsNothing);
      expect(
        t.widget<TextField>(attempt).controller!.text,
        'Three sides and three corners',
      );
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'short practice round follows filters and uses honest self-rating',
    (t) async {
      t.view.physicalSize = const Size(360, 760);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(const MaterialApp(home: CurriculumExamplesScreen()));
      await t.pumpAndSettle();
      Finder key(String s) => find.byKey(ValueKey(s));
      Future<void> tap(Finder f) async {
        await reveal(t, f);
        await t.tap(f);
        await t.pumpAndSettle();
      }

      await tap(key('example-level'));
      await t.tap(find.text('Grade 1').last);
      await t.pumpAndSettle();
      await tap(key('start-example-practice'));
      expect(find.text('Question 1 of 5'), findsOneWidget);
      expect(
        find.text(
          'A partial attempt is useful. Show a hint if you get stuck, then compare with the worked answer.',
        ),
        findsOneWidget,
      );
      await t.enterText(key('practice-attempt'), 'My steps and answer');
      await tap(key('reveal-practice-solution'));
      expect(find.text('How did your answer compare?'), findsOneWidget);
      await tap(key('rate-practice-again'));
      expect(find.text('Question 2 of 5'), findsOneWidget);
      for (var question = 2; question <= 5; question++) {
        await tap(key('reveal-practice-solution'));
        await tap(key('rate-practice-recalled'));
      }
      expect(find.text('Practice complete'), findsOneWidget);
      expect(find.text('Recalled: 4'), findsOneWidget);
      expect(find.text('Need another look: 1'), findsOneWidget);
      expect(find.textContaining('not an automatic score'), findsOneWidget);
      await tap(key('retry-marked-practice'));
      expect(find.text('Question 1 of 1'), findsOneWidget);
      expect(
        t.widget<TextField>(key('practice-attempt')).controller!.text,
        'My steps and answer',
      );
      await t.enterText(key('practice-attempt'), 'Revised answer');
      await tap(key('reveal-practice-solution'));
      await tap(key('rate-practice-again'));
      expect(find.text('Practice complete'), findsOneWidget);
      await tap(key('retry-marked-practice'));
      expect(
        t.widget<TextField>(key('practice-attempt')).controller!.text,
        'Revised answer',
      );
      await tap(key('reveal-practice-solution'));
      await tap(key('rate-practice-recalled'));
      expect(find.text('Recalled: 1'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'marked curriculum questions can be reviewed across sessions',
    (t) async {
      t.view.physicalSize = const Size(360, 760);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(const MaterialApp(home: CurriculumExamplesScreen()));
      await t.pumpAndSettle();
      Finder key(String value) => find.byKey(ValueKey(value));
      Future<void> tap(Finder finder) async {
        await reveal(t, finder);
        await t.tap(finder);
        await t.pumpAndSettle();
      }

      await tap(key('start-example-practice'));
      await t.tap(key('practice-level-grade1'));
      await t.pumpAndSettle();
      await tap(key('reveal-practice-solution'));
      await tap(key('rate-practice-again'));
      await t.pageBack();
      await t.pumpAndSettle();
      expect(key('review-marked-examples'), findsOneWidget);
      expect(find.text('Review marked (1)'), findsOneWidget);

      await tap(key('review-marked-examples'));
      expect(find.text('Question 1 of 1'), findsOneWidget);
      await tap(key('reveal-practice-solution'));
      await tap(key('rate-practice-recalled'));
      expect(find.text('Practice complete'), findsOneWidget);
      await tap(find.text('Back to examples'));
      expect(key('review-marked-examples'), findsNothing);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'unfamiliar written question suggests related example, explicit draft replacement then opens real model',
    (t) async {
      t.view.physicalSize = const Size(360, 760);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      const original = 'What is the weight of a mass under gravity?';
      await t.pumpWidget(
        const MaterialApp(home: TextVisualizationScreen(initialText: original)),
      );
      await t.pumpAndSettle();
      Finder key(String k) => find.byKey(ValueKey(k));
      Future<void> tap(Finder f) async {
        await reveal(t, f);
        await t.tap(f);
        await t.pumpAndSettle();
      }

      expect(t.widget<FilledButton>(key('visualize-submit')).onPressed, isNull);
      Future<void> choose() async {
        await tap(key('open-curriculum-examples'));
        expect(
          t.widget<TextField>(key('example-search')).controller!.text,
          original,
        );
        await tap(key('example-g9-weight'));
        expect(key('example-solution'), findsNothing);
        await tap(key('reveal-example-solution'));
        expect(find.textContaining('49 N'), findsOneWidget);
        await tap(key('load-example-model'));
        expect(
          find.text('Replace current visualization input?'),
          findsOneWidget,
        );
      }

      await choose();
      await t.tap(find.text('Keep input'));
      await t.pumpAndSettle();
      expect(
        t.widget<TextField>(key('visualization-input')).controller!.text,
        original,
      );
      await choose();
      await t.tap(find.text('Use example'));
      await t.pumpAndSettle();
      expect(
        t.widget<TextField>(key('visualization-input')).controller!.text,
        'F=mg',
      );
      await tap(key('visualize-submit'));
      expect(find.byType(FormulaVisualizationScreen), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'composer opens the undergraduate limiting-reactant interactive lesson',
    (t) async {
      t.view.physicalSize = const Size(390, 844);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      const prompt =
          'For 2H₂ + O₂ → 2H₂O, 5 mol H₂ react with 2 mol O₂. Which reactant limits the reaction, and how many moles of water can form?';
      await t.pumpWidget(
        const MaterialApp(home: TextVisualizationScreen(initialText: prompt)),
      );
      await t.pumpAndSettle();
      Finder key(String name) => find.byKey(ValueKey(name));
      Future<void> tap(Finder finder) async {
        await reveal(t, finder);
        await t.tap(finder);
        await t.pumpAndSettle();
      }

      await tap(key('open-curriculum-examples'));
      await tap(key('example-college-limiting-reactant'));
      await tap(key('load-example-model'));
      await t.pumpAndSettle();
      expect(
        find.text('Limiting reactant: Oxygen (O₂)'),
        findsOneWidget,
      );
      expect(find.text('Theoretical water: 4.00 mol'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'Grade 10 CO2 example opens its molecule and atom count model',
    (t) async {
      t.view.physicalSize = const Size(390, 844);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      const prompt = 'How many carbon dioxide molecules are in 0.25 mol CO₂?';
      await t.pumpWidget(
        const MaterialApp(home: TextVisualizationScreen(initialText: prompt)),
      );
      await t.pumpAndSettle();
      Finder key(String name) => find.byKey(ValueKey(name));
      Future<void> tap(Finder finder) async {
        await reveal(t, finder);
        await t.tap(finder);
        await t.pumpAndSettle();
      }

      await tap(key('open-curriculum-examples'));
      await tap(key('example-g10-chem-moles-particles'));
      await tap(key('load-example-model'));
      expect(
        find.text('0.25 × 6.022 × 10²³ = 1.51e+23 molecules'),
        findsOneWidget,
      );
      final result = key('particle-count-total-atoms');
      expect(result, findsOneWidget);
      expect(
        t.widget<Text>(result).data,
        '1.51e+23 × 3 = 4.52e+23 atoms',
      );
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'empty and filters remain accessible at larger text on narrow screen',
    (t) async {
      t.view.physicalSize = const Size(360, 760);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(1.3)),
            child: child!,
          ),
          home: const CurriculumExamplesScreen(
            initialQuery: 'xyzzy teleportation',
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('start-example-practice')),
        findsNothing,
      );
      final clear = find.text('Clear filters');
      await reveal(t, clear);
      await t.tap(clear);
      await t.pumpAndSettle();
      expect(find.text('389 examples · 281 with model links'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
}
