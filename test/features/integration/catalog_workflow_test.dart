import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/biology/diffusion_study_screen.dart';
import 'package:swordnote/features/biology/enzyme_study_screen.dart';
import 'package:swordnote/features/canvas/models/study_content.dart';
import 'package:swordnote/features/science_lab/binomial_study_screen.dart';
import 'package:swordnote/features/science_lab/chemical_composition_screen.dart';
import 'package:swordnote/features/science_lab/concentration_study_screen.dart';
import 'package:swordnote/features/science_lab/dc_circuit_screen.dart';
import 'package:swordnote/features/science_lab/formula_snapshot.dart';
import 'package:swordnote/features/science_lab/formula_visualization_screen.dart';
import 'package:swordnote/features/science_lab/ideal_gas_study_screen.dart';
import 'package:swordnote/features/science_lab/kinetics_study_screen.dart';
import 'package:swordnote/features/science_lab/measurement_uncertainty_screen.dart';
import 'package:swordnote/features/science_lab/arithmetic_study_screen.dart';
import 'package:swordnote/features/science_lab/fraction_study_screen.dart';
import 'package:swordnote/features/science_lab/geometry_study_screen.dart';
import 'package:swordnote/features/science_lab/numeracy_study_screen.dart';
import 'package:swordnote/features/science_lab/category_counts_screen.dart';
import 'package:swordnote/features/science_lab/ph_study_screen.dart';
import 'package:swordnote/features/science_lab/rc_charge_study_screen.dart';
import 'package:swordnote/features/science_lab/saved_study_index.dart';
import 'package:swordnote/features/science_lab/science_lab_screen.dart';
import 'package:swordnote/features/science_lab/spring_oscillator_screen.dart';
import 'package:swordnote/features/science_lab/study_report.dart';
import 'package:swordnote/features/science_lab/thermal_study_screen.dart';
import 'package:swordnote/features/science_lab/unit_conversion_screen.dart';
import 'package:swordnote/features/science_lab/vector_study_screen.dart';
import 'package:swordnote/features/science_lab/vector_span_screen.dart';
import 'package:swordnote/features/science_lab/matrix_study_screen.dart';
import 'package:swordnote/features/science_lab/matrix_elimination_screen.dart';
import 'package:swordnote/features/science_lab/control_state_screen.dart';
import 'package:swordnote/features/science_lab/transfer_response_screen.dart';
import 'package:swordnote/features/science_lab/step_performance_screen.dart';
import 'package:swordnote/features/science_lab/block_algebra_screen.dart';
import 'package:swordnote/features/science_lab/routh_stability_screen.dart';
import 'package:swordnote/features/science_lab/frequency_response_screen.dart';
import 'package:swordnote/features/science_lab/nyquist_screen.dart';
import 'package:swordnote/features/science_lab/nyquist_criterion_screen.dart';
import 'package:swordnote/features/science_lab/resonance_screen.dart';
import 'package:swordnote/features/science_lab/margin_screen.dart';
import 'package:swordnote/features/science_lab/root_locus_screen.dart';
import 'package:swordnote/features/science_lab/locus_geometry_screen.dart';
import 'package:swordnote/features/science_lab/z_transform_screen.dart';
import 'package:swordnote/features/science_lab/difference_equation_screen.dart';
import 'package:swordnote/features/science_lab/unit_circle_screen.dart';
import 'package:swordnote/features/science_lab/rc_sampling_screen.dart';
import 'package:swordnote/features/science_lab/joint_probability_screen.dart';
import 'package:swordnote/features/science_lab/ridge_regression_screen.dart';
import 'package:swordnote/features/science_lab/probability_calibration_screen.dart';
import 'package:swordnote/features/science_lab/logistic_training_screen.dart';
import 'package:swordnote/features/science_lab/ranking_curves_screen.dart';
import 'package:swordnote/features/science_lab/binary_classification_screen.dart';
import 'package:swordnote/features/science_lab/gradient_descent_screen.dart';
import 'package:swordnote/features/science_lab/weighted_comparison_screen.dart';
import 'package:swordnote/features/science_lab/binomial_interval_screen.dart';
import 'package:swordnote/features/science_lab/sampling_distribution_screen.dart';
import 'package:swordnote/features/science_lab/visual_study_library_screen.dart';
import 'package:swordnote/features/science_lab/visualization_catalog.dart';
import 'package:swordnote/features/science_lab/wave_superposition_screen.dart';
import 'package:swordnote/features/study/data_analysis/data_study_screen.dart';

