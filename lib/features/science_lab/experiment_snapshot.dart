import 'dart:convert';

import '../biology/diffusion_study.dart';
import '../study/data_analysis/data_study.dart';
import '../study/data_analysis/data_csv_import.dart';
import 'spring_oscillator.dart';
import 'rc_charge_study.dart';
import 'ideal_gas_study.dart';
import 'ph_study.dart';
import 'binomial_study.dart';
import 'integral_snapshot.dart';
import 'solve_snapshot.dart';
import 'practice_attempt_snapshot.dart';
import 'kinetics_study.dart';
import 'thermal_study.dart';
import 'wave_superposition.dart';
import 'unit_conversion.dart';
import 'measurement_uncertainty.dart';
import 'written_measurement_problem.dart';
import 'arithmetic_study.dart';
import 'written_math_problem.dart';
import 'fraction_study.dart';
import 'geometry_study.dart';
import 'numeracy_study.dart';
import 'category_counts.dart';
import 'vector_span_study.dart';
import 'matrix_study.dart';
import 'matrix_elimination.dart';
import 'control_state_study.dart';
import 'transfer_response_study.dart';
import 'step_performance_study.dart';
import 'block_algebra_study.dart';
import 'root_locus_study.dart';
import 'locus_geometry_study.dart';
import 'z_transform_study.dart';
import 'difference_equation_study.dart';
import 'unit_circle_study.dart';
import 'rc_sampling_study.dart';
import 'joint_probability_study.dart';
import 'ridge_regression_study.dart';
import 'probability_calibration_study.dart';
import 'logistic_training_study.dart';
import 'ranking_curves_study.dart';
import 'binary_classification_study.dart';
import 'gradient_descent_study.dart';
import 'weighted_comparison_study.dart';
import 'binomial_interval_study.dart';
import 'sampling_distribution_study.dart';
import 'routh_stability_study.dart';
import 'frequency_response_study.dart';
import 'nyquist_criterion_study.dart';
import 'frequency_crossover_study.dart';
import '../biology/enzyme_study.dart';

/// Source and exact learner inputs only. No recorded outputs or executable code.
class ExperimentSnapshot {
  const ExperimentSnapshot._({
    required this.source,
    this.diffusion,
    this.spring,
    this.rc,
    this.gas,
    this.ph,
    this.binomial,
    this.integral,
    this.solve,
    this.practice,
    this.kinetics,
    this.enzyme,
    this.thermal,
    this.waves,
    this.units,
    this.uncertainty,
    this.arithmetic,
    this.fractions,
    this.geometry,
    this.numeracy,
    this.categoryCounts,
    this.vectorSpan,
    this.matrix,
    this.elimination,
    this.controlState,
    this.transferResponse,
    this.stepPerformance,
    this.blockAlgebra,
    this.frequencyResponse,
    this.rootLocus,
    this.locusGeometry,
    this.zTransform,
    this.differenceEquation,
    this.unitCircle,
    this.rcSampling,
    this.jointProbability,
    this.ridgeRegression,
    this.probabilityCalibration,
    this.logisticTraining,
    this.rankingCurves,
    this.binaryClassification,
    this.gradientDescent,
    this.weightedComparison,
    this.binomialInterval,
    this.samplingDistribution,
    this.routhStability,
    this.probe,
    this.gasAxis,
    this.fraction,
    this.phase,
    this.step,
    this.pairs,
    this.xLabel,
    this.yLabel,
    this.showFit,
    this.csvHeader,
  });

  static const maxPayloadLength = 12000;
  // Only the explicitly bounded vector span format may exceed the older
  // experiment payload limit. Every other worksheet keeps its existing cap.
  static const maxAcceptedPayloadLength = VectorSpanStudy.maxSnapshotLength;
  final String source;
  final DiffusionStudy? diffusion;
  final SpringOscillator? spring;
  final RcChargeStudy? rc;
  final IdealGasStudy? gas;
  final PhStudy? ph;
  final BinomialStudy? binomial;
  final IntegralStudySnapshot? integral;
  final SolveStudySnapshot? solve;
  final PracticeAttemptSnapshot? practice;
  final KineticsStudy? kinetics;
  final EnzymeStudy? enzyme;
  final ThermalStudy? thermal;
  final WaveSuperposition? waves;
  final UnitConversion? units;
  final MeasurementUncertainty? uncertainty;
  final ArithmeticStudy? arithmetic;
  final FractionStudy? fractions;
  final GeometryStudy? geometry;
  final NumeracyStudy? numeracy;
  final CategoryCounts? categoryCounts;
  final VectorSpanStudy? vectorSpan;
  final MatrixStudy? matrix;
  final MatrixElimination? elimination;
  final ControlStateStudy? controlState;
  final TransferResponseStudy? transferResponse;
  final StepPerformanceStudy? stepPerformance;
  final BlockAlgebraStudy? blockAlgebra;
  final FrequencyResponseStudy? frequencyResponse;
  final RootLocusStudy? rootLocus;
  final LocusGeometryStudy? locusGeometry;
  final ZTransformStudy? zTransform;
  final DifferenceEquationStudy? differenceEquation;
  final UnitCircleStudy? unitCircle;
  final RcSamplingStudy? rcSampling;
  final JointProbabilityStudy? jointProbability;
  final RidgeRegressionStudy? ridgeRegression;
  final ProbabilityCalibrationStudy? probabilityCalibration;
  final LogisticTrainingStudy? logisticTraining;
  final RankingCurvesStudy? rankingCurves;
  final BinaryClassificationStudy? binaryClassification;
  final GradientDescentStudy? gradientDescent;
  final WeightedComparisonStudy? weightedComparison;
  final BinomialIntervalStudy? binomialInterval;
  final SamplingDistributionStudy? samplingDistribution;
  final RouthStabilityStudy? routhStability;
  final double? probe;
  final GasAxis? gasAxis;
  final double? fraction;
  final double? phase;
  final int? step;
  final String? pairs, xLabel, yLabel;
  final bool? showFit;
  // Non-null means source contains reviewed raw CSV, not legacy pair syntax.
  final bool? csvHeader;
  bool get isDiffusion => diffusion != null;
  bool get isSpring => spring != null;
  bool get isRc => rc != null;
  bool get isGas => gas != null;
  bool get isPh => ph != null;
  bool get isBinomial => binomial != null;
  bool get isIntegral => integral != null;
  bool get isSolve => solve != null;
  bool get isPractice => practice != null;
  bool get isKinetics => kinetics != null;
  bool get isEnzyme => enzyme != null;
  bool get isThermal => thermal != null;
  bool get isWaves => waves != null;
  bool get isUnits => units != null;
  bool get isGeometry => geometry != null;
  bool get isNumeracy => numeracy != null;
  bool get isCategoryCounts => categoryCounts != null;
  bool get isVectorSpan => vectorSpan != null;
  bool get isMatrix => matrix != null;
  bool get isElimination => elimination != null;
  bool get isControlState => controlState != null;
  bool get isTransferResponse => transferResponse != null;
  bool get isStepPerformance => stepPerformance != null;
  bool get isBlockAlgebra => blockAlgebra != null;
  bool get isFrequencyResponse => frequencyResponse != null;
  bool get isRidgeRegression => ridgeRegression != null;
  bool get isProbabilityCalibration => probabilityCalibration != null;
  bool get isLogisticTraining => logisticTraining != null;
  bool get isRankingCurves => rankingCurves != null;
  bool get isBinaryClassification => binaryClassification != null;
  bool get isGradientDescent => gradientDescent != null;
  bool get isWeightedComparison => weightedComparison != null;
  bool get isBinomialInterval => binomialInterval != null;
  bool get isSamplingDistribution => samplingDistribution != null;
  bool get isJointProbability => jointProbability != null;
  bool get isRcSampling => rcSampling != null;
  bool get isUnitCircle => unitCircle != null;
  bool get isDifferenceEquation => differenceEquation != null;
  bool get isZTransform => zTransform != null;
  bool get isLocusGeometry => locusGeometry != null;
  bool get isRootLocus => rootLocus != null;
  bool get isRouthStability => routhStability != null;
  bool get isFractions => fractions != null;
  bool get isArithmetic => arithmetic != null;
  bool get isUncertainty => uncertainty != null;

