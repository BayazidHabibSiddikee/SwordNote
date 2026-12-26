import 'visualization_request.dart';
import 'written_math_problem.dart';
import 'written_physics_problem.dart';
import 'written_solve_problem.dart';
import 'written_chemistry_problem.dart';
import 'written_measurement_problem.dart';
import 'vector_study.dart';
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
import 'unit_conversion.dart';
import 'measurement_uncertainty.dart';
import 'arithmetic_study.dart';
import 'fraction_study.dart';
import 'geometry_study.dart';
import 'numeracy_study.dart';
import 'category_counts.dart';
import 'chemical_composition.dart';
import 'concentration_study.dart';
import '../biology/diffusion_study.dart';
import '../study/data_analysis/data_study.dart';

/// Preserve a complete line as recognized. This is a selection aid, not a
/// semantic parser or correction; the student must review the chosen text.
class RecognizedCandidate {
  const RecognizedCandidate(this.lineNumber, this.text);
  final int lineNumber;
  final String text;
}

List<RecognizedCandidate> recognizedCandidates(String noteText) {
  final result = <RecognizedCandidate>[];
  final seen = <String>{};
  final lines = noteText.split(RegExp(r'\r?\n'));
  for (var i = 0; i < lines.length && result.length < 20; i++) {
    final line = lines[i].trim();
    final vector = VectorStudy.looksLikeRequest(line);
    final span = VectorSpanStudy.looksLikeRequest(line);
    final matrix = MatrixStudy.looksLikeRequest(line);
    final elimination = MatrixElimination.looksLikeRequest(line);
    final state = ControlStateStudy.looksLikeRequest(line);
    final transfer = TransferResponseStudy.looksLikeRequest(line);
    final performance = StepPerformanceStudy.looksLikeRequest(line);
    final block = BlockAlgebraStudy.looksLikeRequest(line);
    final frequency = FrequencyResponseStudy.looksLikeRequest(line);
    final ridge = RidgeRegressionStudy.looksLikeRequest(line);
    final calibration = ProbabilityCalibrationStudy.looksLikeRequest(line);
    final logistic = LogisticTrainingStudy.looksLikeRequest(line);
    final ranking = RankingCurvesStudy.looksLikeRequest(line);
    final classification = BinaryClassificationStudy.looksLikeRequest(line);
    final descent = GradientDescentStudy.looksLikeRequest(line);
    final weighted = WeightedComparisonStudy.looksLikeRequest(line);
    final interval = BinomialIntervalStudy.looksLikeRequest(line);
    final samplingDist = SamplingDistributionStudy.looksLikeRequest(line);
    final joint = JointProbabilityStudy.looksLikeRequest(line);
    final rcSampling = RcSamplingStudy.looksLikeRequest(line);
    final unitCircle = UnitCircleStudy.looksLikeRequest(line);
    final diffEq = DifferenceEquationStudy.looksLikeRequest(line);
    final zStudy = ZTransformStudy.looksLikeRequest(line);
    final geometryLocus = LocusGeometryStudy.looksLikeRequest(line);
    final locus = RootLocusStudy.looksLikeRequest(line);
    final routh = RouthStabilityStudy.looksLikeRequest(line);
    if (line.isEmpty ||
        line.length >
            (ridge
                ? RidgeRegressionStudy.maxSourceLength
                : calibration
                ? ProbabilityCalibrationStudy.maxSourceLength
                : logistic
                ? LogisticTrainingStudy.maxSourceLength
                : ranking
                ? RankingCurvesStudy.maxSourceLength
                : classification
                ? BinaryClassificationStudy.maxSourceLength
                : descent
                ? GradientDescentStudy.maxSourceLength
                : weighted
                ? WeightedComparisonStudy.maxSourceLength
                : interval
                ? BinomialIntervalStudy.maxSourceLength
                : samplingDist
                ? SamplingDistributionStudy.maxSourceLength
                : joint
                ? JointProbabilityStudy.maxSourceLength
                : rcSampling
                ? RcSamplingStudy.maxSourceLength
                : unitCircle
                ? UnitCircleStudy.maxSourceLength
                : diffEq
                ? DifferenceEquationStudy.maxSourceLength
                : zStudy
                ? ZTransformStudy.maxSourceLength
                : geometryLocus
                ? LocusGeometryStudy.maxSourceLength
                : locus
                ? RootLocusStudy.maxSourceLength
                : frequency
                ? FrequencyResponseStudy.maxSourceLength
                : routh
                ? RouthStabilityStudy.maxSourceLength
                : block
                ? BlockAlgebraStudy.maxSourceLength
                : performance
                ? StepPerformanceStudy.maxSourceLength
                : transfer
                ? TransferResponseStudy.maxSourceLength
                : state
                ? ControlStateStudy.maxSourceLength
                : elimination
                ? MatrixElimination.maxSourceLength
                : matrix
                ? MatrixStudy.maxSourceLength
                : span
                ? VectorSpanStudy.maxSourceLength
                : vector
                ? VectorStudy.maxSourceLength
                : 512) ||
        !seen.add(line))
      continue;
    if (vector ||
        span ||
        matrix ||
        elimination ||
        state ||
        transfer ||
        performance ||
        block ||
        ridge ||
        calibration ||
        logistic ||
        ranking ||
        classification ||
        descent ||
        weighted ||
        interval ||
        samplingDist ||
        joint ||
        rcSampling ||
        unitCircle ||
        diffEq ||
        zStudy ||
        geometryLocus ||
        locus ||
        routh ||
        frequency) {
      result.add(RecognizedCandidate(i + 1, line));
      continue;
    }
    final looksLikeEquation = RegExp(r'[=→]|->|=>').hasMatch(line);
    final science = VisualizationParser().parse(line).request != null;
    if (looksLikeEquation ||
        science ||
        WrittenMathProblem.tryParse(line) != null ||
        WrittenPhysicsProblem.tryParse(line) != null ||
        WrittenSolveProblem.tryParse(line) != null ||
        WrittenChemistryProblem.tryParse(line) != null ||
        WrittenMeasurementProblem.tryParse(line) != null ||
        VectorStudy.looksLikeRequest(line) ||
        UnitConversion.looksLikeRequest(line) ||
        GeometryStudy.looksLikeRequest(line) ||
        NumeracyStudy.looksLikeRequest(line) ||
        CategoryCounts.looksLikeRequest(line) ||
        FractionStudy.looksLikeRequest(line) ||
        ArithmeticStudy.looksLikeRequest(line) ||
        MeasurementUncertainty.looksLikeRequest(line) ||
        ChemicalComposition.looksLikeRequest(line) ||
        ConcentrationStudy.looksLikeRequest(line) ||
        DiffusionStudy.looksLikeRequest(line) ||
        DataStudy.looksLikeRequest(line))
      result.add(RecognizedCandidate(i + 1, line));
  }
  return List.unmodifiable(result);
}