import '../science_lab/vector_span_test.dart' show reveal;

/// Independently enumerate expected specialized screens. Formula examples
/// use the generic equation workbench; no demo is mistaken for a saveable pin.
Type expectedScreen(String id) => switch (id) {
  'category-counts' => CategoryCountsScreen,
  'decimal-compare' ||
  'decimal-multiply' ||
  'percentage-whole' ||
  'percentage-change' ||
  'ratio-shares' ||
  'ratio-split' ||
  'ratio-scale' => NumeracyStudyScreen,
  'geometry-rectangle' ||
  'geometry-circle' ||
  'geometry-angle' ||
  'geometry-right-triangle' => GeometryStudyScreen,
  'fraction-show' ||
  'fraction-compare' ||
  'fraction-add' ||
  'fraction-subtract' => FractionStudyScreen,
  'arithmetic-add' ||
  'arithmetic-subtract' ||
  'arithmetic-multiply' ||
  'arithmetic-divide' => ArithmeticStudyScreen,
  'spring' => SpringOscillatorScreen,
  'uncertainty-product' ||
  'uncertainty-addition' ||
  'uncertainty-correlated' => MeasurementUncertaintyScreen,
  'unit-speed' || 'unit-temperature' || 'unit-gap' => UnitConversionScreen,
  'wave-destructive' || 'wave-constructive' => WaveSuperpositionScreen,
  'thermal-cooling' || 'thermal-heating' => ThermalStudyScreen,
  'projectile' ||
  'pendulum' ||
  'geometry' ||
  'reaction' ||
  'combustion' => ScienceLabScreen,
  'rc' => RcChargeStudyScreen,
  'dc-circuit' => DcCircuitScreen,
  'ideal-gas' => IdealGasStudyScreen,
  'ph' => PhStudyScreen,
  'binomial' => BinomialStudyScreen,
  'kinetics-zero' ||
  'kinetics-first' ||
  'kinetics-second' => KineticsStudyScreen,
  'composition' || 'molar-mass' => ChemicalCompositionScreen,
  'dilution' => ConcentrationStudyScreen,
  'enzyme' => EnzymeStudyScreen,
  'diffusion' => DiffusionStudyScreen,
  'vector' ||
  'vector-spatial' ||
  'vector-high-dimensional' => VectorStudyScreen,
  'vector-span' || 'vector-dependent' => VectorSpanScreen,
  'matrix-product' || 'matrix-transform' => MatrixStudyScreen,
  "ml-ridge-shrink" ||
  "ml-ridge-unregularized" ||
  "ml-ridge-tie" ||
  "ml-ridge-centered" ||
  "ml-ridge-inverse" ||
  "ml-ridge-unrelatedTest" => RidgeRegressionScreen,
  "ml-calibration-confidence" ||
  "ml-calibration-perfect" ||
  "ml-calibration-constant" ||
  "ml-calibration-empty" ||
  "ml-calibration-oneClass" ||
  "ml-calibration-coarse" => ProbabilityCalibrationScreen,
  "ml-logistic-balanced" ||
  "ml-logistic-shifted" ||
  "ml-logistic-imbalance" ||
  "ml-logistic-zero" ||
  "ml-logistic-single" ||
  "ml-logistic-contradictory" => LogisticTrainingScreen,
  "ml-ranking-mixed" ||
  "ml-ranking-tie" ||
  "ml-ranking-allTie" ||
  "ml-ranking-perfect" ||
  "ml-ranking-reverse" ||
  "ml-ranking-noPositive" ||
  "ml-ranking-noNegative" => RankingCurvesScreen,
  "ml-classification-mixed" ||
  "ml-classification-tie" ||
  "ml-classification-none" ||
  "ml-classification-negative" ||
  "ml-classification-positive" ||
  "ml-classification-perfect" => BinaryClassificationScreen,
  "math-gradient-monotone" ||
  "math-gradient-alternating" ||
  "math-gradient-cycle" ||
  "math-gradient-divergent" ||
  "math-gradient-anisotropic" ||
  "math-gradient-flat" ||
  "math-gradient-frozen" => GradientDescentScreen,
  "stats-weighted-reversal" ||
  "stats-weighted-balanced" ||
  "stats-weighted-missing" ||
  "stats-weighted-zero" ||
  "stats-weighted-crossing" ||
  "stats-weighted-three" => WeightedComparisonScreen,
  "stats-interval-coverage" ||
  "stats-interval-balanced" ||
  "stats-interval-zero" ||
  "stats-interval-all" ||
  "stats-interval-boundary" ||
  "stats-interval-outside" => BinomialIntervalScreen,
  'stats-sampling-coin' ||
  'stats-sampling-die' ||
  'stats-sampling-weighted' ||
  'stats-sampling-rational' ||
  'stats-sampling-counts' ||
  'stats-sampling-gap' ||
  'stats-sampling-constant' => SamplingDistributionScreen,
  'stats-joint-independent' ||
  'stats-joint-positive' ||
  'stats-joint-negative' ||
  'stats-joint-uncorrelated' ||
  'stats-joint-zero' ||
  'stats-joint-counts' => JointProbabilityScreen,
  'control-sampling-tau' ||
  'control-sampling-boundary' ||
  'control-sampling-outside' ||
  'control-sampling-backward' ||
  'control-sampling-trapezoid' ||
  'control-sampling-initial' => RcSamplingScreen,
  'control-schur-stable' ||
  'control-schur-outside' ||
  'control-schur-conjugate' ||
  'control-schur-repeated' ||
  'control-schur-mixed' ||
  'control-schur-zero' => UnitCircleScreen,
  'control-difference-step' ||
  'control-difference-mixed' ||
  'control-difference-delay' ||
  'control-difference-second' ||
  'control-difference-finite' ||
  'control-difference-cancel' => DifferenceEquationScreen,
  'control-z-finite' ||
  'control-z-right' ||
  'control-z-left' ||
  'control-z-outside' ||
  'control-z-complex' ||
  'control-z-delay' => ZTransformScreen,
  'control-locus-geometry-quadratic' ||
  'control-locus-geometry-cubic' ||
  'control-locus-geometry-zero' ||
  'control-locus-geometry-cancel' ||
  'control-locus-geometry-negative' ||
  'control-locus-geometry-distinct' => LocusGeometryScreen,
  'control-locus-quadratic' ||
  'control-locus-cubic' ||
  'control-locus-boundary' ||
  'control-locus-right' ||
  'control-locus-origin' => RootLocusScreen,
  'control-margins-wrapped' ||
  'control-margins-regular' ||
  'control-margins-critical' ||
  'control-margins-multiple' ||
  'control-margins-tangent' ||
  'control-margins-allpass' ||
  'control-margins-axis-pole' => MarginScreen,
  'control-resonance-rc' ||
  'control-resonance-peak' ||
  'control-resonance-allpass' ||
  'control-resonance-zero-dc' ||
  'control-resonance-pole' ||
  'control-resonance-notch' ||
  'control-resonance-tangent' => ResonanceScreen,
  'control-criterion-stable' ||
  'control-criterion-unstable' ||
  'control-criterion-stabilized' ||
  'control-criterion-boundary' ||
  'control-criterion-axis-pole' ||
  'control-criterion-canceled' ||
  'control-criterion-ill-posed' => NyquistCriterionScreen,
  'control-nyquist-semicircle' ||
  'control-nyquist-integrator' ||
  'control-nyquist-critical' ||
  'control-nyquist-pole' ||
  'control-nyquist-cancel' => NyquistScreen,
  'control-crossover-none' ||
  'control-crossover-tangent' ||
  'control-crossover-multiple' ||
  'control-crossover-phase' ||
  'control-bode-rc' ||
  'control-bode-integrator' ||
  'control-bode-all-pass' ||
  'control-bode-axis-pole' ||
  'control-bode-cancel' => FrequencyResponseScreen,
  'control-routh-stable' ||
  'control-routh-unstable' ||
  'control-routh-zero-pivot' ||
  'control-routh-zero-row' ||
  'control-routh-origin' => RouthStabilityScreen,
  'control-block-series' ||
  'control-block-parallel' ||
  'control-block-negative' ||
  'control-block-positive' ||
  'control-block-cancel' => BlockAlgebraScreen,
  'control-performance-first' ||
  'control-performance-under' ||
  'control-performance-critical' ||
  'control-performance-over' => StepPerformanceScreen,
  'control-transfer-first' ||
  'control-transfer-second' ||
  'control-transfer-impulse' ||
  'control-transfer-cancellation' ||
  'control-transfer-free' => TransferResponseScreen,
  'control-state-stable' ||
  'control-state-center' ||
  'control-state-discrete' ||
  'control-state-jordan' => ControlStateScreen,
  'matrix-eliminate-unique' ||
  'matrix-eliminate-infinite' ||
  'matrix-eliminate-inconsistent' ||
  'matrix-eliminate-inverse' => MatrixEliminationScreen,
  'scatter' || 'scatter-shifted' => DataStudyScreen,
  _ => FormulaVisualizationScreen,
};
Finder saveButton(Type type) {
  if (type == FormulaVisualizationScreen)
    return find.byTooltip('Save visualization to notebook');
  if (type == VectorStudyScreen)
    return find.byKey(const ValueKey('save-vector-study'));
  if (type == ChemicalCompositionScreen || type == ConcentrationStudyScreen)
    return find.byKey(const ValueKey('save-chemistry-study'));
  return find.byKey(const ValueKey('save-experiment-study'));
}