  factory ExperimentSnapshot.frequencyResponse({
    required String source,
    required FrequencyResponseStudy study,
  }) => ExperimentSnapshot.decode(
    ExperimentSnapshot._(source: source, frequencyResponse: study).encode(),
  );

  factory ExperimentSnapshot.ridgeRegression({
    required String source,
    required RidgeRegressionStudy study,
  }) => ExperimentSnapshot.decode(
    ExperimentSnapshot._(source: source, ridgeRegression: study).encode(),
  );

  factory ExperimentSnapshot.probabilityCalibration({
    required String source,
    required ProbabilityCalibrationStudy study,
  }) => ExperimentSnapshot.decode(
    ExperimentSnapshot._(
      source: source,
      probabilityCalibration: study,
    ).encode(),
  );

  factory ExperimentSnapshot.logisticTraining({
    required String source,
    required LogisticTrainingStudy study,
  }) => ExperimentSnapshot.decode(
    ExperimentSnapshot._(source: source, logisticTraining: study).encode(),
  );

  factory ExperimentSnapshot.rankingCurves({
    required String source,
    required RankingCurvesStudy study,
  }) => ExperimentSnapshot.decode(
    ExperimentSnapshot._(source: source, rankingCurves: study).encode(),
  );

  factory ExperimentSnapshot.binaryClassification({
    required String source,
    required BinaryClassificationStudy study,
  }) => ExperimentSnapshot.decode(
    ExperimentSnapshot._(source: source, binaryClassification: study).encode(),
  );

  factory ExperimentSnapshot.gradientDescent({
    required String source,
    required GradientDescentStudy study,
  }) => ExperimentSnapshot.decode(
    ExperimentSnapshot._(source: source, gradientDescent: study).encode(),
  );

  factory ExperimentSnapshot.weightedComparison({
    required String source,
    required WeightedComparisonStudy study,
  }) => ExperimentSnapshot.decode(
    ExperimentSnapshot._(source: source, weightedComparison: study).encode(),
  );

  factory ExperimentSnapshot.binomialInterval({
    required String source,
    required BinomialIntervalStudy study,
  }) => ExperimentSnapshot.decode(
    ExperimentSnapshot._(source: source, binomialInterval: study).encode(),
  );

  factory ExperimentSnapshot.samplingDistribution({
    required String source,
    required SamplingDistributionStudy study,
  }) => ExperimentSnapshot.decode(
    ExperimentSnapshot._(source: source, samplingDistribution: study).encode(),
  );

  factory ExperimentSnapshot.jointProbability({
    required String source,
    required JointProbabilityStudy study,
  }) => ExperimentSnapshot.decode(
    ExperimentSnapshot._(source: source, jointProbability: study).encode(),
  );

  factory ExperimentSnapshot.rcSampling({
    required String source,
    required RcSamplingStudy study,
  }) => ExperimentSnapshot.decode(
    ExperimentSnapshot._(source: source, rcSampling: study).encode(),
  );

  factory ExperimentSnapshot.unitCircle({
    required String source,
    required UnitCircleStudy study,
  }) => ExperimentSnapshot.decode(
    ExperimentSnapshot._(source: source, unitCircle: study).encode(),
  );

  factory ExperimentSnapshot.differenceEquation({
    required String source,
    required DifferenceEquationStudy study,
  }) => ExperimentSnapshot.decode(
    ExperimentSnapshot._(source: source, differenceEquation: study).encode(),
  );

  factory ExperimentSnapshot.zTransform({
    required String source,
    required ZTransformStudy study,
  }) => ExperimentSnapshot.decode(
    ExperimentSnapshot._(source: source, zTransform: study).encode(),
  );

  factory ExperimentSnapshot.locusGeometry({
    required String source,
    required LocusGeometryStudy study,
  }) => ExperimentSnapshot.decode(
    ExperimentSnapshot._(source: source, locusGeometry: study).encode(),
  );

  factory ExperimentSnapshot.rootLocus({
    required String source,
    required RootLocusStudy study,
  }) => ExperimentSnapshot.decode(
    ExperimentSnapshot._(source: source, rootLocus: study).encode(),
  );

  factory ExperimentSnapshot.routhStability({
    required String source,
    required RouthStabilityStudy study,
  }) => ExperimentSnapshot.decode(
    ExperimentSnapshot._(source: source, routhStability: study).encode(),
  );

  factory ExperimentSnapshot.blockAlgebra({
    required String source,
    required BlockAlgebraStudy study,
  }) => ExperimentSnapshot.decode(
    ExperimentSnapshot._(source: source, blockAlgebra: study).encode(),
  );

  factory ExperimentSnapshot.stepPerformance({
    required String source,
    required StepPerformanceStudy study,
  }) => ExperimentSnapshot.decode(
    ExperimentSnapshot._(source: source, stepPerformance: study).encode(),
  );

  factory ExperimentSnapshot.transferResponse({
    required String source,
    required TransferResponseStudy study,
  }) => ExperimentSnapshot.decode(
    ExperimentSnapshot._(source: source, transferResponse: study).encode(),
  );

  factory ExperimentSnapshot.controlState({
    required String source,
    required ControlStateStudy study,
  }) => ExperimentSnapshot.decode(
    ExperimentSnapshot._(source: source, controlState: study).encode(),
  );

  factory ExperimentSnapshot.elimination({
    required String source,
    required MatrixElimination study,
  }) => ExperimentSnapshot.decode(
    ExperimentSnapshot._(source: source, elimination: study).encode(),
  );

  factory ExperimentSnapshot.matrix({
    required String source,
    required MatrixStudy study,
  }) => ExperimentSnapshot.decode(
    ExperimentSnapshot._(source: source, matrix: study).encode(),
  );

  factory ExperimentSnapshot.vectorSpan({
    required String source,
    required VectorSpanStudy study,
  }) => ExperimentSnapshot.decode(
    ExperimentSnapshot._(source: source, vectorSpan: study).encode(),
  );

  factory ExperimentSnapshot.diffusion({
    required String source,
    required DiffusionStudy study,
    required int step,
  }) => ExperimentSnapshot.decode(
    ExperimentSnapshot._(source: source, diffusion: study, step: step).encode(),
  );

  factory ExperimentSnapshot.spring({
    required String source,
    required SpringOscillator study,
    required double phase,
  }) => ExperimentSnapshot.decode(
    ExperimentSnapshot._(source: source, spring: study, phase: phase).encode(),
  );

