import 'algebra_tutor.dart';
import 'physics_tutor.dart';
import 'physics_practice_examples_screen.dart';
import 'algebra_practice_screen.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:swordnote/core/theme/theme.dart';

import '../study/data_analysis/data_study.dart';
import '../study/data_analysis/data_study_screen.dart';
import '../study/data_analysis/data_csv_import.dart';
import '../study/data_analysis/data_csv_import_screen.dart';
import '../study/examples/curriculum_examples_screen.dart';
import '../biology/diffusion_study.dart';
import '../biology/diffusion_study_screen.dart';
import '../biology/energy_transfer_study.dart';
import '../biology/energy_transfer_study_screen.dart';
import '../biology/hardy_weinberg_study.dart';
import '../biology/hardy_weinberg_study_screen.dart';
import '../biology/mark_recapture_study.dart';
import '../biology/mark_recapture_study_screen.dart';
import '../biology/punnett_square_study.dart';
import '../biology/punnett_square_study_screen.dart';
import '../biology/transcription_study.dart';
import '../biology/transcription_study_screen.dart';
import '../biology/mitosis_study.dart';
import '../biology/mitosis_study_screen.dart';
import '../biology/selection_study.dart';
import '../biology/selection_study_screen.dart';
import '../chemistry/titration_study.dart';
import '../chemistry/titration_study_screen.dart';
import '../chemistry/limiting_reactant_study.dart';
import '../chemistry/limiting_reactant_study_screen.dart';
import '../chemistry/moles_study.dart';
import '../chemistry/moles_study_screen.dart';
import '../chemistry/particle_count_study.dart';
import '../chemistry/particle_count_study_screen.dart';
import 'science_lab_screen.dart';
import 'visualization_request.dart';
import 'recognized_candidates.dart';
import 'math_symbol_review_dialog.dart';
import 'written_math_problem.dart';
import 'written_physics_problem.dart';
import 'written_solve_problem.dart';
import 'formula_solve_screen.dart';
import 'written_chemistry_problem.dart';
import 'written_measurement_problem.dart';
import 'formula_engine.dart';
import 'implicit_equation.dart';
import 'implicit_equation_screen.dart';
import 'bangla_numerals.dart';
import 'formula_visualization_screen.dart';
import 'formula_snapshot.dart';
import 'chemical_composition.dart';
import 'chemical_composition_screen.dart';
import 'vector_study.dart';
import 'vector_span_study.dart';
import 'vector_span_screen.dart';
import 'matrix_study.dart';
import 'matrix_study_screen.dart';
import 'matrix_elimination.dart';
import 'matrix_elimination_screen.dart';
import 'control_state_study.dart';
import 'control_state_screen.dart';
import 'transfer_response_study.dart';
import 'transfer_response_screen.dart';
import 'step_performance_study.dart';
import 'step_performance_screen.dart';
import 'block_algebra_study.dart';
import 'block_algebra_screen.dart';
import 'routh_stability_study.dart';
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
import 'ridge_regression_screen.dart';
import 'probability_calibration_screen.dart';
import 'logistic_training_screen.dart';
import 'ranking_curves_screen.dart';
import 'binary_classification_screen.dart';
import 'gradient_descent_screen.dart';
import 'weighted_comparison_screen.dart';
import 'binomial_interval_screen.dart';
import 'sampling_distribution_screen.dart';
import 'joint_probability_screen.dart';
import 'rc_sampling_screen.dart';
import 'unit_circle_screen.dart';
import 'difference_equation_screen.dart';
import 'z_transform_screen.dart';
import 'locus_geometry_screen.dart';
import 'root_locus_screen.dart';
import 'frequency_response_study.dart';
import 'routh_stability_screen.dart';
import 'frequency_response_screen.dart';
import 'nyquist_screen.dart';
import 'nyquist_criterion_screen.dart';
import 'resonance_screen.dart';
import 'margin_screen.dart';
import 'vector_study_screen.dart';
import 'vector_snapshot.dart';
import 'concentration_study.dart';
import 'concentration_study_screen.dart';
import 'chemistry_snapshot.dart';
import 'experiment_snapshot.dart';
import 'spring_oscillator.dart';
import 'spring_oscillator_screen.dart';
import 'rc_charge_study.dart';
import 'dc_circuit_study.dart';
import 'dc_circuit_screen.dart';
import 'rc_charge_study_screen.dart';
import 'visualization_catalog_screen.dart';
import 'ideal_gas_study.dart';
import 'ideal_gas_study_screen.dart';
import 'ph_study.dart';
import 'ph_study_screen.dart';
import 'binomial_study.dart';
import 'binomial_study_screen.dart';
import 'measurement_uncertainty.dart';
import 'arithmetic_study.dart';
import 'fraction_study.dart';
import 'geometry_study.dart';
import 'numeracy_study.dart';
import 'category_counts.dart';
import 'category_counts_screen.dart';
import 'numeracy_study_screen.dart';
import 'geometry_study_screen.dart';
import 'fraction_study_screen.dart';
import 'arithmetic_study_screen.dart';
import 'measurement_uncertainty_screen.dart';
import 'unit_conversion.dart';
import 'unit_conversion_screen.dart';
import 'wave_superposition.dart';
import 'wave_superposition_screen.dart';
import 'thermal_study.dart';
import 'thermal_study_screen.dart';
import 'kinetics_study.dart';
import 'kinetics_study_screen.dart';
import '../biology/enzyme_study.dart';
import '../biology/enzyme_study_screen.dart';

class TextVisualizationScreen extends StatefulWidget {
  const TextVisualizationScreen({
    super.key,
    this.initialText = '',
    this.recognitionAlternatives = const [],
    this.recognitionSymbolAlternatives = const {},
    this.handwritingReference,
    this.sourceQuestionReference,
    this.onSaveSourceQuestion,
    this.onPreviewFormula,
    this.onSaveFormula,
    this.onSaveVector,
    this.onSaveChemistry,
    this.onSaveExperiment,
  });
  final String initialText;
  final List<String> recognitionAlternatives;
  final Map<int, List<String>> recognitionSymbolAlternatives;
  final Widget? handwritingReference;
  final Widget? sourceQuestionReference;
  final Future<void> Function(String)? onSaveSourceQuestion;
  final void Function(String source, FormulaModel model)? onPreviewFormula;
  final Future<void> Function(FormulaSnapshot)? onSaveFormula;
  final Future<void> Function(VectorSnapshot)? onSaveVector;
  final Future<void> Function(ChemistrySnapshot)? onSaveChemistry;
  final Future<void> Function(ExperimentSnapshot)? onSaveExperiment;

  @override
  State<TextVisualizationScreen> createState() =>
      _TextVisualizationScreenState();
}

class _TextVisualizationScreenState extends State<TextVisualizationScreen> {
  late final TextEditingController _text;
  final _composerKey = GlobalKey();
  final _candidateHeadingKey = GlobalKey();
  late String _selectedTranscript;
  int _selectedInterpretation = 0;
  late List<RecognizedCandidate> _candidates;
  final _parser = VisualizationParser();
  final _formulaParser = FormulaParser();
  FormulaModel? _formula;
  ImplicitEquation? _implicit;
  ChemicalComposition? _composition;
  VectorStudy? _vector;
  VectorSpanStudy? _span;
  MatrixStudy? _matrix;
  MatrixElimination? _elimination;
  ControlStateStudy? _controlState;
  TransferResponseStudy? _transferResponse;
  StepPerformanceStudy? _stepPerformance;
  BlockAlgebraStudy? _blockAlgebra;
  FrequencyResponseStudy? _frequency;
  RootLocusStudy? _rootLocus;
  LocusGeometryStudy? _locusGeometry;
  ZTransformStudy? _zTransform;
  DifferenceEquationStudy? _differenceEquation;
  UnitCircleStudy? _unitCircle;
  RcSamplingStudy? _rcSampling;
  JointProbabilityStudy? _jointProbability;
  RidgeRegressionStudy? _ridgeRegression;
  ProbabilityCalibrationStudy? _probabilityCalibration;
  LogisticTrainingStudy? _logisticTraining;
  RankingCurvesStudy? _rankingCurves;
  BinaryClassificationStudy? _binaryClassification;
  GradientDescentStudy? _gradientDescent;
  WeightedComparisonStudy? _weightedComparison;
  BinomialIntervalStudy? _binomialInterval;
  SamplingDistributionStudy? _samplingDistribution;
  RouthStabilityStudy? _routhStability;
  ConcentrationStudy? _concentration;
  DiffusionStudy? _diffusion;
  EnergyTransferStudy? _energyTransfer;
  HardyWeinbergStudy? _hardyWeinberg;
  MarkRecaptureStudy? _markRecapture;
  LimitingReactantStudy? _limitingReactant;
  MolesStudy? _molesStudy;
  ParticleCountStudy? _particleCountStudy;
  PunnettSquareStudy? _punnettSquareStudy;
  TitrationStudy? _titrationStudy;
  TranscriptionStudy? _transcriptionStudy;
  MitosisStudy? _mitosisStudy;
  SelectionStudy? _selectionStudy;
  DataStudy? _data;
  SpringOscillator? _spring;
  RcChargeStudy? _rc;
  DcCircuitStudy? _dcCircuit;
  IdealGasStudy? _gas;
  PhStudy? _ph;
  BinomialStudy? _binomial;
  KineticsStudy? _kinetics;
  EnzymeStudy? _enzyme;
  ThermalStudy? _thermal;
  WaveSuperposition? _waves;
  UnitConversion? _units;
  MeasurementUncertainty? _uncertainty;
  ArithmeticStudy? _arithmetic;
  FractionStudy? _fractions;
  GeometryStudy? _geometry;
  NumeracyStudy? _numeracy;
  CategoryCounts? _categoryCounts;
  WrittenMathProblem? _written;
  WrittenPhysicsProblem? _writtenPhysics;
  WrittenSolveProblem? _writtenSolve;
  WrittenChemistryProblem? _writtenChemistry;
  WrittenMeasurementProblem? _writtenMeasurement;
  String? _error;
  bool _savingSourceQuestion = false;
  String? _lastSavedSourceQuestion;
  String? _sourceQuestionSaveIssue;
  Future<void> _saveSourceQuestion() async {
    final save = widget.onSaveSourceQuestion;
    final value = _text.text;
    if (save == null || _savingSourceQuestion || value.trim().isEmpty ||
        value.length > 4000 || value.contains('□')) return;
    setState(() {
      _savingSourceQuestion = true;
      _sourceQuestionSaveIssue = null;
    });
    try {
      await save(value);
      if (mounted) setState(() => _lastSavedSourceQuestion = value);
    } catch (_) {
      if (mounted) setState(() => _sourceQuestionSaveIssue =
        'Question not saved. Your reviewed text is retained; retry.');
    } finally {
      if (mounted) setState(() => _savingSourceQuestion = false);
    }
  }
  VisualizationRequest? _request;

  // Only a selected, single-line ink review skips the duplicated line picker.
  // Full-note transcripts and any multiline alternative keep their line choices.
  bool get _compactInkReview =>
      widget.handwritingReference != null &&
      [widget.initialText, ...widget.recognitionAlternatives]
          .every((text) => !text.contains('\n') && !text.contains('\r'));

  bool get _usesBanglaNumerals =>
      (_formula != null ||
          _numeracy != null ||
          _fractions != null ||
          _arithmetic != null ||
          _geometry != null) &&
      normalizeBanglaNumerals(_text.text) != _text.text;