void main() {
  for (final e in VisualizationCatalog.entries) {
    testWidgets(
      'catalog ${e.id}: actual notebook open, save, reopen and report',
      (t) async {
        t.view.physicalSize = const Size(360, 760);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.resetPhysicalSize);
        addTearDown(t.view.resetDevicePixelRatio);
        final pins = <SavedFormulaPin>[], reports = <StudySection>[];
        Future<void> capture(String payload) async {
          pins.add(
            SavedFormulaPin(
              id: 'p${pins.length}',
              payload: payload,
              createdAt: DateTime.utc(2026, 12, 25),
            ),
          );
        }

        await t.pumpWidget(
          MaterialApp(
            home: VisualStudyLibraryScreen(
              noteTitle: 'Study notebook',
              initialText: e.example,
              load: () async => List.of(pins),
              save: (s) => capture(s.encode()),
              saveVector: (s) => capture(s.encode()),
              saveChemistry: (s) => capture(s.encode()),
              saveExperiment: (s) => capture(s.encode()),
              remove: (id) async => pins.removeWhere((p) => p.id == id),
              onAddReport: (s) async => reports.add(s),
            ),
          ),
        );
        await t.pumpAndSettle();
        Future<void> tap(Finder f) async {
          await reveal(t, f);
          await t.tap(f);
          await t.pumpAndSettle();
        }

        await tap(find.text('New visualization'));
        await tap(find.byKey(const ValueKey('visualize-submit')));
        final type = expectedScreen(e.id);
        expect(find.byType(type), findsOneWidget);
        expect(t.takeException(), isNull);
        if (!e.saveable) {
          expect(
            type,
            e.id == 'dc-circuit' ? DcCircuitScreen : ScienceLabScreen,
          );
          for (final key in [
            'save-vector-study',
            'save-chemistry-study',
            'save-experiment-study',
          ]) {
            expect(find.byKey(ValueKey(key)), findsNothing);
          }
          expect(
            find.byTooltip('Save visualization to notebook'),
            findsNothing,
          );
          expect(pins, isEmpty);
          return;
        }
        expect(type, isNot(ScienceLabScreen));
        await tap(saveButton(type));
        expect(pins, hasLength(1), reason: e.id);
        final first = pins.single;
        final decoded = SavedStudyEntry.fromPin(first);
        expect(decoded.available, true, reason: '${e.id}: ${first.payload}');
        expect(decoded.subject.name, e.subject.name, reason: e.id);
        expect(jsonDecode(first.payload)['source'], e.example);
        final report = StudyReport.fromEntry(decoded)!;
        expect(report.evidence, contains(e.example));
        expect(
          report.section('My observation').text,
          endsWith('My observation'),
        );
        await t.pageBack();
        await t.pumpAndSettle();
        await t.pageBack();
        await t.pumpAndSettle();
        final tile = find.descendant(
          of: find.byKey(const ValueKey('saved-study-p0')),
          matching: find.byType(ListTile),
        );
        await tap(tile);
        expect(find.byType(type), findsOneWidget);
        await tap(saveButton(type));
        expect(pins, hasLength(2));
        expect(
          pins.last.payload,
          first.payload,
          reason: '${e.id} default snapshot must round-trip unchanged',
        );
        await t.pageBack();
        await t.pumpAndSettle();
        await tap(find.byKey(const ValueKey('study-report-p0')));
        expect(find.byKey(const ValueKey('report-reflection')), findsOneWidget);
        await t.enterText(
          find.byKey(const ValueKey('report-reflection')),
          'My observation',
        );
        t.testTextInput.hide();
        await t.pumpAndSettle();
        await tap(find.byKey(const ValueKey('save-study-report')));
        expect(reports, hasLength(1));
        expect(reports.single.text, report.section('My observation').text);
        expect(pins.first.payload, first.payload);
        expect(t.takeException(), isNull);
      },
    );
  }
  // A representative of each subject at increased text scale and tablet width.
  for (final id in [
    'weight',
    'rc',
    'dilution',
    'enzyme',
    'reciprocal',
    'scatter-shifted',
    'scatter',
    'uncertainty-product',
    'matrix-transform',
    'matrix-eliminate-unique',
    'control-state-stable',
    'control-transfer-first',
    'control-performance-under',
    'control-block-negative',
    'control-bode-rc',
    'control-crossover-multiple',
    'control-nyquist-critical',
    'control-criterion-canceled',
    'control-resonance-notch',
    'ml-ridge-shrink',
    'ml-calibration-confidence',
    'ml-logistic-balanced',
    'ml-ranking-tie',
    'ml-classification-mixed',
    'math-gradient-anisotropic',
    'stats-weighted-reversal',
    'stats-interval-balanced',
    'stats-sampling-die',
    'stats-joint-uncorrelated',
    'control-sampling-outside',
    'control-schur-repeated',
    'control-difference-cancel',
    'control-z-left',
    'control-locus-geometry-distinct',
    'control-locus-boundary',
    'control-margins-regular',
    'control-routh-zero-row',
  ]) {
    for (final size in [const Size(360, 760), const Size(800, 1000)]) {
      testWidgets(
        'responsive catalog $id at ${size.width.toInt()} with larger text',
        (t) async {
          t.view.physicalSize = size;
          t.view.devicePixelRatio = 1;
          addTearDown(t.view.resetPhysicalSize);
          addTearDown(t.view.resetDevicePixelRatio);
          final e = VisualizationCatalog.entries.singleWhere((e) => e.id == id);
          final pins = <SavedFormulaPin>[];
          Future<void> capture(String payload) async {
            pins.add(
              SavedFormulaPin(
                id: 'p',
                payload: payload,
                createdAt: DateTime.utc(2026, 12, 25),
              ),
            );
          }

          await t.pumpWidget(
            MaterialApp(
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(1.3)),
                child: child!,
              ),
              home: VisualStudyLibraryScreen(
                noteTitle: 'Study notebook',
                initialText: e.example,
                load: () async => List.of(pins),
                save: (s) => capture(s.encode()),
                saveVector: (s) => capture(s.encode()),
                saveChemistry: (s) => capture(s.encode()),
                saveExperiment: (s) => capture(s.encode()),
                remove: (_) async {},
              ),
            ),
          );
          await t.pumpAndSettle();
          Future<void> tap(Finder f) async {
            await reveal(t, f);
            await t.tap(f);
            await t.pumpAndSettle();
          }

          await tap(find.text('New visualization'));
          await tap(find.byKey(const ValueKey('visualize-submit')));
          expect(find.byType(expectedScreen(id)), findsOneWidget);
          expect(t.takeException(), isNull);
          await tap(saveButton(expectedScreen(id)));
          expect(pins, hasLength(1));
          expect(t.takeException(), isNull);
        },
      );
    }
  }
}