  factory ExperimentSnapshot.rc({
    required String source,
    required RcChargeStudy study,
    required double fraction,
  }) => ExperimentSnapshot.decode(
    ExperimentSnapshot._(
      source: source,
      rc: study,
      fraction: fraction,
    ).encode(),
  );

  factory ExperimentSnapshot.gas({
    required String source,
    required IdealGasStudy study,
    required GasAxis axis,
  }) => ExperimentSnapshot.decode(
    ExperimentSnapshot._(source: source, gas: study, gasAxis: axis).encode(),
  );

  factory ExperimentSnapshot.ph({
    required String source,
    required PhStudy study,
  }) => ExperimentSnapshot.decode(
    ExperimentSnapshot._(source: source, ph: study).encode(),
  );

  factory ExperimentSnapshot.binomial({
    required String source,
    required BinomialStudy study,
  }) => ExperimentSnapshot.decode(
    ExperimentSnapshot._(source: source, binomial: study).encode(),
  );

  factory ExperimentSnapshot.practice({
    required PracticeAttemptSnapshot study,
  }) => ExperimentSnapshot._(source: study.source, practice: study);

  factory ExperimentSnapshot.solve({required SolveStudySnapshot study}) =>
      ExperimentSnapshot._(source: study.source, solve: study);

  factory ExperimentSnapshot.integral({required IntegralStudySnapshot study}) =>
      ExperimentSnapshot._(source: study.formula.source, integral: study);

  factory ExperimentSnapshot.kinetics({
    required String source,
    required KineticsStudy study,
    required double fraction,
  }) => ExperimentSnapshot.decode(
    ExperimentSnapshot._(
      source: source,
      kinetics: study,
      fraction: fraction,
    ).encode(),
  );

  factory ExperimentSnapshot.categoryCounts({
    required String source,
    required CategoryCounts study,
  }) => ExperimentSnapshot.decode(
    ExperimentSnapshot._(source: source, categoryCounts: study).encode(),
  );

  factory ExperimentSnapshot.numeracy({
    required String source,
    required NumeracyStudy study,
  }) => ExperimentSnapshot.decode(
    ExperimentSnapshot._(source: source, numeracy: study).encode(),
  );

  factory ExperimentSnapshot.geometry({
    required String source,
    required GeometryStudy study,
  }) => ExperimentSnapshot.decode(
    ExperimentSnapshot._(source: source, geometry: study).encode(),
  );

  factory ExperimentSnapshot.fractions({
    required String source,
    required FractionStudy study,
  }) => ExperimentSnapshot.decode(
    ExperimentSnapshot._(source: source, fractions: study).encode(),
  );

  factory ExperimentSnapshot.arithmetic({
    required String source,
    required ArithmeticStudy study,
  }) => ExperimentSnapshot.decode(
    ExperimentSnapshot._(source: source, arithmetic: study).encode(),
  );

  factory ExperimentSnapshot.uncertainty({
    required String source,
    required MeasurementUncertainty study,
  }) => ExperimentSnapshot.decode(
    ExperimentSnapshot._(source: source, uncertainty: study).encode(),
  );

  factory ExperimentSnapshot.units({
    required String source,
    required UnitConversion study,
  }) => ExperimentSnapshot.decode(
    ExperimentSnapshot._(source: source, units: study).encode(),
  );

  factory ExperimentSnapshot.waves({
    required String source,
    required WaveSuperposition study,
    required double fraction,
    required double probe,
  }) => ExperimentSnapshot.decode(
    ExperimentSnapshot._(
      source: source,
      waves: study,
      fraction: fraction,
      probe: probe,
    ).encode(),
  );

  factory ExperimentSnapshot.thermal({
    required String source,
    required ThermalStudy study,
    required double fraction,
  }) => ExperimentSnapshot.decode(
    ExperimentSnapshot._(
      source: source,
      thermal: study,
      fraction: fraction,
    ).encode(),
  );

  factory ExperimentSnapshot.enzyme({
    required String source,
    required EnzymeStudy study,
  }) => ExperimentSnapshot.decode(
    ExperimentSnapshot._(source: source, enzyme: study).encode(),
  );

  factory ExperimentSnapshot.data({
    required String source,
    required String pairs,
    required String xLabel,
    required String yLabel,
    required bool showFit,
    bool? csvHeader,
  }) => ExperimentSnapshot.decode(
    ExperimentSnapshot._(
      source: source,
      pairs: pairs,
      xLabel: xLabel,
      yLabel: yLabel,
      showFit: showFit,
      csvHeader: csvHeader,
    ).encode(),
  );