  @override
  void initState() {
    super.initState();
    _text = TextEditingController(text: widget.initialText);
    _selectedTranscript = widget.initialText;
    _candidates = recognizedCandidates(_selectedTranscript);
    _validate();
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _validate() {
    _request = null;
    _formula = null;
    _implicit = null;
    _composition = null;
    _vector = null;
    _span = null;
    _matrix = null;
    _elimination = null;
    _controlState = null;
    _transferResponse = null;
    _stepPerformance = null;
    _blockAlgebra = null;
    _frequency = null;
    _rootLocus = null;
    _locusGeometry = null;
    _zTransform = null;
    _differenceEquation = null;
    _unitCircle = null;
    _rcSampling = null;
    _jointProbability = null;
    _ridgeRegression = null;
    _probabilityCalibration = null;
    _logisticTraining = null;
    _rankingCurves = null;
    _binaryClassification = null;
    _gradientDescent = null;
    _weightedComparison = null;
    _binomialInterval = null;
    _samplingDistribution = null;
    _routhStability = null;
    _concentration = null;
    _diffusion = null;
    _energyTransfer = null;
    _hardyWeinberg = null;
    _markRecapture = null;
    _limitingReactant = null;
    _molesStudy = null;
    _particleCountStudy = null;
    _punnettSquareStudy = null;
    _titrationStudy = null;
    _transcriptionStudy = null;
    _mitosisStudy = null;
    _selectionStudy = null;
    _data = null;
    _spring = null;
    _rc = null;
    _dcCircuit = null;
    _gas = null;
    _ph = null;
    _binomial = null;
    _kinetics = null;
    _enzyme = null;
    _thermal = null;
    _waves = null;
    _units = null;
    _uncertainty = null;
    _arithmetic = null;
    _fractions = null;
    _geometry = null;
    _numeracy = null;
    _categoryCounts = null;
    _written = null;
    _writtenPhysics = null;
    _writtenSolve = null;
    _writtenChemistry = null;
    _writtenMeasurement = null;
    if (_text.text.contains('□')) {
      _error = 'Replace each □ with the original handwritten symbol before solving.';
      return;
    }
    final vectorInput = VectorStudy.looksLikeRequest(_text.text);
    final spanInput = VectorSpanStudy.looksLikeRequest(_text.text);
    final matrixInput = MatrixStudy.looksLikeRequest(_text.text);
    final eliminationInput = MatrixElimination.looksLikeRequest(_text.text);
    final stateInput=ControlStateStudy.looksLikeRequest(_text.text);
    final transferInput=TransferResponseStudy.looksLikeRequest(_text.text);
    final performanceInput=StepPerformanceStudy.looksLikeRequest(_text.text);
    final blockInput=BlockAlgebraStudy.looksLikeRequest(_text.text);
    final frequencyInput=FrequencyResponseStudy.looksLikeRequest(_text.text);
    final ridgeInput=RidgeRegressionStudy.looksLikeRequest(_text.text);
    final calibrationInput=ProbabilityCalibrationStudy.looksLikeRequest(_text.text);
    final logisticInput=LogisticTrainingStudy.looksLikeRequest(_text.text);
    final rankingInput=RankingCurvesStudy.looksLikeRequest(_text.text);
    final classificationInput=BinaryClassificationStudy.looksLikeRequest(_text.text);
    final gradientInput=GradientDescentStudy.looksLikeRequest(_text.text);
    final weightedInput=WeightedComparisonStudy.looksLikeRequest(_text.text);
    final intervalInput=BinomialIntervalStudy.looksLikeRequest(_text.text);
    final samplingDistInput=SamplingDistributionStudy.looksLikeRequest(_text.text);
    final jointInput=JointProbabilityStudy.looksLikeRequest(_text.text);
    final rcSamplingInput=RcSamplingStudy.looksLikeRequest(_text.text);
    final unitCircleInput=UnitCircleStudy.looksLikeRequest(_text.text);
    final diffEqInput=DifferenceEquationStudy.looksLikeRequest(_text.text);
    final zInput=ZTransformStudy.looksLikeRequest(_text.text);
    final geometryLocusInput=LocusGeometryStudy.looksLikeRequest(_text.text);
    final locusInput=RootLocusStudy.looksLikeRequest(_text.text);
    final routhInput=RouthStabilityStudy.looksLikeRequest(_text.text);
    final inputLimit = ridgeInput ? RidgeRegressionStudy.maxSourceLength : calibrationInput ? ProbabilityCalibrationStudy.maxSourceLength : logisticInput ? LogisticTrainingStudy.maxSourceLength : rankingInput ? RankingCurvesStudy.maxSourceLength : classificationInput ? BinaryClassificationStudy.maxSourceLength : gradientInput ? GradientDescentStudy.maxSourceLength : weightedInput ? WeightedComparisonStudy.maxSourceLength : intervalInput ? BinomialIntervalStudy.maxSourceLength : samplingDistInput ? SamplingDistributionStudy.maxSourceLength : jointInput ? JointProbabilityStudy.maxSourceLength : rcSamplingInput ? RcSamplingStudy.maxSourceLength : unitCircleInput ? UnitCircleStudy.maxSourceLength : diffEqInput ? DifferenceEquationStudy.maxSourceLength : zInput ? ZTransformStudy.maxSourceLength : geometryLocusInput ? LocusGeometryStudy.maxSourceLength : locusInput ? RootLocusStudy.maxSourceLength : frequencyInput ? FrequencyResponseStudy.maxSourceLength : routhInput ? RouthStabilityStudy.maxSourceLength : blockInput ? BlockAlgebraStudy.maxSourceLength : performanceInput ? StepPerformanceStudy.maxSourceLength : transferInput ? TransferResponseStudy.maxSourceLength : stateInput ? ControlStateStudy.maxSourceLength : eliminationInput ? MatrixElimination.maxSourceLength : matrixInput ? MatrixStudy.maxSourceLength : spanInput
        ? VectorSpanStudy.maxSourceLength
        : vectorInput
        ? VectorStudy.maxSourceLength
        : 512;
    if (_text.text.length > inputLimit) {
      _error = 'Choose one complete problem under $inputLimit characters; the note has not been truncated.';
      return;
    }
    if (_text.text.trim().isEmpty) {
      _request = null;
      _error = null;
      return;
    }
    if(frequencyInput){try{_frequency=FrequencyResponseStudy.parse(_text.text);_error=null;}on FormatException catch(e){_frequency=null;_error=e.message;}return;}
    if(ridgeInput){try{_ridgeRegression=RidgeRegressionStudy.parse(_text.text);_error=null;}on FormatException catch(e){_ridgeRegression=null;_error=e.message;}return;}
    if(calibrationInput){try{_probabilityCalibration=ProbabilityCalibrationStudy.parse(_text.text);_error=null;}on FormatException catch(e){_probabilityCalibration=null;_error=e.message;}return;}
    if(logisticInput){try{_logisticTraining=LogisticTrainingStudy.parse(_text.text);_error=null;}on FormatException catch(e){_logisticTraining=null;_error=e.message;}return;}
    if(rankingInput){try{_rankingCurves=RankingCurvesStudy.parse(_text.text);_error=null;}on FormatException catch(e){_rankingCurves=null;_error=e.message;}return;}
    if(classificationInput){try{_binaryClassification=BinaryClassificationStudy.parse(_text.text);_error=null;}on FormatException catch(e){_binaryClassification=null;_error=e.message;}return;}
    if(gradientInput){try{_gradientDescent=GradientDescentStudy.parse(_text.text);_error=null;}on FormatException catch(e){_gradientDescent=null;_error=e.message;}return;}
    if(weightedInput){try{_weightedComparison=WeightedComparisonStudy.parse(_text.text);_error=null;}on FormatException catch(e){_weightedComparison=null;_error=e.message;}return;}
    if(intervalInput){try{_binomialInterval=BinomialIntervalStudy.parse(_text.text);_error=null;}on FormatException catch(e){_binomialInterval=null;_error=e.message;}return;}
    if(samplingDistInput){try{_samplingDistribution=SamplingDistributionStudy.parse(_text.text);_error=null;}on FormatException catch(e){_samplingDistribution=null;_error=e.message;}return;}
    if(jointInput){try{_jointProbability=JointProbabilityStudy.parse(_text.text);_error=null;}on FormatException catch(e){_jointProbability=null;_error=e.message;}return;}
    if(rcSamplingInput){try{_rcSampling=RcSamplingStudy.parse(_text.text);_error=null;}on FormatException catch(e){_rcSampling=null;_error=e.message;}return;}
    if(unitCircleInput){try{_unitCircle=UnitCircleStudy.parse(_text.text);_error=null;}on FormatException catch(e){_unitCircle=null;_error=e.message;}return;}
    if(diffEqInput){try{_differenceEquation=DifferenceEquationStudy.parse(_text.text);_error=null;}on FormatException catch(e){_differenceEquation=null;_error=e.message;}return;}
    if(zInput){try{_zTransform=ZTransformStudy.parse(_text.text);_error=null;}on FormatException catch(e){_zTransform=null;_error=e.message;}return;}
    if(geometryLocusInput){try{_locusGeometry=LocusGeometryStudy.parse(_text.text);_error=null;}on FormatException catch(e){_locusGeometry=null;_error=e.message;}return;}
    if(locusInput){try{_rootLocus=RootLocusStudy.parse(_text.text);_rootLocus!.analysis;_error=null;}on FormatException catch(e){_rootLocus=null;_error=e.message;}return;}
    if(routhInput){try{_routhStability=RouthStabilityStudy.parse(_text.text);_error=null;}on FormatException catch(e){_routhStability=null;_error=e.message;}return;}
    if(blockInput){
      try{_blockAlgebra=BlockAlgebraStudy.parse(_text.text);_blockAlgebra!.reducedDenominator;_error=null;}on FormatException catch(e){_blockAlgebra=null;_error=e.message;}return;
    }
    if(performanceInput){
      try{_stepPerformance=StepPerformanceStudy.parse(_text.text);_stepPerformance!.metrics;_error=null;} on FormatException catch(e){_stepPerformance=null;_error=e.message;} return;
    }
    if(transferInput){
      try{_transferResponse=TransferResponseStudy.parse(_text.text);_transferResponse!.original.poles;_error=null;} on FormatException catch(e){_transferResponse=null;_error=e.message;} return;
    }
    if(stateInput){
      try{_controlState=ControlStateStudy.parse(_text.text);_controlState!.eigenvalues;_error=null;} on FormatException catch(e){_controlState=null;_error=e.message;} return;
    }
    if (eliminationInput) {
      try {
        _elimination = MatrixElimination.parse(_text.text);
        _elimination!.analysis;
        _error = null;
      } on FormatException catch (e) { _elimination = null; _error = e.message; }
      return;
    }
    if (matrixInput) {
      try {
        _matrix = MatrixStudy.parse(_text.text);
        _error = null;
      } on FormatException catch (e) { _error = e.message; }
      return;
    }
    if (spanInput) {
      try {
        _span = VectorSpanStudy.parse(_text.text);
        _error = null;
      } on FormatException catch (e) {
        _error = e.message;
      }
      return;
    }
    _writtenSolve = WrittenSolveProblem.tryParse(_text.text);
    if (_writtenSolve != null) {
      _error = null;
      return;
    }
    if (WrittenSolveProblem.looksLikeRequest(_text.text)) {
      _error = 'Use one supported equation with a single x, y or z, e.g. solve x² = 4 or solve 2x+3=x+7. Two-sided balances support bounded rational polynomial coefficients, including fractions and decimals; denominators must be constant.';
      return;
    }
    if (CategoryCounts.looksLikeRequest(_text.text)) {
      try {
        _categoryCounts = CategoryCounts.parse(_text.text);
        _error = null;
      } on FormatException catch (e) {
        _error = e.message;
      }
      return;
    }
    if (NumeracyStudy.looksLikeRequest(_text.text)) {
      try {
        _numeracy = NumeracyStudy.parse(_text.text);
        _error = null;
      } on FormatException catch (e) {
        _error = e.message;
      }
      return;
    }
    if (GeometryStudy.looksLikeRequest(_text.text)) {
      try {
        _geometry = GeometryStudy.parse(_text.text);
        _error = null;
      } on FormatException catch (error) {
        _error = error.message;
      }
      return;
    }
    if (FractionStudy.looksLikeRequest(_text.text)) {
      try {
        _fractions = FractionStudy.parse(_text.text);
        _error = null;
      } on FormatException catch (error) {
        _error = error.message;
      }
      return;
    }
    if (ArithmeticStudy.looksLikeRequest(_text.text)) {
      try {
        _arithmetic = ArithmeticStudy.parse(_text.text);
        _error = null;
      } on FormatException catch (error) {
        _error = error.message;
      }
      return;
    }
    if (MeasurementUncertainty.looksLikeRequest(_text.text)) {
      try {
        _uncertainty = MeasurementUncertainty.parse(_text.text);
        _error = null;
      } on FormatException catch (error) {
        _error = error.message;
      }
      return;
    }
    if (UnitConversion.looksLikeRequest(_text.text)) {
      try {
        _units = UnitConversion.parse(_text.text);
        _error = null;
      } on FormatException catch (error) {
        _error = error.message;
      }
      return;
    }
    if (WaveSuperposition.looksLikeRequest(_text.text)) {
      try {
        _waves = WaveSuperposition.parse(_text.text);
        _error = null;
      } on FormatException catch (error) {
        _error = error.message;
      }
      return;
    }
    if (ThermalStudy.looksLikeRequest(_text.text)) {
      try {
        _thermal = ThermalStudy.parse(_text.text);
        _error = null;
      } on FormatException catch (error) {
        _error = error.message;
      }
      return;
    }
    if (EnzymeStudy.looksLikeRequest(_text.text)) {
      try {
        _enzyme = EnzymeStudy.parse(_text.text);
        _error = null;
      } on FormatException catch (error) {
        _error = error.message;
      }
      return;
    }
    if (KineticsStudy.looksLikeRequest(_text.text)) {
      try {
        _kinetics = KineticsStudy.parse(_text.text);
        _error = null;
      } on FormatException catch (error) {
        _error = error.message;
      }
      return;
    }
    if (BinomialStudy.looksLikeRequest(_text.text)) {
      try {
        _binomial = BinomialStudy.parse(_text.text);
        _error = null;
      } on FormatException catch (error) {
        _error = error.message;
      }
      return;
    }
    if (PhStudy.looksLikeRequest(_text.text)) {
      try {
        _ph = PhStudy.parse(_text.text);
        _error = null;
      } on FormatException catch (error) {
        _error = error.message;
      }
      return;
    }
    if (IdealGasStudy.looksLikeRequest(_text.text)) {
      try {
        _gas = IdealGasStudy.parse(_text.text);
        _error = null;
      } on FormatException catch (error) {
        _error = error.message;
      }
      return;
    }
    if (DcCircuitStudy.looksLikeRequest(_text.text)) {
      try {
        _dcCircuit = DcCircuitStudy.parse(_text.text);
        _error = null;
      } on FormatException catch (error) {
        _error = error.message;
      }
      return;
    }
    if (RcChargeStudy.looksLikeRequest(_text.text)) {
      try {
        _rc = RcChargeStudy.parse(_text.text);
        _error = null;
      } on FormatException catch (error) {
        _error = error.message;
      }
      return;
    }
    if (SpringOscillator.looksLikeRequest(_text.text)) {
      try {
        _spring = SpringOscillator.parse(_text.text);
        _error = null;
      } on FormatException catch (error) {
        _error = error.message;
      }
      return;
    }
    if (DataStudy.looksLikeRequest(_text.text)) {
      try {
        if (_text.text.length > 512) {
          throw const FormatException(
            'Choose one complete data request under 512 characters.',
          );
        }
        _data = DataStudy.parse(_text.text);
        _error = null;
      } on FormatException catch (error) {
        _error = error.message;
      }
      return;
    }
    if (DiffusionStudy.looksLikeRequest(_text.text)) {
      try {
        _diffusion = DiffusionStudy.parse(_text.text);
        _error = null;
      } on FormatException catch (error) {
        _error = error.message;
      }
      return;
    }
    if (EnergyTransferStudy.looksLikeRequest(_text.text)) {
      try {
        _energyTransfer = EnergyTransferStudy.parse(_text.text);
        _error = null;
      } on FormatException catch (error) {
        _error = error.message;
      }
      return;
    }
    if (HardyWeinbergStudy.looksLikeRequest(_text.text)) {
      try {
        _hardyWeinberg = HardyWeinbergStudy.parse(_text.text);
        _error = null;
      } on FormatException catch (error) {
        _error = error.message;
      }
      return;
    }
    if (MarkRecaptureStudy.looksLikeRequest(_text.text)) {
      try {
        _markRecapture = MarkRecaptureStudy.parse(_text.text);
        _error = null;
      } on FormatException catch (error) {
        _error = error.message;
      }
      return;
    }
    if (LimitingReactantStudy.looksLikeRequest(_text.text)) {
      try {
        _limitingReactant = LimitingReactantStudy.parse(_text.text);
        _error = null;
      } on FormatException catch (error) {
        _error = error.message;
      }
      return;
    }
    if (MolesStudy.looksLikeRequest(_text.text)) {
      try {
        _molesStudy = MolesStudy.parse(_text.text);
        _error = null;
      } on FormatException catch (error) {
        _error = error.message;
      }
      return;
    }
    if (ParticleCountStudy.looksLikeRequest(_text.text)) {
      try {
        _particleCountStudy = ParticleCountStudy.parse(_text.text);
        _error = null;
      } on FormatException catch (error) {
        _error = error.message;
      }
      return;
    }
    if (PunnettSquareStudy.looksLikeRequest(_text.text)) {
      try {
        _punnettSquareStudy = PunnettSquareStudy.parse(_text.text);
        _error = null;
      } on FormatException catch (error) {
        _error = error.message;
      }
      return;
    }
    if (TitrationStudy.looksLikeRequest(_text.text)) {
      try {
        _titrationStudy = TitrationStudy.parse(_text.text);
        _error = null;
      } on FormatException catch (error) {
        _error = error.message;
      }
      return;
    }
    if (TranscriptionStudy.looksLikeRequest(_text.text)) {
      try {
        _transcriptionStudy = TranscriptionStudy.parse(_text.text);
        _error = null;
      } on FormatException catch (error) {
        _error = error.message;
      }
      return;
    }
    if (MitosisStudy.looksLikeRequest(_text.text)) {
      try {
        _mitosisStudy = MitosisStudy.parse(_text.text);
        _error = null;
      } on FormatException catch (error) {
        _error = error.message;
      }
      return;
    }
    if (SelectionStudy.looksLikeRequest(_text.text)) {
      try {
        _selectionStudy = SelectionStudy.parse(_text.text);
        _error = null;
      } on FormatException catch (error) {
        _error = error.message;
      }
      return;
    }
    if (ConcentrationStudy.looksLikeRequest(_text.text)) {
      try {
        _concentration = ConcentrationStudy.parse(_text.text);
        _error = null;
      } on FormatException catch (error) {
        _error = error.message;
      }
      return;
    }
    if (VectorStudy.looksLikeRequest(_text.text)) {
      try {
        _vector = VectorStudy.parse(_text.text);
        _error = null;
      } on FormatException catch (error) {
        _error = error.message;
      }
      return;
    }
    if (ChemicalComposition.looksLikeRequest(_text.text)) {
      try {
        _composition = ChemicalComposition.parseRequest(_text.text);
        _error = null;
      } on FormatException catch (error) {
        _error = error.message;
      }
      return;
    }
    if (!RegExp(r'→|->|=>').hasMatch(_text.text) &&
        _formulaParser.looksLikeFormula(_text.text)) {
      final result = _formulaParser.parse(_text.text);
      _formula = result.model;
      _implicit = _formula == null ? ImplicitEquation.tryParse(_text.text) : null;
      _error = _implicit != null ? null : result.error;
      return;
    }
    _written = WrittenMathProblem.tryParse(_text.text);
    if (_written != null) {
      _error = null;
      return;
    }
    _writtenPhysics = WrittenPhysicsProblem.tryParse(_text.text);
    if (_writtenPhysics != null) {
      _error = null;
      return;
    }
    _writtenChemistry = WrittenChemistryProblem.tryParse(_text.text);
    if (_writtenChemistry != null) {
      _error = null;
      return;
    }
    _writtenMeasurement = WrittenMeasurementProblem.tryParse(_text.text);
    if (_writtenMeasurement != null) {
      _error = null;
      return;
    }
    final result = _parser.parse(_text.text);
    _request = result.request;
    _error = result.error;
  }

  void _choose(String exactText) {
    setState(() {
      _text.value = TextEditingValue(
        text: exactText,
        selection: TextSelection.collapsed(offset: exactText.length),
      );
      _validate();
    });
  }

  Future<bool> _confirmInputReplacement(String title, String action) async {
    final replace = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        scrollable: true,
        title: Text(title),
        content: const Text(
          'Only the temporary visualization input will change. The notebook and original ink are unchanged.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Keep input'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(action),
          ),
        ],
      ),
    );
    return mounted && replace == true;
  }

  void _scrollTo(GlobalKey targetKey) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = targetKey.currentContext;
      if (mounted && target != null) {
        Scrollable.ensureVisible(
          target,
          duration: const Duration(milliseconds: 200),
        );
      }
    });
  }

  Future<void> _chooseInterpretation(String transcript, int index) async {
    if (index == _selectedInterpretation && transcript == _text.text) return;
    final hasUnreviewedEdits = _compactInkReview
        ? _text.text != _selectedTranscript
        : _text.text.trim().isNotEmpty;
    if (transcript != _text.text && hasUnreviewedEdits) {
      final accepted = await _confirmInputReplacement(
        index == 0
            ? 'Return to the original recognition?'
            : 'Use this recognition alternative?',
        index == 0 ? 'Use original' : 'Use alternative',
      );
      if (!mounted || !accepted) return;
    }
    // Refresh candidate lines only from the exact interpretation explicitly
    // chosen by the student. Editing the temporary input never rewrites it.
    _selectedTranscript = transcript;
    _selectedInterpretation = index;
    _candidates = recognizedCandidates(transcript);
    _choose(transcript);
    _scrollTo(
      _candidates.isNotEmpty && transcript.contains('\n')
          ? _candidateHeadingKey
          : _composerKey,
    );
  }

  Future<void> _reviewSymbols() async {
    final transcript = await showDialog<String>(
      context: context,
      builder: (_) => MathSymbolReviewDialog(
        original: widget.initialText,
        reviewed: _selectedTranscript,
        alternatives: widget.recognitionSymbolAlternatives,
      ),
    );
    if (!mounted || transcript == null) return;
    await _chooseInterpretation(transcript, -1);
  }

  Future<void> _chooseLine(RecognizedCandidate candidate) async {
    if (candidate.text == _text.text) return;
    // Choosing a line from the unchanged full transcript is an explicit
    // selection. A different nonempty draft may contain student edits.
    if (_text.text.trim().isNotEmpty && _text.text != _selectedTranscript) {
      final accepted = await _confirmInputReplacement(
        'Replace current input with this recognized line?',
        'Use line',
      );
      if (!mounted || !accepted) return;
    }
    _choose(candidate.text);
    _scrollTo(_composerKey);
  }

  Future<void> _browseCatalog() async {
    FocusScope.of(context).unfocus();
    final example = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const VisualizationCatalogScreen()),
    );
    await _loadExample(example);
  }

  Future<void> _browsePhysicsPractice() async {
    FocusScope.of(context).unfocus();
    final example = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const PhysicsPracticeExamplesScreen()),
    );
    await _loadExample(example);
  }

  Future<void> _browseExamples() async {
    FocusScope.of(context).unfocus();
    final example = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => CurriculumExamplesScreen(initialQuery: _text.text),
      ),
    );
    await _loadExample(example);
  }

  Future<void> _loadExample(String? example) async {
    if (!mounted || example == null || example == _text.text) return;
    if (_text.text.trim().isNotEmpty) {
      final replace = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: const Text('Replace current visualization input?'),
          content: const Text(
            'Only this temporary input will change. Your original notebook text and ink stay unchanged.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: const Text('Keep input'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: const Text('Use example'),
            ),
          ],
        ),
      );
      if (!mounted || replace != true) return;
    }
    _choose(example);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _composerKey.currentContext;
      if (mounted && target != null)
        Scrollable.ensureVisible(
          target,
          duration: const Duration(milliseconds: 200),
        );
    });
  }

  Future<void> _importCsv() async {
    FocusScope.of(context).unfocus();
    final imported = await Navigator.of(context).push<DataCsvImport>(
      MaterialPageRoute(builder: (_) => const DataCsvImportScreen()),
    );
    if (!mounted || imported == null) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DataStudyScreen(
          source: imported.raw,
          csvImport: imported,
          onSave: widget.onSaveExperiment,
        ),
      ),
    );
  }

  String? get _bareSolveRequest {
    final source = _text.text.trim();
    if (source.isEmpty || source.length > 250 || source.contains('□') ||
        source.contains('\n') || source.contains('\r') ||
        WrittenSolveProblem.looksLikeRequest(source) ||
        '='.allMatches(source).length != 1) return null;
    final request = 'solve $source';
    return WrittenSolveProblem.tryParse(request) == null ? null : request;
  }

  void _reviewBareEquation() {
    final request = _bareSolveRequest;
    if (request == null) return;
    setState(() {
      _text.text = request;
      _validate();
    });
    FocusScope.of(context).unfocus();
  }

  void _visualize({bool acceptWritten = false}) {
    // Recheck instead of relying on a stale, previously valid parse.
    _validate();
    final energyTransfer = _energyTransfer;
    if (energyTransfer != null) {
      FocusScope.of(context).unfocus();
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => EnergyTransferStudyScreen(initial: energyTransfer),
        ),
      );
      return;
    }
    final hardyWeinberg = _hardyWeinberg;
    if (hardyWeinberg != null) {
      FocusScope.of(context).unfocus();
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => HardyWeinbergStudyScreen(initial: hardyWeinberg),
        ),
      );
      return;
    }
    final markRecapture = _markRecapture;
    if (markRecapture != null) {
      FocusScope.of(context).unfocus();
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => MarkRecaptureStudyScreen(initial: markRecapture),
        ),
      );
      return;
    }
    final limitingReactant = _limitingReactant;
    if (limitingReactant != null) {
      FocusScope.of(context).unfocus();
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => LimitingReactantStudyScreen(initial: limitingReactant),
        ),
      );
      return;
    }
    final molesStudy = _molesStudy;
    if (molesStudy != null) {
      FocusScope.of(context).unfocus();
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => MolesStudyScreen(initial: molesStudy),
        ),
      );
      return;
    }
    final particleCountStudy = _particleCountStudy;
    if (particleCountStudy != null) {
      FocusScope.of(context).unfocus();
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ParticleCountStudyScreen(initial: particleCountStudy),
        ),
      );
      return;
    }
    final punnettSquareStudy = _punnettSquareStudy;
    if (punnettSquareStudy != null) {
      FocusScope.of(context).unfocus();
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => PunnettSquareStudyScreen(initial: punnettSquareStudy),
        ),
      );
      return;
    }
    final titrationStudy = _titrationStudy;
    if (titrationStudy != null) {
      FocusScope.of(context).unfocus();
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => TitrationStudyScreen(initial: titrationStudy),
        ),
      );
      return;
    }
    final transcriptionStudy = _transcriptionStudy;
    if (transcriptionStudy != null) {
      FocusScope.of(context).unfocus();
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => TranscriptionStudyScreen(
            initial: transcriptionStudy,
          ),
        ),
      );
      return;
    }
    final mitosisStudy = _mitosisStudy;
    if (mitosisStudy != null) {
      FocusScope.of(context).unfocus();
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => MitosisStudyScreen(initial: mitosisStudy),
        ),
      );
      return;
    }
    final selectionStudy = _selectionStudy;
    if (selectionStudy != null) {
      FocusScope.of(context).unfocus();
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => SelectionStudyScreen(initial: selectionStudy),
        ),
      );
      return;
    }
    final solving = acceptWritten ? _writtenSolve : null;
    if (solving != null) {
      FocusScope.of(context).unfocus();
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => FormulaSolveScreen(
            model: solving.model,
            axis: solving.unknown,
            values: solving.values,
            lower: solving.lower,
            upper: solving.upper,
            source: solving.formulaSource,
            written: solving,
            onSave: widget.onSaveExperiment,
            allowApply: false,
          ),
        ),
      );
      return;
    }
    final physics = acceptWritten ? _writtenPhysics : null;
    if (physics != null) {
      final axis = physics.model.variables.firstWhere(
        (v) => v.symbol == physics.axis,
      );
      final snapshot = FormulaSnapshot.capture(
        source: physics.source,
        model: physics.model,
        values: physics.values,
        axis: axis.symbol,
        domainMin: axis.min,
        domainMax: axis.max,
      );
      FocusScope.of(context).unfocus();
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => FormulaVisualizationScreen(
            model: physics.model,
            source: physics.source,
            initialSnapshot: snapshot,
            onSave: widget.onSaveFormula,
            onSaveExperiment: widget.onSaveExperiment,
          ),
        ),
      );
      return;
    }
    final chemistry = acceptWritten ? _writtenChemistry : null;
    if (chemistry != null) {
      final snapshot = chemistry.isConcentration
          ? ChemistrySnapshot.dilution(
              source: chemistry.source,
              amount: chemistry.amount,
              amountUnit: chemistry.amountUnit,
              initialVolume: chemistry.initialVolume!,
              initialUnit: chemistry.initialUnit!,
              finalVolume: chemistry.finalVolume!,
              finalUnit: chemistry.finalUnit!,
            )
          : ChemistrySnapshot.composition(
              source: chemistry.source,
              amount: chemistry.amount,
              amountUnit: chemistry.amountUnit,
            );
      FocusScope.of(context).unfocus();
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => chemistry.isConcentration
              ? ConcentrationStudyScreen(
                  study: ConcentrationStudy(chemistry.composition),
                  source: chemistry.source,
                  initialSnapshot: snapshot,
                  onSave: widget.onSaveChemistry,
                )
              : ChemicalCompositionScreen(
                  composition: chemistry.composition,
                  source: chemistry.source,
                  initialSnapshot: snapshot,
                  onSave: widget.onSaveChemistry,
                ),
        ),
      );
      return;
    }
    final counts = _categoryCounts;
    if (counts != null) {
      final source = _text.text;
      FocusScope.of(context).unfocus();
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => CategoryCountsScreen(
            initial: counts,
            source: source,
            onSave: widget.onSaveExperiment,
          ),
        ),
      );
      return;
    }
    final numeracy = _numeracy ?? (acceptWritten ? _written?.numeracy : null);
    if (numeracy != null) {
      final source = _text.text;
      FocusScope.of(context).unfocus();
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => NumeracyStudyScreen(
            initial: numeracy,
            source: source,
            onSave: widget.onSaveExperiment,
          ),
        ),
      );
      return;
    }
    final geometry = _geometry;
    if (geometry != null) {
      final source = _text.text;
      FocusScope.of(context).unfocus();
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => GeometryStudyScreen(
            initial: geometry,
            source: source,
            onSave: widget.onSaveExperiment,
          ),
        ),
      );
      return;
    }
    final fractions =
        _fractions ?? (acceptWritten ? _written?.fractions : null);
    if (fractions != null) {
      final source = _text.text;
      FocusScope.of(context).unfocus();
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => FractionStudyScreen(
            initial: fractions,
            source: source,
            onSave: widget.onSaveExperiment,
          ),
        ),
      );
      return;
    }
    final arithmetic =
        _arithmetic ?? (acceptWritten ? _written?.arithmetic : null);
    if (arithmetic != null) {
      final source = _text.text;
      FocusScope.of(context).unfocus();
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ArithmeticStudyScreen(
            initial: arithmetic,
            source: source,
            onSave: widget.onSaveExperiment,
          ),
        ),
      );
      return;
    }
    final uncertainty =
        _uncertainty ??
        (acceptWritten ? _writtenMeasurement?.uncertainty : null);
    if (uncertainty != null) {
      final source = _text.text;
      FocusScope.of(context).unfocus();
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => MeasurementUncertaintyScreen(
            initial: uncertainty,
            source: source,
            onSave: widget.onSaveExperiment,
          ),
        ),
      );
      return;
    }
    final units =
        _units ?? (acceptWritten ? _writtenMeasurement?.conversion : null);
    if (units != null) {
      final source = _text.text;
      FocusScope.of(context).unfocus();
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => UnitConversionScreen(
            initial: units,
            source: source,
            onSave: widget.onSaveExperiment,
          ),
        ),
      );
      return;
    }
    final waves = _waves;
    if (waves != null) {
      final source = _text.text;
      FocusScope.of(context).unfocus();
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => WaveSuperpositionScreen(
            initial: waves,
            source: source,
            onSave: widget.onSaveExperiment,
          ),
        ),
      );
      return;
    }
    final thermal = _thermal;
    if (thermal != null) {
      final source = _text.text;
      FocusScope.of(context).unfocus();
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ThermalStudyScreen(
            initial: thermal,
            source: source,
            onSave: widget.onSaveExperiment,
          ),
        ),
      );
      return;
    }
    final enzyme = _enzyme;
    if (enzyme != null) {
      final source = _text.text;
      FocusScope.of(context).unfocus();
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => EnzymeStudyScreen(
            initial: enzyme,
            source: source,
            onSave: widget.onSaveExperiment,
          ),
        ),
      );
      return;
    }
    final kinetics = _kinetics;
    if (kinetics != null) {
      final source = _text.text;
      FocusScope.of(context).unfocus();
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => KineticsStudyScreen(
            initial: kinetics,
            source: source,
            onSave: widget.onSaveExperiment,
          ),
        ),
      );
      return;
    }
    final binomial = _binomial;
    if (binomial != null) {
      final source = _text.text;
      FocusScope.of(context).unfocus();
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => BinomialStudyScreen(
            initial: binomial,
            source: source,
            onSave: widget.onSaveExperiment,
          ),
        ),
      );
      return;
    }
    final ph = _ph;
    if (ph != null) {
      final source = _text.text;
      FocusScope.of(context).unfocus();
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => PhStudyScreen(
            initial: ph,
            source: source,
            onSave: widget.onSaveExperiment,
          ),
        ),
      );
      return;
    }
    final gas = _gas;
    if (gas != null) {
      final source = _text.text;
      FocusScope.of(context).unfocus();
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => IdealGasStudyScreen(
            initial: gas,
            source: source,
            onSave: widget.onSaveExperiment,
          ),
        ),
      );
      return;
    }
    if (_dcCircuit case final circuit?) {
      FocusScope.of(context).unfocus();
      Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => DcCircuitScreen(initial: circuit),
      ));
      return;
    }
    final rc = _rc;
    if (rc != null) {
      final source = _text.text;
      FocusScope.of(context).unfocus();
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => RcChargeStudyScreen(
            initial: rc,
            source: source,
            onSave: widget.onSaveExperiment,
          ),
        ),
      );
      return;
    }
    final spring = _spring;
    if (spring != null) {
      FocusScope.of(context).unfocus();
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => SpringOscillatorScreen(
            initial: spring,
            source: _text.text,
            onSave: widget.onSaveExperiment,
          ),
        ),
      );
      return;
    }
    if (_data != null) {
      final source = _text.text;
      FocusScope.of(context).unfocus();
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) =>
              DataStudyScreen(source: source, onSave: widget.onSaveExperiment),
        ),
      );
      return;
    }
    final diffusion = _diffusion;
    if (diffusion != null) {
      final source = _text.text;
      FocusScope.of(context).unfocus();
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => DiffusionStudyScreen(
            initial: diffusion,
            source: source,
            onSave: widget.onSaveExperiment,
          ),
        ),
      );
      return;
    }
    final concentration = _concentration;
    if (concentration != null) {
      FocusScope.of(context).unfocus();
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ConcentrationStudyScreen(
            study: concentration,
            source: _text.text,
            onSave: widget.onSaveChemistry,
          ),
        ),
      );
      return;
    }
    final frequency=_frequency;
    if(frequency!=null){final source=_text.text;FocusScope.of(context).unfocus();Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>FrequencyResponseStudy.isMarginRequest(source)?MarginScreen(source:source,initial:frequency,onSave:widget.onSaveExperiment):FrequencyResponseStudy.isResonanceRequest(source)?ResonanceScreen(source:source,initial:frequency,onSave:widget.onSaveExperiment):FrequencyResponseStudy.isCriterionRequest(source)?NyquistCriterionScreen(source:source,initial:frequency,onSave:widget.onSaveExperiment):FrequencyResponseStudy.isNyquistRequest(source)?NyquistScreen(source:source,initial:frequency,onSave:widget.onSaveExperiment):FrequencyResponseScreen(source:source,initial:frequency,onSave:widget.onSaveExperiment)));return;}
    final ridge=_ridgeRegression;
    if(ridge!=null){final source=_text.text;FocusScope.of(context).unfocus();Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>RidgeRegressionScreen(source:source,initial:ridge,onSave:widget.onSaveExperiment)));return;}
    final calibration=_probabilityCalibration;
    if(calibration!=null){final source=_text.text;FocusScope.of(context).unfocus();Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>ProbabilityCalibrationScreen(source:source,initial:calibration,onSave:widget.onSaveExperiment)));return;}
    final logistic=_logisticTraining;
    if(logistic!=null){final source=_text.text;FocusScope.of(context).unfocus();Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>LogisticTrainingScreen(source:source,initial:logistic,onSave:widget.onSaveExperiment)));return;}
    final ranking=_rankingCurves;
    if(ranking!=null){final source=_text.text;FocusScope.of(context).unfocus();Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>RankingCurvesScreen(source:source,initial:ranking,onSave:widget.onSaveExperiment)));return;}
    final classification=_binaryClassification;
    if(classification!=null){final source=_text.text;FocusScope.of(context).unfocus();Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>BinaryClassificationScreen(source:source,initial:classification,onSave:widget.onSaveExperiment)));return;}
    final descent=_gradientDescent;
    if(descent!=null){final source=_text.text;FocusScope.of(context).unfocus();Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>GradientDescentScreen(source:source,initial:descent,onSave:widget.onSaveExperiment)));return;}
    final weighted=_weightedComparison;
    if(weighted!=null){final source=_text.text;FocusScope.of(context).unfocus();Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>WeightedComparisonScreen(source:source,initial:weighted,onSave:widget.onSaveExperiment)));return;}
    final interval=_binomialInterval;
    if(interval!=null){final source=_text.text;FocusScope.of(context).unfocus();Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>BinomialIntervalScreen(source:source,initial:interval,onSave:widget.onSaveExperiment)));return;}
    final samplingDist=_samplingDistribution;
    if(samplingDist!=null){final source=_text.text;FocusScope.of(context).unfocus();Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>SamplingDistributionScreen(source:source,initial:samplingDist,onSave:widget.onSaveExperiment)));return;}
    final joint=_jointProbability;
    if(joint!=null){final source=_text.text;FocusScope.of(context).unfocus();Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>JointProbabilityScreen(source:source,initial:joint,onSave:widget.onSaveExperiment)));return;}
    final rcSampling=_rcSampling;
    if(rcSampling!=null){final source=_text.text;FocusScope.of(context).unfocus();Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>RcSamplingScreen(source:source,initial:rcSampling,onSave:widget.onSaveExperiment)));return;}
    final unitCircle=_unitCircle;
    if(unitCircle!=null){final source=_text.text;FocusScope.of(context).unfocus();Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>UnitCircleScreen(source:source,initial:unitCircle,onSave:widget.onSaveExperiment)));return;}
    final diffEq=_differenceEquation;
    if(diffEq!=null){final source=_text.text;FocusScope.of(context).unfocus();Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>DifferenceEquationScreen(source:source,initial:diffEq,onSave:widget.onSaveExperiment)));return;}
    final zStudy=_zTransform;
    if(zStudy!=null){final source=_text.text;FocusScope.of(context).unfocus();Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>ZTransformScreen(source:source,initial:zStudy,onSave:widget.onSaveExperiment)));return;}
    final geometryLocus=_locusGeometry;
    if(geometryLocus!=null){final source=_text.text;FocusScope.of(context).unfocus();Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>LocusGeometryScreen(source:source,initial:geometryLocus,onSave:widget.onSaveExperiment)));return;}
    final locus=_rootLocus;
    if(locus!=null){final source=_text.text;FocusScope.of(context).unfocus();Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>RootLocusScreen(source:source,initial:locus,onSave:widget.onSaveExperiment)));return;}
    final routhStability=_routhStability;
    if(routhStability!=null){final source=_text.text;FocusScope.of(context).unfocus();Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>RouthStabilityScreen(source:source,initial:routhStability,onSave:widget.onSaveExperiment)));return;}
    final blockAlgebra=_blockAlgebra;
    if(blockAlgebra!=null){final source=_text.text;FocusScope.of(context).unfocus();Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>BlockAlgebraScreen(source:source,initial:blockAlgebra,onSave:widget.onSaveExperiment)));return;}
    final stepPerformance=_stepPerformance;
    if(stepPerformance!=null){final source=_text.text;FocusScope.of(context).unfocus();Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>StepPerformanceScreen(source:source,initial:stepPerformance,onSave:widget.onSaveExperiment)));return;}
    final transferResponse=_transferResponse;
    if(transferResponse!=null){final source=_text.text;FocusScope.of(context).unfocus();Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>TransferResponseScreen(source:source,initial:transferResponse,onSave:widget.onSaveExperiment)));return;}
    final controlState=_controlState;
    if(controlState!=null){final source=_text.text;FocusScope.of(context).unfocus();Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>ControlStateScreen(source:source,initial:controlState,onSave:widget.onSaveExperiment)));return;}
    final elimination = _elimination;
    if (elimination != null) {
      final source = _text.text;
      FocusScope.of(context).unfocus();
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => MatrixEliminationScreen(source: source, initial: elimination, onSave: widget.onSaveExperiment)));
      return;
    }
    final matrix = _matrix;
    if (matrix != null) {
      final source = _text.text;
      FocusScope.of(context).unfocus();
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => MatrixStudyScreen(source: source, initial: matrix, onSave: widget.onSaveExperiment)));
      return;
    }
    final span = _span;
    if (span != null) {
      final source = _text.text;
      FocusScope.of(context).unfocus();
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => VectorSpanScreen(
            initial: span,
            source: source,
            onSave: widget.onSaveExperiment,
          ),
        ),
      );
      return;
    }
    final vector = _vector;
    if (vector != null) {
      FocusScope.of(context).unfocus();
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => VectorStudyScreen(
            initial: vector,
            source: _text.text,
            onSave: widget.onSaveVector,
            onSaveSpan: widget.onSaveExperiment,
          ),
        ),
      );
      return;
    }
    final composition = _composition;
    if (composition != null) {
      FocusScope.of(context).unfocus();
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ChemicalCompositionScreen(
            composition: composition,
            source: _text.text,
            onSave: widget.onSaveChemistry,
          ),
        ),
      );
      return;
    }
    if (_implicit case final relation?) {
      FocusScope.of(context).unfocus();
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ImplicitEquationScreen(equation: relation)));
      return;
    }
    final formula = _formula;
    if (formula != null) {
      FocusScope.of(context).unfocus();
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => FormulaVisualizationScreen(
            model: formula,
            source: _text.text,
            onSave: widget.onSaveFormula,
            onSaveExperiment: widget.onSaveExperiment,
          ),
        ),
      );
      return;
    }
    final request = _request;
    if (request == null) {
      setState(() {});
      return;
    }
    FocusScope.of(context).unfocus();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ScienceLabScreen(initialRequest: request),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Text to visualize'),
      actions: [
        IconButton(
          tooltip: 'Browse visualization library',
          onPressed: _browseCatalog,
          icon: const Icon(Icons.grid_view_outlined),
        ),
      ],
    ),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  widget.sourceQuestionReference != null
                      ? 'Review source question'
                      : widget.handwritingReference != null
                          ? 'Review handwriting'
                          : 'Enter an equation or question',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 4),
                Text(widget.sourceQuestionReference != null
                    ? 'Check the exact question, units and symbols. Only supported local calculations can be solved; the original source remains unchanged.'
                    : widget.handwritingReference != null
                    ? 'Check the text against your ink before visualizing.'
                    : 'Use normal maths notation, such as F=mg or y=sin(xy).',
                  style: const TextStyle(color: AppTheme.muted)),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  key: const ValueKey('open-curriculum-examples'),
                  onPressed: _browseExamples,
                  icon: const Icon(Icons.menu_book_outlined),
                  label: const Text('Find worked examples & practice'),
                ),
                if (!_compactInkReview && widget.recognitionAlternatives.isNotEmpty)
                  ExpansionTile(
                    key: const ValueKey('recognition-alternatives'),
                    title: const Text('Other handwriting interpretations'),
                    subtitle: const Text(
                      'Review the recognizer’s alternatives, not verified equations.',
                    ),
                    children: [
                      ListTile(
                        key: const ValueKey('recognition-original'),
                        selected: _selectedInterpretation == 0,
                        title: const Text('Original recognition'),
                        subtitle: Text(
                          widget.initialText,
                          maxLines: 4,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: _selectedInterpretation == 0
                            ? const Icon(Icons.check)
                            : const Icon(Icons.arrow_forward),
                        onTap: () =>
                            _chooseInterpretation(widget.initialText, 0),
                      ),
                      for (final (index, alternative)
                          in widget.recognitionAlternatives.take(4).indexed)
                        ListTile(
                          key: ValueKey('recognition-alternative-$index'),
                          selected: _selectedInterpretation == index + 1,
                          title: Text(
                            alternative,
                            maxLines: 4,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: _selectedInterpretation == index + 1
                              ? const Icon(Icons.check)
                              : const Icon(Icons.arrow_forward),
                          onTap: () =>
                              _chooseInterpretation(alternative, index + 1),
                        ),
                    ],
                  ),
                if (widget.sourceQuestionReference == null && !_compactInkReview && _candidates.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text(
                    'From your notebook',
                    key: _candidateHeadingKey,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  if (widget.recognitionAlternatives.isNotEmpty)
                    Text(
                      _selectedInterpretation == 0
                          ? 'Original recognition selected'
                          : 'Alternative $_selectedInterpretation selected',
                    ),
                  const Text(
                    'Select one exact line from this interpretation, then review it. Your original ink is unchanged.',
                  ),
                  const SizedBox(height: 8),
                  for (final candidate in _candidates)
                    Card(
                      child: ListTile(
                        key: ValueKey(
                          'recognized-line-${candidate.lineNumber}',
                        ),
                        title: Text(
                          candidate.text,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text('Line ${candidate.lineNumber}'),
                        trailing: const Icon(Icons.arrow_forward),
                        onTap: () => _chooseLine(candidate),
                      ),
                    ),
                ],
                const SizedBox(height: 10),
                Card(
                  key: _composerKey,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'Equation or question',
                          style: TextStyle(
                            color: AppTheme.muted,
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 8),
                        if (widget.handwritingReference != null)
                          widget.handwritingReference!,
                        if (widget.sourceQuestionReference != null) ...[
                          widget.sourceQuestionReference!,
                          if (_text.text.contains('\n'))
                            TextButton.icon(
                              icon: const Icon(Icons.wrap_text),
                              onPressed: () {
                                setState(() {
                                  _text.text = _text.text.replaceAll(RegExp(r'[ \t]*[\r\n]+[ \t]*'), ' ');
                                  _validate();
                                });
                              },
                              label: const Text('Join wrapped lines'),
                            ),
                        ],
                        TextField(
                          key: const ValueKey('visualization-input'),
                          controller: _text,
                          minLines: 2,
                          maxLines: 5,
                          style: const TextStyle(fontFamily: 'monospace', fontSize: 16),
                          maxLength: RidgeRegressionStudy.looksLikeRequest(_text.text) ? RidgeRegressionStudy.maxSourceLength : ProbabilityCalibrationStudy.looksLikeRequest(_text.text) ? ProbabilityCalibrationStudy.maxSourceLength : LogisticTrainingStudy.looksLikeRequest(_text.text) ? LogisticTrainingStudy.maxSourceLength : RankingCurvesStudy.looksLikeRequest(_text.text) ? RankingCurvesStudy.maxSourceLength : BinaryClassificationStudy.looksLikeRequest(_text.text) ? BinaryClassificationStudy.maxSourceLength : GradientDescentStudy.looksLikeRequest(_text.text) ? GradientDescentStudy.maxSourceLength : WeightedComparisonStudy.looksLikeRequest(_text.text) ? WeightedComparisonStudy.maxSourceLength : BinomialIntervalStudy.looksLikeRequest(_text.text) ? BinomialIntervalStudy.maxSourceLength : SamplingDistributionStudy.looksLikeRequest(_text.text) ? SamplingDistributionStudy.maxSourceLength : JointProbabilityStudy.looksLikeRequest(_text.text) ? JointProbabilityStudy.maxSourceLength : RcSamplingStudy.looksLikeRequest(_text.text) ? RcSamplingStudy.maxSourceLength : UnitCircleStudy.looksLikeRequest(_text.text) ? UnitCircleStudy.maxSourceLength : DifferenceEquationStudy.looksLikeRequest(_text.text) ? DifferenceEquationStudy.maxSourceLength : ZTransformStudy.looksLikeRequest(_text.text) ? ZTransformStudy.maxSourceLength : LocusGeometryStudy.looksLikeRequest(_text.text) ? LocusGeometryStudy.maxSourceLength : RootLocusStudy.looksLikeRequest(_text.text) ? RootLocusStudy.maxSourceLength : FrequencyResponseStudy.looksLikeRequest(_text.text) ? FrequencyResponseStudy.maxSourceLength : RouthStabilityStudy.looksLikeRequest(_text.text) ? RouthStabilityStudy.maxSourceLength : BlockAlgebraStudy.looksLikeRequest(_text.text) ? BlockAlgebraStudy.maxSourceLength : StepPerformanceStudy.looksLikeRequest(_text.text) ? StepPerformanceStudy.maxSourceLength : TransferResponseStudy.looksLikeRequest(_text.text) ? TransferResponseStudy.maxSourceLength : ControlStateStudy.looksLikeRequest(_text.text) ? ControlStateStudy.maxSourceLength : MatrixElimination.looksLikeRequest(_text.text) ? MatrixElimination.maxSourceLength : MatrixStudy.looksLikeRequest(_text.text) ? MatrixStudy.maxSourceLength : VectorSpanStudy.looksLikeRequest(_text.text)
                              ? VectorSpanStudy.maxSourceLength
                              : VectorStudy.looksLikeRequest(_text.text)
                              ? VectorStudy.maxSourceLength : 512,
                          maxLengthEnforcement: MaxLengthEnforcement.none,
                          decoration: InputDecoration(
                            hintText:
                                'F = mg, z = sin(xy), or y = sin(xy)',
                            labelText: 'One complete equation or question',
                            errorText: _error,
                            errorMaxLines: 5,
                          ),
                          onChanged: (_) => setState(_validate),
                        ),
                        if (widget.onSaveSourceQuestion != null) ...[
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                            key: const ValueKey('save-source-question'),
                            onPressed: _savingSourceQuestion || _text.text.trim().isEmpty ||
                                _text.text.length > 4000 || _text.text.contains('□') ||
                                _lastSavedSourceQuestion == _text.text
                              ? null : _saveSourceQuestion,
                            icon: const Icon(Icons.bookmark_add_outlined),
                            label: Text(_savingSourceQuestion ? 'Saving question…' :
                              _lastSavedSourceQuestion == _text.text ? 'Question saved' : 'Save question to notebook'),
                          ),
                          const Text('Saved with the original quote in Typed notes & subjects. Reopen to try it again.'),
                          if (_sourceQuestionSaveIssue != null)
                            Text(_sourceQuestionSaveIssue!),
                        ],
                        if (_compactInkReview && widget.recognitionAlternatives.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text('Other possible readings',
                            style: Theme.of(context).textTheme.titleSmall),
                          const Text('Tap a reading to review it. Your original ink stays unchanged.'),
                          Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            children: [
                              ChoiceChip(
                                key: const ValueKey('recognition-original'),
                                label: Text(widget.initialText, maxLines: 2, overflow: TextOverflow.ellipsis),
                                selected: _selectedInterpretation == 0 && _text.text == _selectedTranscript,
                                onSelected: (_) => _chooseInterpretation(widget.initialText, 0),
                              ),
                              for (final (index, alternative) in widget.recognitionAlternatives.take(4).indexed)
                                ChoiceChip(
                                  key: ValueKey('recognition-alternative-$index'),
                                  label: Text(alternative, maxLines: 2, overflow: TextOverflow.ellipsis),
                                  selected: _selectedInterpretation == index + 1 && _text.text == _selectedTranscript,
                                  onSelected: (_) => _chooseInterpretation(alternative, index + 1),
                                ),
                            ],
                          ),
                        ],
                        if (_compactInkReview &&
                            (widget.recognitionSymbolAlternatives.length > 1 ||
                             (widget.initialText.contains('□') && widget.recognitionSymbolAlternatives.isNotEmpty)))
                          Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton.icon(
                              key: const ValueKey('review-math-symbols'),
                              onPressed: _reviewSymbols,
                              icon: const Icon(Icons.rule),
                              label: const Text('Correct individual symbols'),
                            ),
                          ),
                        if (_bareSolveRequest != null)
                          OutlinedButton.icon(
                            key: const ValueKey('review-bare-equation'),
                            onPressed: _reviewBareEquation,
                            icon: const Icon(Icons.functions),
                            label: const Text('Review to solve equation'),
                          ),
                        if (_request != null ||
                            _formula != null || _implicit != null ||
                            _composition != null ||
                            _vector != null ||
                            _ridgeRegression != null || _probabilityCalibration != null || _logisticTraining != null || _rankingCurves != null || _binaryClassification != null || _gradientDescent != null || _weightedComparison != null || _binomialInterval != null || _samplingDistribution != null || _jointProbability != null || _rcSampling != null || _unitCircle != null || _differenceEquation != null || _zTransform != null || _locusGeometry != null || _rootLocus != null || _frequency != null || _routhStability != null || _blockAlgebra != null || _stepPerformance != null || _transferResponse != null || _controlState != null || _elimination != null || _matrix != null || _span != null ||
                            _concentration != null ||
                            _diffusion != null ||
                            _energyTransfer != null ||
                            _hardyWeinberg != null ||
                            _markRecapture != null ||
                            _limitingReactant != null ||
                            _molesStudy != null ||
                            _particleCountStudy != null ||
                            _punnettSquareStudy != null ||
                            _titrationStudy != null ||
                            _transcriptionStudy != null ||
                            _mitosisStudy != null ||
                            _selectionStudy != null ||
                            _data != null ||
                            _spring != null ||
                            _dcCircuit != null || _rc != null ||
                            _gas != null ||
                            _ph != null ||
                            _binomial != null ||
                            _kinetics != null ||
                            _enzyme != null ||
                            _thermal != null ||
                            _waves != null ||
                            _units != null ||
                            _uncertainty != null ||
                            _arithmetic != null ||
                            _fractions != null ||
                            _numeracy != null ||
                            _categoryCounts != null ||
                            _geometry != null) ...[
                          const SizedBox(height: 8),
                          Container(
                            decoration: BoxDecoration(
                              color: AppTheme.elevated,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Row(
                                  children: [
                                    Icon(
                                      Icons.check_circle_outline,
                                      color: AppTheme.success,
                                      size: 20,
                                    ),
                                    SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        'Validated input',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          color: AppTheme.success,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                const Text(
                                  'Validation checks the supported calculation, not whether the original writing was recognized correctly.',
                                  key: ValueKey(
                                    'calculation-validation-boundary',
                                  ),
                                ),
                                if (_usesBanglaNumerals) ...[
                                  const SizedBox(height: 8),
                                  Text(
                                    'Bangla digit interpretation: ${normalizeBanglaNumerals(_text.text)}',
                                    key: const ValueKey(
                                      'bangla-numeral-preview',
                                    ),
                                  ),
                                  const Text(
                                    'Original text is unchanged. Review the equation before visualizing.',
                                  ),
                                ],
                                const SizedBox(height: 5),
                                Text(
                                  _categoryCounts != null
                                      ? 'Category counts: ${_categoryCounts!.rows.length} labels'
                                      : _numeracy != null
                                      ? _numeracy!.operation.label
                                      : _geometry != null
                                      ? 'Plane geometry: ${_geometry!.kind.label}'
                                      : _fractions != null
                                      ? 'Fractions: ${_fractions!.operation.label}'
                                      : _arithmetic != null
                                      ? 'Whole-number arithmetic: ${_arithmetic!.operation.label}'
                                      : _uncertainty != null
                                      ? 'Measurement uncertainty propagation'
                                      : _units != null
                                      ? '${_units!.quantity.label} conversion'
                                      : _waves != null
                                      ? 'Linear wave superposition'
                                      : _thermal != null
                                      ? 'Newtonian thermal relaxation'
                                      : _enzyme != null
                                      ? 'Enzyme saturation (initial rate)'
                                      : _kinetics != null
                                      ? 'Abstract reaction kinetics'
                                      : _binomial != null
                                      ? 'Binomial probability distribution'
                                      : _ph != null
                                      ? 'Ideal strong acid/base pH'
                                      : _gas != null
                                      ? 'Ideal gas equilibrium'
                                      : _dcCircuit != null
                                      ? 'Ideal two-resistor DC circuit'
                                      : _rc != null
                                      ? 'Ideal series RC charging'
                                      : _spring != null
                                      ? 'Ideal spring oscillator'
                                      : _data != null
                                      ? '${_data!.points.length} paired observations'
                                      : _diffusion != null
                                      ? 'Two-compartment diffusion'
                                      : _energyTransfer != null
                                      ? 'Food-chain energy transfer estimate'
                                      : _hardyWeinberg != null
                                      ? 'Hardy–Weinberg genotype frequencies'
                                      : _markRecapture != null
                                      ? 'Mark–recapture population estimate'
                                      : _limitingReactant != null
                                      ? 'Limiting reactant and theoretical water'
                                      : _molesStudy != null
                                      ? 'Mass and amount of substance'
                                      : _particleCountStudy != null
                                      ? 'Moles to molecule and atom counts'
                                      : _punnettSquareStudy != null
                                      ? 'Single-gene allele inheritance'
                                      : _titrationStudy != null
                                      ? 'Strong-acid titration equivalence volume'
                                      : _transcriptionStudy != null
                                      ? 'DNA template to mRNA transcription'
                                      : _mitosisStudy != null
                                      ? 'Mitosis daughter-cell chromosome count'
                                      : _selectionStudy != null
                                      ? 'Inherited variation across generations'
                                      : _concentration != null
                                      ? 'Concentration of ${_concentration!.composition.formula}'
                                      : _vector != null
                                      ? '${_vector!.dimensions}-dimensional vector study'
                                      : _frequency != null
                                      ? (FrequencyResponseStudy.isMarginRequest(_text.text) ? "Gain and phase margins" : FrequencyResponseStudy.isResonanceRequest(_text.text) ? "Resonance and bandwidth" : FrequencyResponseStudy.isCriterionRequest(_text.text) ? "Nyquist mathematical criterion" : FrequencyResponseStudy.isNyquistRequest(_text.text) ? "Nyquist complex-plane frequency response" : _frequency!.summary)
                                      : _ridgeRegression != null ? _ridgeRegression!.summary : _probabilityCalibration != null ? _probabilityCalibration!.summary : _logisticTraining != null ? _logisticTraining!.summary : _rankingCurves != null ? _rankingCurves!.summary : _binaryClassification != null ? _binaryClassification!.summary : _gradientDescent != null ? _gradientDescent!.summary : _weightedComparison != null ? _weightedComparison!.summary : _binomialInterval != null ? _binomialInterval!.summary : _samplingDistribution != null ? _samplingDistribution!.summary : _jointProbability != null ? _jointProbability!.summary : _rcSampling != null ? _rcSampling!.summary : _unitCircle != null ? _unitCircle!.summary : _differenceEquation != null ? _differenceEquation!.summary : _zTransform != null ? _zTransform!.summary : _locusGeometry != null ? _locusGeometry!.summary : _rootLocus != null ? _rootLocus!.summary : _routhStability != null
                                      ? _routhStability!.summary
                                      : _blockAlgebra != null
                                      ? _blockAlgebra!.summary
                                      : _stepPerformance != null
                                      ? _stepPerformance!.summary
                                      : _transferResponse != null
                                      ? _transferResponse!.summary
                                      : _controlState != null
                                      ? _controlState!.summary
                                      : _elimination != null
                                      ? _elimination!.summary
                                      : _matrix != null
                                      ? _matrix!.summary
                                      : _span != null
                                      ? '${_span!.dimensions}D vector span and basis'
                                      : _composition != null
                                      ? 'Composition of ${_composition!.formula}'
                                      : _implicit?.source ?? _formula?.equation ??
                                            _summary(_request!),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  _categoryCounts != null
                                      ? 'Editable labeled count chart; totals, ties and differences.'
                                      : _numeracy != null
                                      ? 'Exact decimal and proportional reasoning with labeled diagrams.'
                                      : _geometry != null
                                      ? 'Explore scaled diagrams and calculated measurements.'
                                      : _fractions != null
                                      ? 'Compare equal parts of the same whole, with exact rational arithmetic.'
                                      : _arithmetic != null
                                      ? 'Explore the exact result with counting objects, arrays and equal groups.'
                                      : _uncertainty != null
                                      ? 'Calculated first-order standard uncertainty from supplied values, units and correlation.'
                                      : _units != null
                                      ? 'Convert compatible units through the canonical quantity with explicit factors.'
                                      : _waves != null
                                      ? 'Calculated component waves, resultant amplitude and phase interference.'
                                      : _thermal != null
                                      ? 'Calculated temperature, signed rate of change and approach to ambient.'
                                      : _enzyme != null
                                      ? 'Calculated saturation curve, initial rate and local sensitivity.'
                                      : _kinetics != null
                                      ? 'Calculated concentration, reaction rate and half-life.'
                                      : _binomial != null
                                      ? 'Theoretical probabilities, expected value, variance and interval probabilities.'
                                      : _ph != null
                                      ? 'Calculated pH, pOH and water equilibrium during dilution.'
                                      : _gas != null
                                      ? 'Calculated pressure against volume, amount and temperature.'
                                      : _dcCircuit != null
                                      ? 'Calculated series/parallel resistance, current, voltage and power.'
                                      : _rc != null
                                      ? 'Calculated capacitor voltage, current and time constant.'
                                      : _spring != null
                                      ? 'Computed motion and energy exchange.'
                                      : _data != null
                                      ? 'Local scatter plot, means and least-squares fit.'
                                      : _diffusion != null
                                      ? 'Local solute exchange with conservation and equilibrium.'
                                      : _energyTransfer != null
                                      ? 'Adjust energy and estimated trophic transfer; this simple calculation does not model real ecosystem pathways.'
                                      : _hardyWeinberg != null
                                      ? 'Explore p², 2pq and q² under the idealized Hardy–Weinberg assumptions.'
                                      : _markRecapture != null
                                      ? 'Explore a Lincoln–Petersen estimate with sample counts and explicit assumptions.'
                                      : _limitingReactant != null
                                      ? 'Compare reactant amounts with the balanced 2:1 mole ratio.'
                                      : _molesStudy != null
                                      ? 'Use n = m ÷ M and check that the units leave moles.'
                                      : _particleCountStudy != null
                                      ? 'Multiply the mole amount by Avogadro’s constant, then count atoms per molecule.'
                                      : _punnettSquareStudy != null
                                      ? 'Compare the four equally likely allele pairings in a simple single-gene model.'
                                      : _titrationStudy != null
                                      ? 'Calculate equal acid and base moles for this strong monoprotic 1:1 reaction.'
                                      : _transcriptionStudy != null
                                      ? 'Pair complementary bases and preserve the 5′ to 3′ mRNA direction.'
                                      : _mitosisStudy != null
                                      ? 'Follow one parent cell through simplified chromosome distribution to two daughter cells.'
                                      : _selectionStudy != null
                                      ? 'Explore deterministic frequency changes when relative reproductive success differs.'
                                      : _concentration != null
                                      ? 'Local concentration, volume and dilution calculations.'
                                      : _vector != null
                                      ? 'Local vector arithmetic, projections, magnitude, products, angles and component plots.'
                                      : _frequency != null
                                      ? (FrequencyResponseStudy.isMarginRequest(_text.text) ? 'Exact crossover candidates and anchored phase margin.' : FrequencyResponseStudy.isResonanceRequest(_text.text) ? 'Exact stationary points and DC half-power cutoff.' : FrequencyResponseStudy.isCriterionRequest(_text.text) ? 'Exact root counts and contour validity for abstract unity feedback.' : FrequencyResponseStudy.isNyquistRequest(_text.text) ? 'Complex-plane conjugate branches and exact probe.' : 'Exact complex probe and logarithmic gain and phase plots.')
                                      : _ridgeRegression != null ? 'Exact ridge candidates, validation choice and final test.' : _probabilityCalibration != null ? 'Exact Brier scores, reliability bins and ranking comparison.' : _logisticTraining != null ? 'Offline logistic learning, loss and held-out evaluation.' : _rankingCurves != null ? 'Exact threshold sweep, ROC AUC and average precision.' : _binaryClassification != null ? 'Exact classification threshold, counts and metrics.' : _gradientDescent != null ? 'Exact quadratic iterations, gradient and loss.' : _weightedComparison != null ? 'Exact subgroup rates, pooled scores and shared-mix comparison.' : _binomialInterval != null ? 'Exact binomial tails, interval brackets and repeated-sampling coverage.' : _samplingDistribution != null ? 'Exact IID sample mean distribution and tail probabilities.' : _jointProbability != null ? 'Exact joint, marginal and conditional probability.' : _rcSampling != null ? 'Ideal sampled RC response versus numerical recurrences.' : _unitCircle != null ? 'Exact unit-circle counts and strict Schur test.' : _differenceEquation != null ? 'Exact recurrence, convolution and superposition.' : _zTransform != null ? 'Exact bilateral transform, stem plot and convergence region.' : _locusGeometry != null ? 'Exact real-axis intervals and asymptotes.' : _rootLocus != null ? 'Exact characteristic and classroom pole trajectories.' : _routhStability != null
                                      ? 'Exact Routh array and root counts, including special cases.'
                                      : _blockAlgebra != null
                                      ? 'Exact series, parallel and feedback algebra, with block diagrams and probe checks.'
                                      : _stepPerformance != null
                                      ? 'Canonical step response: rise, peak, overshoot, settling and damping.'
                                      : _transferResponse != null
                                      ? 'Laplace transformation, poles, zeros and actual zero-state/free responses.'
                                      : _controlState != null
                                      ? 'Eigenvalues, state stability, pole plane and autonomous response.'
                                      : _elimination != null
                                      ? 'Exact row reduction, determinant, inverse and solution classification.'
                                      : _matrix != null
                                      ? 'Exact matrix arithmetic, coordinate grids and two-dimensional linear maps.'
                                      : _span != null
                                      ? 'Exact linear independence, basis and target membership with coordinate projections.'
                                      : _composition != null
                                      ? 'Local formula-unit atom counts, estimated molar mass and mass percentages.'
                                      : (_implicit != null ? 'Approximate x-y relation; no output variable is isolated.' : null) ?? _formula?.description ??
                                            _request!.description,
                                  style: const TextStyle(
                                    color: AppTheme.muted,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        if (_writtenSolve case final solving?) ...[
                          const SizedBox(height: 8),
                          Container(
                            key: const ValueKey('written-solve-preview'),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AppTheme.elevated,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  'Review interpreted solving question',
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium,
                                ),
                                SelectableText(
                                  solving.request,
                                  key: const ValueKey('written-solve-request'),
                                ),
                                const Text(
                                  'Review the unknown, target, fixed inputs and bounded interval. No missing physical quantities are inferred.',
                                ),
                                const SizedBox(height: 8),
                                if (solving.isBalance ||
                                    PhysicsTutor.fromProblem(solving) != null)
                                  OutlinedButton.icon(
                                    key: const ValueKey(
                                      'open-written-practice',
                                    ),
                                    icon: const Icon(Icons.school_outlined),
                                    label: const Text('Practice with hints'),
                                    onPressed: () {
                                      final PracticeTutor? tutor =
                                          solving.isBalance
                                          ? AlgebraTutor.fromProblem(solving)
                                          : PhysicsTutor.fromProblem(solving);
                                      if (tutor == null) {
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                              const SnackBar(
                                                content: Text(
                                                  'This equation is outside the tutor’s exact scope.',
                                                ),
                                              ),
                                            );
                                        return;
                                      }
                                      Navigator.push<void>(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => AlgebraPracticeScreen(
                                            tutor: tutor,
                                            onSave: widget.onSaveExperiment,
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                FilledButton.icon(
                                  key: const ValueKey('open-written-solver'),
                                  onPressed: () =>
                                      _visualize(acceptWritten: true),
                                  icon: const Icon(Icons.check_circle_outline),
                                  label: const Text('Accept and open solver'),
                                ),
                              ],
                            ),
                          ),
                        ],
                        if (_writtenMeasurement case final measurement?) ...[
                          const SizedBox(height: 8),
                          Container(
                            key: const ValueKey('written-measurement-preview'),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AppTheme.elevated,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  'Review interpreted measurement question',
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium,
                                ),
                                Text(measurement.title),
                                const SizedBox(height: 4),
                                SelectableText(
                                  measurement.request,
                                  key: const ValueKey(
                                    'written-measurement-request',
                                  ),
                                ),
                                const Text(
                                  'Check the quantity kind, case-sensitive units and stated uncertainties. A temperature reading is not a temperature change; standard uncertainty is not a tolerance.',
                                ),
                                const SizedBox(height: 8),
                                FilledButton.icon(
                                  key: const ValueKey(
                                    'open-written-measurement-worksheet',
                                  ),
                                  onPressed: () =>
                                      _visualize(acceptWritten: true),
                                  icon: const Icon(Icons.check_circle_outline),
                                  label: const Text(
                                    'Accept and open worksheet',
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        if (_writtenChemistry case final chemistry?) ...[
                          const SizedBox(height: 8),
                          Container(
                            key: const ValueKey('written-chemistry-preview'),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AppTheme.elevated,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  'Review interpreted chemistry question',
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium,
                                ),
                                Text(chemistry.title),
                                const SizedBox(height: 4),
                                SelectableText(
                                  chemistry.request,
                                  key: const ValueKey(
                                    'written-chemistry-request',
                                  ),
                                ),
                                const Text(
                                  'Check formula case, amounts and units. This is theoretical arithmetic, not a lab procedure or proof of solubility.',
                                ),
                                const SizedBox(height: 8),
                                FilledButton.icon(
                                  key: const ValueKey(
                                    'open-written-chemistry-worksheet',
                                  ),
                                  onPressed: () =>
                                      _visualize(acceptWritten: true),
                                  icon: const Icon(Icons.check_circle_outline),
                                  label: const Text(
                                    'Accept and open worksheet',
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        if (_writtenPhysics case final physics?) ...[
                          const SizedBox(height: 8),
                          Container(
                            key: const ValueKey('written-physics-preview'),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AppTheme.elevated,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  'Review interpreted physics question',
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium,
                                ),
                                Text(physics.model.title),
                                const SizedBox(height: 4),
                                SelectableText(
                                  physics.request,
                                  key: const ValueKey(
                                    'written-physics-request',
                                  ),
                                ),
                                Text(
                                  'Requested output: ${physics.model.output} (${physics.model.unit}). ${physics.model.description}',
                                ),
                                const Text(
                                  'Check the quantities, SI units and assumptions against the writing. No missing values are inferred.',
                                ),
                                const SizedBox(height: 8),
                                FilledButton.icon(
                                  key: const ValueKey(
                                    'open-written-physics-worksheet',
                                  ),
                                  onPressed: () =>
                                      _visualize(acceptWritten: true),
                                  icon: const Icon(Icons.check_circle_outline),
                                  label: const Text('Accept and open formula'),
                                ),
                              ],
                            ),
                          ),
                        ],
                        if (_written case final interpretation?) ...[
                          const SizedBox(height: 8),
                          Container(
                            key: const ValueKey('written-math-preview'),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AppTheme.elevated,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  'Review interpreted question',
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium,
                                ),
                                Text(interpretation.intent),
                                const SizedBox(height: 4),
                                SelectableText(
                                  interpretation.request,
                                  key: const ValueKey('written-math-request'),
                                ),
                                const Text(
                                  'Check the numbers and operation against the original writing. Only simple supported wording is interpreted. The question stays unchanged; the worksheet can be edited separately.',
                                ),
                                const SizedBox(height: 8),
                                FilledButton.icon(
                                  key: const ValueKey(
                                    'open-written-math-worksheet',
                                  ),
                                  onPressed: () =>
                                      _visualize(acceptWritten: true),
                                  icon: const Icon(Icons.check_circle_outline),
                                  label: const Text(
                                    'Accept and open worksheet',
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 12),
                        if (widget.onPreviewFormula != null && _formula != null)
                          OutlinedButton.icon(
                            key: const ValueKey('smart-visual-preview'),
                            onPressed: () {
                              widget.onPreviewFormula!(_text.text, _formula!);
                              Navigator.of(context).pop();
                            },
                            icon: const Icon(Icons.auto_graph),
                            label: const Text('Preview in notebook'),
                          ),
                        FilledButton.icon(
                          key: const ValueKey('visualize-submit'),
                          onPressed:
                              _request != null ||
                                  _formula != null || _implicit != null ||
                                  _composition != null ||
                                  _vector != null ||
                                  _ridgeRegression != null || _probabilityCalibration != null || _logisticTraining != null || _rankingCurves != null || _binaryClassification != null || _gradientDescent != null || _weightedComparison != null || _binomialInterval != null || _samplingDistribution != null || _jointProbability != null || _rcSampling != null || _unitCircle != null || _differenceEquation != null || _zTransform != null || _locusGeometry != null || _rootLocus != null || _frequency != null || _routhStability != null || _blockAlgebra != null || _stepPerformance != null || _transferResponse != null || _controlState != null || _elimination != null || _matrix != null || _span != null ||
                                  _concentration != null ||
                                  _diffusion != null ||
                                  _energyTransfer != null ||
                                  _hardyWeinberg != null ||
                                  _markRecapture != null ||
                                  _limitingReactant != null ||
                                  _molesStudy != null ||
                                  _particleCountStudy != null ||
                                  _punnettSquareStudy != null ||
                                  _titrationStudy != null ||
                                  _transcriptionStudy != null ||
                                  _mitosisStudy != null ||
                                  _selectionStudy != null ||
                                  _data != null ||
                                  _spring != null ||
                                  _dcCircuit != null || _rc != null ||
                                  _gas != null ||
                                  _ph != null ||
                                  _binomial != null ||
                                  _kinetics != null ||
                                  _enzyme != null ||
                                  _thermal != null ||
                                  _waves != null ||
                                  _units != null ||
                                  _uncertainty != null ||
                                  _arithmetic != null ||
                                  _fractions != null ||
                                  _numeracy != null ||
                                  _categoryCounts != null ||
                                  _geometry != null
                              ? _visualize
                              : null,
                          icon: const Icon(Icons.play_circle_outline),
                          label: const Text('Visualize'),
                        ),
                        TextButton.icon(
                          key: const ValueKey('open-physics-practice-examples'),
                          onPressed: _browsePhysicsPractice,
                          icon: const Icon(Icons.school_outlined),
                          label: const Text(
                            'Browse physics practice questions',
                          ),
                        ),
                        if (_request == null &&
                            _formula == null && _implicit == null &&
                            _composition == null &&
                            _vector == null &&
                            _concentration == null &&
                            _diffusion == null &&
                            _energyTransfer == null &&
                            _hardyWeinberg == null &&
                            _markRecapture == null &&
                            _limitingReactant == null &&
                            _molesStudy == null &&
                            _particleCountStudy == null &&
                            _punnettSquareStudy == null &&
                            _titrationStudy == null &&
                            _transcriptionStudy == null &&
                            _mitosisStudy == null &&
                            _selectionStudy == null &&
                            _data == null &&
                            _spring == null &&
                            _dcCircuit == null && _rc == null &&
                            _gas == null &&
                            _ph == null &&
                            _binomial == null &&
                            _kinetics == null &&
                            _enzyme == null &&
                            _thermal == null &&
                            _waves == null &&
                            _units == null &&
                            _uncertainty == null &&
                            _arithmetic == null &&
                            _fractions == null &&
                            _numeracy == null &&
                            _categoryCounts == null &&
                            _geometry == null &&
                            _written == null &&
                            _writtenPhysics == null &&
                            _writtenSolve == null &&
                            _writtenChemistry == null &&
                            _writtenMeasurement == null)
                          const Padding(
                            padding: EdgeInsets.only(top: 8),
                            child: Text(
                              'Enter one supported problem to enable visualization.',
                              style: TextStyle(
                                color: AppTheme.muted,
                                fontSize: 12,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'More ways to study',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const Text(
                          'Browse models or import measurements.',
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          key: const ValueKey('open-visual-catalog'),
                          onPressed: _browseCatalog,
                          icon: const Icon(Icons.grid_view_outlined),
                          label: const Text('Browse visualization library'),
                        ),
                        OutlinedButton.icon(
                          key: const ValueKey('visualize-import-csv'),
                          onPressed: _importCsv,
                          icon: const Icon(Icons.table_chart_outlined),
                          label: const Text('Paste CSV measurements'),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Supported expressions generate local, editable models. Unsupported expressions are not guessed.',
                  style: TextStyle(color: AppTheme.muted),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  String _summary(VisualizationRequest request) => switch (request.kind) {
    VisualizationKind.projectile =>
      'Projectile · ${request.projectile!.speed.toStringAsFixed(2)} m/s · ${request.projectile!.angleDegrees.toStringAsFixed(2)}°',
    VisualizationKind.pendulum =>
      'Pendulum · ${request.pendulum!.length.toStringAsFixed(2)} m · ${request.pendulum!.amplitudeDegrees.toStringAsFixed(2)}°',
    VisualizationKind.molecule => 'Known molecular geometry',
    VisualizationKind.reaction => request.reaction!.equation,
  };
}