  String encode() => jsonEncode({
    'version': 1,
    'kind': 'experiment',
    'worksheet': isRidgeRegression
        ? 'ridgeRegression'
        : isProbabilityCalibration
        ? 'probabilityCalibration'
        : isLogisticTraining
        ? 'logisticTraining'
        : isRankingCurves
        ? 'rankingCurves'
        : isBinaryClassification
        ? 'binaryClassification'
        : isGradientDescent
        ? 'gradientDescent'
        : isWeightedComparison
        ? 'weightedComparison'
        : isBinomialInterval
        ? 'binomialInterval'
        : isSamplingDistribution
        ? 'samplingDistribution'
        : isJointProbability
        ? 'jointProbability'
        : isRcSampling
        ? 'rcSampling'
        : isUnitCircle
        ? 'unitCircle'
        : isDifferenceEquation
        ? 'differenceEquation'
        : isZTransform
        ? 'zTransform'
        : isLocusGeometry
        ? 'locusGeometry'
        : isRootLocus
        ? 'rootLocus'
        : isFrequencyResponse
        ? 'frequencyResponse'
        : isRouthStability
        ? 'routhStability'
        : isBlockAlgebra
        ? 'blockAlgebra'
        : isStepPerformance
        ? 'stepPerformance'
        : isTransferResponse
        ? 'transferResponse'
        : isControlState
        ? 'controlState'
        : isElimination
        ? 'elimination'
        : isMatrix
        ? 'matrix'
        : isVectorSpan
        ? 'vectorSpan'
        : isCategoryCounts
        ? 'categoryCounts'
        : isNumeracy
        ? 'numeracy'
        : isGeometry
        ? 'planeGeometry'
        : isFractions
        ? 'fractions'
        : isArithmetic
        ? 'arithmetic'
        : isUncertainty
        ? 'uncertainty'
        : isUnits
        ? 'units'
        : isWaves
        ? 'waves'
        : isThermal
        ? 'thermal'
        : isEnzyme
        ? 'enzyme'
        : isKinetics
        ? 'kinetics'
        : isPractice
        ? (practice!.isPhysics ? 'physicsPractice' : 'algebraPractice')
        : isSolve
        ? 'formulaSolve'
        : isIntegral
        ? 'integral'
        : isDiffusion
        ? 'diffusion'
        : isSpring
        ? 'spring'
        : isRc
        ? 'rc'
        : isGas
        ? 'gas'
        : isPh
        ? 'ph'
        : isBinomial
        ? 'binomial'
        : 'data',
    'source': source,
    if (isRidgeRegression) ...{
      'ridgeRegression': ridgeRegression!.request,
    } else if (isProbabilityCalibration) ...{
      'probabilityCalibration': probabilityCalibration!.request,
    } else if (isLogisticTraining) ...{
      'logisticTraining': logisticTraining!.request,
    } else if (isRankingCurves) ...{
      'rankingCurves': rankingCurves!.request,
    } else if (isBinaryClassification) ...{
      'binaryClassification': binaryClassification!.request,
    } else if (isGradientDescent) ...{
      'gradientDescent': gradientDescent!.request,
    } else if (isWeightedComparison) ...{
      'weightedComparison': weightedComparison!.request,
    } else if (isBinomialInterval) ...{
      'binomialInterval': binomialInterval!.request,
    } else if (isSamplingDistribution) ...{
      'samplingDistribution': samplingDistribution!.request,
    } else if (isJointProbability) ...{
      'jointProbability': jointProbability!.request,
    } else if (isRcSampling) ...{
      'rcSampling': rcSampling!.request,
    } else if (isUnitCircle) ...{
      'unitCircle': unitCircle!.request,
    } else if (isDifferenceEquation) ...{
      'differenceEquation': differenceEquation!.request,
    } else if (isZTransform) ...{
      'zTransform': zTransform!.request,
    } else if (isLocusGeometry) ...{
      'geometryLocus': locusGeometry!.request,
    } else if (isRootLocus) ...{
      'locus': rootLocus!.request,
    } else if (isFrequencyResponse) ...{
      'bode': frequencyResponse!.request,
    } else if (isRouthStability) ...{
      'routh': routhStability!.request,
    } else if (isBlockAlgebra) ...{
      'blocks': blockAlgebra!.request,
    } else if (isStepPerformance) ...{
      'performance': stepPerformance!.request,
    } else if (isTransferResponse) ...{
      'transfer': transferResponse!.request,
    } else if (isControlState) ...{
      'state': controlState!.request,
    } else if (isElimination) ...{
      'elimination': elimination!.request,
    } else if (isMatrix) ...{
      'matrices': matrix!.request,
    } else if (isVectorSpan) ...{
      'vectors': vectorSpan!.request,
    } else if (isCategoryCounts) ...{
      'counts': categoryCounts!.request,
    } else if (isNumeracy) ...{
      'operation': numeracy!.operation.name,
      'a': numeracy!.a,
      'b': numeracy!.b,
      'c': numeracy!.c,
    } else if (isGeometry) ...{
      'shape': geometry!.kind.name,
      'a': geometry!.a.toString(),
      'b': geometry!.b?.toString(),
    } else if (isFractions) ...{
      'operation': fractions!.operation.name,
      'an': fractions!.a.numerator,
      'ad': fractions!.a.denominator,
      'bn': fractions!.b?.numerator,
      'bd': fractions!.b?.denominator,
    } else if (isArithmetic) ...{
      'operation': arithmetic!.operation.name,
      'a': arithmetic!.a,
      'b': arithmetic!.b,
    } else if (isUncertainty) ...{
      'operation': uncertainty!.operation.name,
      'a': uncertainty!.a.toString(),
      'ua': uncertainty!.ua.toString(),
      'unitA': uncertainty!.unitA.name,
      'b': uncertainty!.b.toString(),
      'ub': uncertainty!.ub.toString(),
      'unitB': uncertainty!.unitB.name,
      'rho': uncertainty!.rho.toString(),
    } else if (isUnits) ...{
      'value': units!.value.toString(),
      'fromUnit': units!.from.name,
      'toUnit': units!.to.name,
    } else if (isWaves) ...{
      'amplitudeA': waves!.amplitudeA.toString(),
      'amplitudeB': waves!.amplitudeB.toString(),
      'wavelength': waves!.wavelength.toString(),
      'frequency': waves!.frequency.toString(),
      'phaseDegrees': waves!.phaseDegrees.toString(),
      'fraction': fraction.toString(),
      'probe': probe.toString(),
    } else if (isThermal) ...{
      'initialTemperature': thermal!.initialTemperature.toString(),
      'ambientTemperature': thermal!.ambientTemperature.toString(),
      'rateConstant': thermal!.rateConstant.toString(),
      'duration': thermal!.duration.toString(),
      'fraction': fraction.toString(),
    } else if (isEnzyme) ...{
      'substrate': enzyme!.substrate.toString(),
      'km': enzyme!.km.toString(),
      'vmax': enzyme!.vmax.toString(),
      'range': enzyme!.range.toString(),
    } else if (isKinetics) ...{
      'order': kinetics!.order.number,
      'initialConcentration': kinetics!.initialConcentration.toString(),
      'rateConstant': kinetics!.rateConstant.toString(),
      'duration': kinetics!.duration.toString(),
      'fraction': fraction.toString(),
    } else if (isPractice) ...{
      'practiceVersion': 1,
      'records': practice!.encode(),
    } else if (isSolve) ...{
      'formula': solve!.formula.encode(),
      'unknown': solve!.unknown,
      'target': solve!.target.toString(),
      'lower': solve!.lower.toString(),
      'upper': solve!.upper.toString(),
    } else if (isIntegral) ...{
      'formula': integral!.formula.encode(),
      'start': integral!.start.toString(),
      'end': integral!.end.toString(),
      'rectangles': integral!.rectangles,
    } else if (isDiffusion) ...{
      'left': diffusion!.left.toString(),
      'right': diffusion!.right.toString(),
      'exchange': diffusion!.exchange.toString(),
      'step': step,
    } else if (isSpring) ...{
      'mass': spring!.mass.toString(),
      'stiffness': spring!.stiffness.toString(),
      'amplitude': spring!.amplitude.toString(),
      'phase': phase.toString(),
    } else if (isRc) ...{
      'voltage': rc!.voltage.toString(),
      'resistance': rc!.resistance.toString(),
      'capacitanceUf': rc!.capacitanceUf.toString(),
      'fraction': fraction.toString(),
    } else if (isGas) ...{
      'amount': gas!.amount.toString(),
      'temperature': gas!.temperature.toString(),
      'volume': gas!.volume.toString(),
      'axis': gasAxis!.name,
    } else if (isPh) ...{
      'acidBase': ph!.kind.name,
      'concentration': ph!.concentration.toString(),
      'dilution': ph!.dilution.toString(),
    } else if (isBinomial) ...{
      'trials': binomial!.trials,
      'probability': binomial!.probability.toString(),
      'lower': binomial!.lower,
      'upper': binomial!.upper,
    } else ...{
      'pairs': pairs,
      'xLabel': xLabel,
      'yLabel': yLabel,
      'showFit': showFit,
      if (csvHeader != null) 'csvHeader': csvHeader,
    },
  });

  static ExperimentSnapshot decode(String payload) {
    Never invalid() =>
        throw const FormatException('Unsupported or invalid saved experiment.');
    if (payload.length > maxAcceptedPayloadLength) invalid();
    final data = jsonDecode(payload);
    if (data is! Map<String, dynamic> ||
        data['version'] is! int ||
        data['version'] != 1 ||
        data['kind'] != 'experiment')
      invalid();
    final worksheet = data['worksheet'];
    if (worksheet != 'vectorSpan' && payload.length > maxPayloadLength)
      invalid();
    if (worksheet != 'diffusion' &&
        worksheet != 'data' &&
        worksheet != 'spring' &&
        worksheet != 'rc' &&
        worksheet != 'gas' &&
        worksheet != 'ph' &&
        worksheet != 'binomial' &&
        worksheet != 'integral' &&
        worksheet != 'formulaSolve' &&
        worksheet != 'algebraPractice' &&
        worksheet != 'physicsPractice' &&
        worksheet != 'kinetics' &&
        worksheet != 'enzyme' &&
        worksheet != 'thermal' &&
        worksheet != 'waves' &&
        worksheet != 'units' &&
        worksheet != 'uncertainty' &&
        worksheet != 'arithmetic' &&
        worksheet != 'fractions' &&
        worksheet != 'planeGeometry' &&
        worksheet != 'numeracy' &&
        worksheet != 'categoryCounts' &&
        worksheet != 'vectorSpan' &&
        worksheet != 'matrix' &&
        worksheet != 'elimination' &&
        worksheet != 'controlState' &&
        worksheet != 'transferResponse' &&
        worksheet != 'stepPerformance' &&
        worksheet != 'blockAlgebra' &&
        worksheet != 'frequencyResponse' &&
        worksheet != 'ridgeRegression' &&
        worksheet != 'probabilityCalibration' &&
        worksheet != 'logisticTraining' &&
        worksheet != 'rankingCurves' &&
        worksheet != 'binaryClassification' &&
        worksheet != 'gradientDescent' &&
        worksheet != 'weightedComparison' &&
        worksheet != 'binomialInterval' &&
        worksheet != 'samplingDistribution' &&
        worksheet != 'jointProbability' &&
        worksheet != 'rcSampling' &&
        worksheet != 'unitCircle' &&
        worksheet != 'differenceEquation' &&
        worksheet != 'zTransform' &&
        worksheet != 'locusGeometry' &&
        worksheet != 'rootLocus' &&
        worksheet != 'routhStability')
      invalid();
    final common = {
      'version',
      'kind',
      'worksheet',
      'source',
      if (worksheet == 'ridgeRegression') ...{
        'ridgeRegression',
      } else if (worksheet == 'probabilityCalibration') ...{
        'probabilityCalibration',
      } else if (worksheet == 'logisticTraining') ...{
        'logisticTraining',
      } else if (worksheet == 'rankingCurves') ...{
        'rankingCurves',
      } else if (worksheet == 'binaryClassification') ...{
        'binaryClassification',
      } else if (worksheet == 'gradientDescent') ...{
        'gradientDescent',
      } else if (worksheet == 'weightedComparison') ...{
        'weightedComparison',
      } else if (worksheet == 'binomialInterval') ...{
        'binomialInterval',
      } else if (worksheet == 'samplingDistribution') ...{
        'samplingDistribution',
      } else if (worksheet == 'jointProbability') ...{
        'jointProbability',
      } else if (worksheet == 'rcSampling') ...{
        'rcSampling',
      } else if (worksheet == 'unitCircle') ...{
        'unitCircle',
      } else if (worksheet == 'differenceEquation') ...{
        'differenceEquation',
      } else if (worksheet == 'zTransform') ...{
        'zTransform',
      } else if (worksheet == 'locusGeometry') ...{
        'geometryLocus',
      } else if (worksheet == 'rootLocus') ...{
        'locus',
      } else if (worksheet == 'frequencyResponse') ...{
        'bode',
      } else if (worksheet == 'routhStability') ...{
        'routh',
      } else if (worksheet == 'blockAlgebra') ...{
        'blocks',
      } else if (worksheet == 'stepPerformance') ...{
        'performance',
      } else if (worksheet == 'transferResponse') ...{
        'transfer',
      } else if (worksheet == 'controlState') ...{
        'state',
      } else if (worksheet == 'elimination') ...{
        'elimination',
      } else if (worksheet == 'matrix') ...{
        'matrices',
      } else if (worksheet == 'vectorSpan') ...{
        'vectors',
      } else if (worksheet == 'categoryCounts') ...{
        'counts',
      } else if (worksheet == 'numeracy') ...{
        'operation',
        'a',
        'b',
        'c',
      } else if (worksheet == 'planeGeometry') ...{
        'shape',
        'a',
        'b',
      } else if (worksheet == 'fractions') ...{
        'operation',
        'an',
        'ad',
        'bn',
        'bd',
      } else if (worksheet == 'arithmetic') ...{
        'operation',
        'a',
        'b',
      } else if (worksheet == 'uncertainty') ...{
        'operation',
        'a',
        'ua',
        'unitA',
        'b',
        'ub',
        'unitB',
        'rho',
      } else if (worksheet == 'units') ...{
        'value',
        'fromUnit',
        'toUnit',
      } else if (worksheet == 'waves') ...{
        'amplitudeA',
        'amplitudeB',
        'wavelength',
        'frequency',
        'phaseDegrees',
        'fraction',
        'probe',
      } else if (worksheet == 'thermal') ...{
        'initialTemperature',
        'ambientTemperature',
        'rateConstant',
        'duration',
        'fraction',
      } else if (worksheet == 'enzyme') ...{
        'substrate',
        'km',
        'vmax',
        'range',
      } else if (worksheet == 'kinetics') ...{
        'order',
        'initialConcentration',
        'rateConstant',
        'duration',
        'fraction',
      } else if (worksheet == 'algebraPractice' ||
          worksheet == 'physicsPractice') ...{
        'practiceVersion',
        'records',
      } else if (worksheet == 'formulaSolve') ...{
        'formula',
        'unknown',
        'target',
        'lower',
        'upper',
      } else if (worksheet == 'integral') ...{
        'formula',
        'start',
        'end',
        'rectangles',
      } else if (worksheet == 'diffusion') ...{
        'left',
        'right',
        'exchange',
        'step',
      } else if (worksheet == 'spring') ...{
        'mass',
        'stiffness',
        'amplitude',
        'phase',
      } else if (worksheet == 'rc') ...{
        'voltage',
        'resistance',
        'capacitanceUf',
        'fraction',
      } else if (worksheet == 'gas') ...{
        'amount',
        'temperature',
        'volume',
        'axis',
      } else if (worksheet == 'ph') ...{
        'acidBase',
        'concentration',
        'dilution',
      } else if (worksheet == 'binomial') ...{
        'trials',
        'probability',
        'lower',
        'upper',
      } else ...{
        'pairs',
        'xLabel',
        'yLabel',
        'showFit',
        if (data.containsKey('csvHeader')) 'csvHeader',
      },
    };
    if (common.length != data.length || !data.keys.every(common.contains))
      invalid();
    final source = data['source'];
    if (source is! String) invalid();
    final csv = worksheet == 'data' && data.containsKey('csvHeader');
    if (source.length >
        (worksheet == 'ridgeRegression'
            ? RidgeRegressionStudy.maxSourceLength
            : worksheet == 'probabilityCalibration'
            ? ProbabilityCalibrationStudy.maxSourceLength
            : worksheet == 'logisticTraining'
            ? LogisticTrainingStudy.maxSourceLength
            : worksheet == 'rankingCurves'
            ? RankingCurvesStudy.maxSourceLength
            : worksheet == 'binaryClassification'
            ? BinaryClassificationStudy.maxSourceLength
            : worksheet == 'gradientDescent'
            ? GradientDescentStudy.maxSourceLength
            : worksheet == 'weightedComparison'
            ? WeightedComparisonStudy.maxSourceLength
            : worksheet == 'binomialInterval'
            ? BinomialIntervalStudy.maxSourceLength
            : worksheet == 'samplingDistribution'
            ? SamplingDistributionStudy.maxSourceLength
            : worksheet == 'jointProbability'
            ? JointProbabilityStudy.maxSourceLength
            : worksheet == 'rcSampling'
            ? RcSamplingStudy.maxSourceLength
            : worksheet == 'unitCircle'
            ? UnitCircleStudy.maxSourceLength
            : worksheet == 'differenceEquation'
            ? DifferenceEquationStudy.maxSourceLength
            : worksheet == 'zTransform'
            ? ZTransformStudy.maxSourceLength
            : worksheet == 'locusGeometry'
            ? LocusGeometryStudy.maxSourceLength
            : worksheet == 'rootLocus'
            ? RootLocusStudy.maxSourceLength
            : worksheet == 'frequencyResponse'
            ? FrequencyResponseStudy.maxSourceLength
            : worksheet == 'routhStability'
            ? RouthStabilityStudy.maxSourceLength
            : worksheet == 'blockAlgebra'
            ? BlockAlgebraStudy.maxSourceLength
            : worksheet == 'stepPerformance'
            ? StepPerformanceStudy.maxSourceLength
            : worksheet == 'transferResponse'
            ? TransferResponseStudy.maxSourceLength
            : worksheet == 'controlState'
            ? ControlStateStudy.maxSourceLength
            : worksheet == 'elimination'
            ? MatrixElimination.maxSourceLength
            : worksheet == 'matrix'
            ? MatrixStudy.maxSourceLength
            : worksheet == 'vectorSpan'
            ? VectorSpanStudy.maxSourceLength
            : csv
            ? DataCsvImport.maxChars
            : 512))
      invalid();
    if (csv && data['csvHeader'] is! bool) invalid();
    double number(String key) {
      final raw = data[key];
      if (raw is! String || raw.length > 32) invalid();
      final v = double.tryParse(raw);
      if (v == null || !v.isFinite || v.toString() != raw) invalid();
      return v;
    }

    if (worksheet == 'ridgeRegression') {
      RidgeRegressionStudy.parse(source);
      final raw = data['ridgeRegression'];
      if (raw is! String) invalid();
      final study = RidgeRegressionStudy.parse(raw);
      if (study.request != raw) invalid();
      return ExperimentSnapshot._(source: source, ridgeRegression: study);
    }
    if (worksheet == 'probabilityCalibration') {
      ProbabilityCalibrationStudy.parse(source);
      final raw = data['probabilityCalibration'];
      if (raw is! String) invalid();
      final study = ProbabilityCalibrationStudy.parse(raw);
      if (study.request != raw) invalid();
      return ExperimentSnapshot._(
        source: source,
        probabilityCalibration: study,
      );
    }
    if (worksheet == 'logisticTraining') {
      LogisticTrainingStudy.parse(source);
      final raw = data['logisticTraining'];
      if (raw is! String) invalid();
      final study = LogisticTrainingStudy.parse(raw);
      if (study.request != raw) invalid();
      return ExperimentSnapshot._(source: source, logisticTraining: study);
    }
    if (worksheet == 'rankingCurves') {
      RankingCurvesStudy.parse(source);
      final raw = data['rankingCurves'];
      if (raw is! String) invalid();
      final study = RankingCurvesStudy.parse(raw);
      if (study.request != raw) invalid();
      return ExperimentSnapshot._(source: source, rankingCurves: study);
    }
    if (worksheet == 'binaryClassification') {
      BinaryClassificationStudy.parse(source);
      final raw = data['binaryClassification'];
      if (raw is! String) invalid();
      final study = BinaryClassificationStudy.parse(raw);
      if (study.request != raw) invalid();
      return ExperimentSnapshot._(source: source, binaryClassification: study);
    }
    if (worksheet == 'gradientDescent') {
      GradientDescentStudy.parse(source);
      final raw = data['gradientDescent'];
      if (raw is! String) invalid();
      final study = GradientDescentStudy.parse(raw);
      if (study.request != raw) invalid();
      return ExperimentSnapshot._(source: source, gradientDescent: study);
    }
    if (worksheet == 'weightedComparison') {
      WeightedComparisonStudy.parse(source);
      final raw = data['weightedComparison'];
      if (raw is! String) invalid();
      final study = WeightedComparisonStudy.parse(raw);
      if (study.request != raw) invalid();
      return ExperimentSnapshot._(source: source, weightedComparison: study);
    }
    if (worksheet == 'binomialInterval') {
      BinomialIntervalStudy.parse(source);
      final raw = data['binomialInterval'];
      if (raw is! String) invalid();
      final study = BinomialIntervalStudy.parse(raw);
      if (study.request != raw) invalid();
      return ExperimentSnapshot._(source: source, binomialInterval: study);
    }
    if (worksheet == 'samplingDistribution') {
      SamplingDistributionStudy.parse(source);
      final raw = data['samplingDistribution'];
      if (raw is! String) invalid();
      final study = SamplingDistributionStudy.parse(raw);
      if (study.request != raw) invalid();
      return ExperimentSnapshot._(source: source, samplingDistribution: study);
    }
    if (worksheet == 'jointProbability') {
      JointProbabilityStudy.parse(source);
      final raw = data['jointProbability'];
      if (raw is! String) invalid();
      final study = JointProbabilityStudy.parse(raw);
      if (study.request != raw) invalid();
      return ExperimentSnapshot._(source: source, jointProbability: study);
    }
    if (worksheet == 'rcSampling') {
      RcSamplingStudy.parse(source);
      final raw = data['rcSampling'];
      if (raw is! String) invalid();
      final study = RcSamplingStudy.parse(raw);
      if (study.request != raw) invalid();
      return ExperimentSnapshot._(source: source, rcSampling: study);
    }
    if (worksheet == 'unitCircle') {
      UnitCircleStudy.parse(source);
      final raw = data['unitCircle'];
      if (raw is! String) invalid();
      final study = UnitCircleStudy.parse(raw);
      if (study.request != raw) invalid();
      return ExperimentSnapshot._(source: source, unitCircle: study);
    }
    if (worksheet == 'differenceEquation') {
      DifferenceEquationStudy.parse(source);
      final raw = data['differenceEquation'];
      if (raw is! String) invalid();
      final study = DifferenceEquationStudy.parse(raw);
      if (study.request != raw) invalid();
      return ExperimentSnapshot._(source: source, differenceEquation: study);
    }
    if (worksheet == 'zTransform') {
      ZTransformStudy.parse(source);
      final raw = data['zTransform'];
      if (raw is! String) invalid();
      final study = ZTransformStudy.parse(raw);
      if (study.request != raw) invalid();
      return ExperimentSnapshot._(source: source, zTransform: study);
    }
    if (worksheet == 'locusGeometry') {
      LocusGeometryStudy.parse(source);
      final raw = data['geometryLocus'];
      if (raw is! String) invalid();
      final study = LocusGeometryStudy.parse(raw);
      if (study.request != raw) invalid();
      return ExperimentSnapshot._(source: source, locusGeometry: study);
    }
    if (worksheet == 'rootLocus') {
      RootLocusStudy.parse(source);
      final raw = data['locus'];
      if (raw is! String) invalid();
      final study = RootLocusStudy.parse(raw);
      if (study.request != raw) invalid();
      study.analysis;
      study.tracks;
      return ExperimentSnapshot._(source: source, rootLocus: study);
    }
    if (worksheet == 'frequencyResponse') {
      FrequencyResponseStudy.parse(source);
      final raw = data['bode'];
      if (raw is! String) invalid();
      final study = FrequencyResponseStudy.parse(raw);
      if (study.request != raw) invalid();
      study.samples;
      if (FrequencyResponseStudy.isMarginRequest(source))
        MarginAnalysis.compute(study);
      if (FrequencyResponseStudy.isResonanceRequest(source))
        ResonanceAnalysis.compute(study);
      if (FrequencyResponseStudy.isCriterionRequest(source)) {
        final criterion = NyquistCriterionStudy(study);
        criterion.verify();
        criterion.contourIssue;
      }
      return ExperimentSnapshot._(source: source, frequencyResponse: study);
    }
    if (worksheet == 'routhStability') {
      try {
        RouthStabilityStudy.parse(source);
      } on FormatException {
        // Legacy snapshots may contain a rounded-at-boundary original source.
        RouthStabilityStudy.parse(source, legacy: true);
      }
      final raw = data['routh'];
      if (raw is! String) invalid();
      final study = RouthStabilityStudy.parse(raw);
      if (study.request != raw) invalid();
      study.analysis;
      return ExperimentSnapshot._(source: source, routhStability: study);
    }
    if (worksheet == 'blockAlgebra') {
      BlockAlgebraStudy.parse(source);
      final raw = data['blocks'];
      if (raw is! String) invalid();
      final study = BlockAlgebraStudy.parse(raw);
      if (study.request != raw) invalid();
      study.reducedDenominator;
      study.reducedNumerator;
      return ExperimentSnapshot._(source: source, blockAlgebra: study);
    }
    if (worksheet == 'stepPerformance') {
      StepPerformanceStudy.parse(source);
      final raw = data['performance'];
      if (raw is! String) invalid();
      final study = StepPerformanceStudy.parse(raw);
      if (study.request != raw) invalid();
      study.metrics;
      study.plot;
      return ExperimentSnapshot._(source: source, stepPerformance: study);
    }
    if (worksheet == 'transferResponse') {
      TransferResponseStudy.parse(source);
      final raw = data['transfer'];
      if (raw is! String) invalid();
      final study = TransferResponseStudy.parse(raw);
      if (study.request != raw) invalid();
      study.original.poles;
      study.external.poles;
      study.curve;
      return ExperimentSnapshot._(source: source, transferResponse: study);
    }
    if (worksheet == 'controlState') {
      ControlStateStudy.parse(source);
      final raw = data['state'];
      if (raw is! String) invalid();
      final study = ControlStateStudy.parse(raw);
      if (study.request != raw) invalid();
      study.eigenvalues;
      study.trajectory;
      return ExperimentSnapshot._(source: source, controlState: study);
    }
    if (worksheet == 'elimination') {
      MatrixElimination.parse(source);
      final raw = data['elimination'];
      if (raw is! String) invalid();
      final study = MatrixElimination.parse(raw);
      if (study.request != raw) invalid();
      study.analysis;
      return ExperimentSnapshot._(source: source, elimination: study);
    }
    if (worksheet == 'matrix') {
      MatrixStudy.parse(source);
      final matrices = data['matrices'];
      if (matrices is! String) invalid();
      final study = MatrixStudy.parse(matrices);
      if (study.request != matrices) invalid();
      study.result;
      return ExperimentSnapshot._(source: source, matrix: study);
    }
    if (worksheet == 'vectorSpan') {
      VectorSpanStudy.parse(source);
      final vectors = data['vectors'];
      if (vectors is! String) invalid();
      final study = VectorSpanStudy.parse(vectors);
      if (study.request != vectors) invalid();
      // Recompute and verify the exact elimination on validation; never
      // persist a claimed rank, membership result or orthogonal basis.
      study.analysis;
      return ExperimentSnapshot._(source: source, vectorSpan: study);
    }
    if (worksheet == 'categoryCounts') {
      CategoryCounts.parse(source);
      final counts = data['counts'];
      if (counts is! String) invalid();
      final study = CategoryCounts.parse(counts);
      if (study.request != counts) invalid();
      return ExperimentSnapshot._(source: source, categoryCounts: study);
    }
    if (worksheet == 'numeracy') {
      final original =
          WrittenMathProblem.tryParse(source)?.numeracy ??
          NumeracyStudy.parse(source);
      final op = NumeracyOperation.values
          .where((v) => v.name == data['operation'])
          .firstOrNull;
      final a = data['a'], b = data['b'], c = data['c'];
      if (op == null ||
          op != original.operation ||
          a is! String ||
          b is! String ||
          (c != null && c is! String))
        invalid();
      return ExperimentSnapshot._(
        source: source,
        numeracy: NumeracyStudy(operation: op, a: a, b: b, c: c as String?),
      );
    }
    if (worksheet == 'planeGeometry') {
      GeometryStudy.parse(source);
      final shape = GeometryKind.values
          .where((v) => v.name == data['shape'])
          .firstOrNull;
      if (shape == null) invalid();
      final requiresB =
          shape == GeometryKind.rectangle ||
          shape == GeometryKind.rightTriangle;
      if (!requiresB && data['b'] != null) invalid();
      return ExperimentSnapshot._(
        source: source,
        geometry: GeometryStudy(
          kind: shape,
          a: number('a'),
          b: requiresB ? number('b') : null,
        ),
      );
    }
    if (worksheet == 'fractions') {
      if (WrittenMathProblem.tryParse(source)?.fractions == null)
        FractionStudy.parse(source);
      final op = FractionOperation.values
          .where((v) => v.name == data['operation'])
          .firstOrNull;
      final an = data['an'], ad = data['ad'], bn = data['bn'], bd = data['bd'];
      if (op == null ||
          an is! int ||
          ad is! int ||
          (op == FractionOperation.show
              ? (bn != null || bd != null)
              : (bn is! int || bd is! int)))
        invalid();
      return ExperimentSnapshot._(
        source: source,
        fractions: FractionStudy(
          operation: op,
          a: StudyFraction(an, ad),
          b: op == FractionOperation.show
              ? null
              : StudyFraction(bn as int, bd as int),
        ),
      );
    }
    if (worksheet == 'arithmetic') {
      if (WrittenMathProblem.tryParse(source)?.arithmetic == null)
        ArithmeticStudy.parse(source);
      final operation = ArithmeticOperation.values
          .where((v) => v.name == data['operation'])
          .firstOrNull;
      final a = data['a'], b = data['b'];
      if (operation == null || a is! int || b is! int) invalid();
      return ExperimentSnapshot._(
        source: source,
        arithmetic: ArithmeticStudy(operation: operation, a: a, b: b),
      );
    }
    if (worksheet == 'uncertainty') {
      if (WrittenMeasurementProblem.tryParse(source)?.uncertainty == null) {
        MeasurementUncertainty.parse(source);
      }
      final operation = UncertaintyOperation.values
          .where((v) => v.name == data['operation'])
          .firstOrNull;
      final unitA = StudyUnit.values
          .where((v) => v.name == data['unitA'])
          .firstOrNull;
      final unitB = StudyUnit.values
          .where((v) => v.name == data['unitB'])
          .firstOrNull;
      if (operation == null || unitA == null || unitB == null) invalid();
      final s = MeasurementUncertainty(
        operation: operation,
        a: number('a'),
        ua: number('ua'),
        unitA: unitA,
        b: number('b'),
        ub: number('ub'),
        unitB: unitB,
        rho: number('rho'),
      );
      return ExperimentSnapshot._(source: source, uncertainty: s);
    }
    if (worksheet == 'units') {
      if (WrittenMeasurementProblem.tryParse(source)?.conversion == null) {
        UnitConversion.parse(source);
      }
      final from = StudyUnit.values
          .where((u) => u.name == data['fromUnit'])
          .firstOrNull;
      final to = StudyUnit.values
          .where((u) => u.name == data['toUnit'])
          .firstOrNull;
      if (from == null || to == null) invalid();
      final conversion = UnitConversion(
        value: number('value'),
        from: from,
        to: to,
      );
      return ExperimentSnapshot._(source: source, units: conversion);
    }
    if (worksheet == 'waves') {
      WaveSuperposition.parse(source);
      final s = WaveSuperposition(
        amplitudeA: number('amplitudeA'),
        amplitudeB: number('amplitudeB'),
        wavelength: number('wavelength'),
        frequency: number('frequency'),
        phaseDegrees: number('phaseDegrees'),
      );
      final f = number('fraction'), p = number('probe');
      s.atFractions(p, f);
      return ExperimentSnapshot._(
        source: source,
        waves: s,
        fraction: f,
        probe: p,
      );
    }
    if (worksheet == 'thermal') {
      ThermalStudy.parse(source);
      final study = ThermalStudy(
        initialTemperature: number('initialTemperature'),
        ambientTemperature: number('ambientTemperature'),
        rateConstant: number('rateConstant'),
        duration: number('duration'),
      );
      final fraction = number('fraction');
      study.atFraction(fraction);
      return ExperimentSnapshot._(
        source: source,
        thermal: study,
        fraction: fraction,
      );
    }
    if (worksheet == 'enzyme') {
      EnzymeStudy.parse(source);
      final study = EnzymeStudy(
        substrate: number('substrate'),
        km: number('km'),
        vmax: number('vmax'),
        range: number('range'),
      );
      return ExperimentSnapshot._(source: source, enzyme: study);
    }
    if (worksheet == 'kinetics') {
      KineticsStudy.parse(source);
      final order = data['order'];
      if (order is! int || order < 0 || order > 2) invalid();
      final study = KineticsStudy(
        order: KineticsOrder.values[order],
        initialConcentration: number('initialConcentration'),
        rateConstant: number('rateConstant'),
        duration: number('duration'),
      );
      final fraction = number('fraction');
      study.atFraction(fraction);
      return ExperimentSnapshot._(
        source: source,
        kinetics: study,
        fraction: fraction,
      );
    }
    if (worksheet == 'algebraPractice' || worksheet == 'physicsPractice') {
      if (data['practiceVersion'] is! int || data['practiceVersion'] != 1)
        invalid();
      return ExperimentSnapshot.practice(
        study: PracticeAttemptSnapshot.decode(
          source,
          data['records'],
          physics: worksheet == 'physicsPractice',
        ),
      );
    }
    if (worksheet == 'formulaSolve') {
      final formula = IntegralStudySnapshot.decodeFormula(data['formula']);
      final unknown = data['unknown'];
      if (unknown is! String) invalid();
      return ExperimentSnapshot.solve(
        study: SolveStudySnapshot.capture(
          formula: formula,
          unknown: unknown,
          question: source == formula.source ? null : source,
          target: number('target'),
          lower: number('lower'),
          upper: number('upper'),
        ),
      );
    }
    if (worksheet == 'integral') {
      final formula = IntegralStudySnapshot.decodeFormula(data['formula']);
      final rectangles = data['rectangles'];
      if (formula.source != source || rectangles is! int) invalid();
      return ExperimentSnapshot.integral(
        study: IntegralStudySnapshot.capture(
          formula: formula,
          start: number('start'),
          end: number('end'),
          rectangles: rectangles,
        ),
      );
    }
    if (worksheet == 'binomial') {
      BinomialStudy.parse(source);
      final n = data['trials'], lower = data['lower'], upper = data['upper'];
      if (n is! int || lower is! int || upper is! int) invalid();
      return ExperimentSnapshot._(
        source: source,
        binomial: BinomialStudy(
          trials: n,
          probability: number('probability'),
          lower: lower,
          upper: upper,
        ),
      );
    }
    if (worksheet == 'ph') {
      PhStudy.parse(source);
      final kind = PhKind.values
          .where((k) => k.name == data['acidBase'])
          .firstOrNull;
      if (kind == null) invalid();
      final study = PhStudy(
        kind: kind,
        concentration: number('concentration'),
        dilution: number('dilution'),
      );
      return ExperimentSnapshot._(source: source, ph: study);
    }
    if (worksheet == 'gas') {
      IdealGasStudy.parse(source);
      final study = IdealGasStudy(
        amount: number('amount'),
        temperature: number('temperature'),
        volume: number('volume'),
      );
      final axis = GasAxis.values
          .where((a) => a.name == data['axis'])
          .firstOrNull;
      if (axis == null) invalid();
      return ExperimentSnapshot._(source: source, gas: study, gasAxis: axis);
    }
    if (worksheet == 'rc') {
      RcChargeStudy.parse(source);
      final study = RcChargeStudy(
        voltage: number('voltage'),
        resistance: number('resistance'),
        capacitanceUf: number('capacitanceUf'),
      );
      final fraction = number('fraction');
      study.at(fraction);
      return ExperimentSnapshot._(
        source: source,
        rc: study,
        fraction: fraction,
      );
    }
    if (worksheet == 'spring') {
      SpringOscillator.parse(source);
      final study = SpringOscillator(
        mass: number('mass'),
        stiffness: number('stiffness'),
        amplitude: number('amplitude'),
      );
      final phase = number('phase');
      study.at(phase);
      return ExperimentSnapshot._(source: source, spring: study, phase: phase);
    }
    if (worksheet == 'diffusion') {
      DiffusionStudy.parse(source);

      final step = data['step'];
      if (step is! int || step < 0 || step > DiffusionStudy.maxStep) invalid();
      return ExperimentSnapshot._(
        source: source,
        step: step,
        diffusion: DiffusionStudy(
          left: number('left'),
          right: number('right'),
          exchange: number('exchange'),
        ),
      );
    }
    final header = csv ? data['csvHeader'] as bool : null;
    if (header != null) {
      DataCsvImport.parse(source, hasHeader: header);
    } else {
      DataStudy.parse(source);
    }
    final pairs = data['pairs'];
    final x = data['xLabel'], y = data['yLabel'];
    final fit = data['showFit'];
    bool label(Object? value) =>
        value is String &&
        value.length <= 160 &&
        !RegExp(r'[\x00-\x1f\x7f]').hasMatch(value);
    if (pairs is! String || !label(x) || !label(y) || fit is! bool) invalid();
    DataStudy.parse(pairs);
    return ExperimentSnapshot._(
      source: source,
      pairs: pairs,
      xLabel: x as String,
      yLabel: y as String,
      showFit: fit,
      csvHeader: header,
    );
  }
}
