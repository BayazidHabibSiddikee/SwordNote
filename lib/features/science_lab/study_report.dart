import '../canvas/models/study_content.dart';
import '../study/data_analysis/data_study.dart';
import 'atomic_weight_reference.dart';
import 'balance_derivation.dart';
import 'written_solve_problem.dart';
import 'concentration_study.dart';
import 'formula_snapshot.dart';
import 'saved_study_index.dart';
import 'saved_study_comparison.dart';
import 'vector_study.dart';
import 'matrix_elimination.dart';
import 'frequency_crossover_study.dart';
import 'frequency_response_study.dart';
import 'z_transform_study.dart';
import 'rc_sampling_study.dart';
import 'nyquist_study.dart';
import 'nyquist_criterion_study.dart';
import 'vector_span_study.dart';

/// A static, reproducible reading of a validated saved visualization.
class StudyReport {
  const StudyReport._(this.title, this.evidence);
  final String title, evidence;
  static const maxReflection = 1500;

  static String _n(double? value) =>
      value == null ? 'undefined' : value.toString();

  static StudyReport? fromPin(SavedFormulaPin pin) =>
      fromEntry(SavedStudyEntry.fromPin(pin));

  static StudyReport? fromEntry(SavedStudyEntry entry) {
    final pin = entry.pin;
    final experiment = entry.experiment;
    final chemistry = entry.chemistry;
    final vector = entry.vector;
    final formula = entry.formula;
    String title, source;
    final lines = <String>[];
    if (experiment != null && experiment.isFrequencyResponse) {
      final s = experiment.frequencyResponse!, r = s.at(s.probe);
      String excerpt(String x, int n) => x.length <= n
          ? x
          : '${x.substring(0, n)}… [excerpt; full inputs in saved study]';
      final nyquist = FrequencyResponseStudy.isNyquistRequest(
        experiment.source,
      );
      final margins = FrequencyResponseStudy.isMarginRequest(experiment.source);
      final resonance = FrequencyResponseStudy.isResonanceRequest(
        experiment.source,
      );
      final criterion = FrequencyResponseStudy.isCriterionRequest(
        experiment.source,
      );
      title = margins
          ? 'Gain and phase margins'
          : resonance
          ? 'Resonance and bandwidth'
          : criterion
          ? 'Nyquist criterion'
          : nyquist
          ? 'Nyquist complex response'
          : 'Bode frequency response';
      source = excerpt(experiment.source, 800);
      lines.addAll([
        s.summary,
        'Edited: ${excerpt(s.request, 1800)}',
        if (s.canceled)
          'Exact cancellation: ${excerpt(s.common.text, 800)}; reduced external response only.',
        'Angular frequency probe: ${s.probe} rad/s; original defined: ${s.originalDefinedAt(s.probe)}',
        'Exact reduced real: ${excerpt(r?.real.toString() ?? "undefined", 800)}; imaginary: ${excerpt(r?.imaginary.toString() ?? "undefined", 800)}',
        'Gain (dB): ${r?.decibels}; principal phase (degrees): ${r?.phaseDegrees}',
        'Computed log samples: ${s.samples.length}; pole/zero gap intervals: ${s.samples.where((p) => p.breakBefore).length}',
        'Sampled curves alone do not establish crossover counts, margins or internal stability.',
      ]);
      if (nyquist) {
        final n = NyquistStudy(s);
        final dc = n.dc;
        lines.add(
          'DC real: ${excerpt(dc?.real.toString() ?? "undefined", 150)}, imaginary: ${excerpt(dc?.imaginary.toString() ?? "undefined", 150)}; original defined: ${s.originalDefinedAt(SpanFraction.zero)}',
        );
        lines.add(
          'High-frequency limit: ${excerpt(n.infinity.toString(), 150)} + j0.',
        );
        try {
          final a = n.critical;
          lines.add(
            'Exact −1: ${a.everywhere ? "reduced continuum" : "${a.points.length} positive hits in range, ${a.globalCount} globally"}; DC hit: ${a.dcHit}',
          );
          for (final p in a.points)
            lines.add(
              'ω≈${p.interval.omega.toStringAsPrecision(8)} rad/s; ${excerpt(p.interval.label, 100)}${p.originalUndefined ? "; original undefined" : ""}',
            );
        } on FormatException catch (e) {
          lines.add('Critical point analysis unavailable: ${e.message}');
        }
        lines.add(
          'Both conjugate frequency branches; no sampled winding or encirclement verdict.',
        );
      }
      if (margins) {
        try {
          final a = MarginAnalysis.compute(s);
          lines.addAll([
            'Abstract unity negative feedback; global positive-frequency roots, not sampled counts.',
            'Gain candidates: ${a.realContinuum ? "real-axis continuum" : "${a.gain.length} globally, ${a.gain.where((p) => p.inView).length} in view"}',
            'Phase candidates: ${a.unityContinuum ? "unity continuum" : "${a.phase.length} globally, ${a.phase.where((p) => p.inView).length} in view"}',
            'Conventional gain margin dB: ${a.conventionalGainDb ?? "withheld"}; phase margin degrees: ${a.conventionalPhaseDegrees ?? "withheld"}',
            if (a.summaryIssue != null) 'Summary guard: ${a.summaryIssue}',
            'Phase branch anchored: ${a.phaseAnchor}',
            for (final p in a.gain)
              'ω≈${p.interval.omega.toStringAsPrecision(8)}, gain candidate ${p.gainMarginDb ?? "withheld"} dB; ${p.direction.label}${p.critical ? "; exact critical hit" : ""}',
            for (final p in a.phase)
              'ω≈${p.interval.omega.toStringAsPrecision(8)}, principal ${p.principalPhase ?? "withheld"}°, branch offset ${p.phaseMargin ?? "withheld"}°; ${p.direction.label}',
            'Exact global root isolation with numerical midpoint estimates; withheld is not zero or infinity. No internal stability inference.',
          ]);
        } on FormatException catch (e) {
          lines.add('Margin analysis unavailable: ${e.message}');
        }
      } else if (resonance) {
        try {
          final a = ResonanceAnalysis.compute(s);
          lines.addAll([
            'DC |H|²: ${excerpt(a.dcSquared?.toString() ?? "undefined", 150)}; high-frequency |H|²: ${excerpt(a.infinitySquared.toString(), 150)}',
            'Strict positive frequency poles: ${a.poles}; DC pole: ${a.dcPole}',
            'Stationary: ${a.flat ? "flat magnitude" : "${a.extrema.length} in range; ${a.globalStationaryCount} globally"}; half-power: ${a.globalHalfPowerCount ?? "undefined"} globally',
            'Bandwidth status: ${a.bandwidthStatus.name}${a.bandwidth == null ? "" : "; ω≈${a.bandwidth!.interval.omega.isFinite && a.bandwidth!.interval.omega > 0 ? a.bandwidth!.interval.omega.toStringAsPrecision(10) : "outside numeric display"} rad/s; ${excerpt(a.bandwidth!.interval.label, 150)}"}',
            for (final p in a.extrema)
              '${p.kind.name} ω≈${p.interval.omega.toStringAsPrecision(8)} rad/s, gain≈${p.gainDb}dB; ${excerpt(p.interval.label, 100)}',
            'Half-power reference is the reduced finite nonzero DC magnitude; local extrema and global cutoff are classified algebraically, not from sampled plots.',
          ]);
        } on FormatException catch (e) {
          lines.add('Resonance analysis unavailable: ${e.message}');
        }
      } else if (criterion) {
        try {
          final a = NyquistCriterionStudy(s);
          a.verify();
          lines.addAll([
            'Assumption: abstract unity negative feedback, clockwise RHP contour.',
            'Original D+N: ${excerpt(a.originalCharacteristic.text, 350)}; reduced D+N: ${excerpt(a.reducedCharacteristic.text, 350)}',
            'Original denominator: ${a.originalOpen.summary}; characteristic: ${a.originalClosed?.summary ?? "identically zero"}',
            'Reduced P: ${a.reducedOpen.summary}; Z: ${a.reducedClosed?.summary ?? "identically zero"}',
            'Direct-feedthrough 1+L(∞): ${excerpt(a.limitOnePlusLoop.toString(), 150)}; well posed: ${a.wellPosed}',
            if (a.loop.canceled)
              'Canceled roots: ${a.canceledRoots.summary}; original axis cancellation: ${a.originalAxisCancellation}.',
            if (a.contourIssue != null)
              'Winding withheld: ${a.contourIssue}'
            else
              'Algebraic clockwise winding Ncw = Z − P = ${a.clockwise}; counterclockwise = ${a.counterclockwise}.',
            a.interpretation,
            'No internal-stability inference, and not a sampled winding calculation.',
          ]);
        } on FormatException catch (e) {
          lines.add('Criterion unavailable: ${e.message}');
        }
      } else
        try {
          final a = CrossoverAnalysis.compute(s);
          lines.add(
            'Unity gain: ${a.gainEverywhere ? "continuum" : "${a.gain.length} isolated in range; ${a.globalUnityCount} globally"}',
          );
          lines.add(
            'Negative-real phase: ${a.phaseRealEverywhere ? a.realAxisDescription : "${a.negativeReal.length} isolated in range; ${a.globalPhaseCandidates} global nonzero real-axis candidates"}',
          );
          for (final p in [...a.gain, ...a.negativeReal]) {
            lines.add(
              '${p.kind.name}: ω≈${p.interval.omega.toStringAsPrecision(8)} rad/s; multiplicity ${p.multiplicity}; ${p.direction.label}${p.originalUndefined ? "; original undefined" : ""}. ${excerpt(p.interval.label, 150)}',
            );
          }
          lines.add(
            'Exact t=ω² root isolation; near-root frequency approximations, not certified margins.',
          );
        } on FormatException catch (e) {
          lines.add('Crossover analysis unavailable: ${e.message}');
        }
    } else if (experiment != null && experiment.isRidgeRegression) {
      final s = experiment.ridgeRegression!;
      title = 'Ridge regularization';
      source = briefExact(experiment.source, 800);
      lines.addAll([
        briefExact(s.request, 1000),
        s.summary,
        'Chosen lambda: ${s.chosen.lambda}; validation MSE: ${briefExact(s.chosen.validationMse.toString())}',
        'Browsed lambda: ${s.current.lambda}; slope: ${briefExact(s.current.slope.toString())}; training MSE: ${briefExact(s.current.trainingMse.toString())}; validation MSE: ${briefExact(s.current.validationMse.toString())}',
        'Final test at validation choice: ${s.finalTestMse == null ? "not evaluated" : briefExact(s.finalTestMse.toString())}',
        'Training prefix fits; validation selects smallest tied lambda; final test does not tune. Unpenalized intercept.',
      ]);
    } else if (experiment != null && experiment.isProbabilityCalibration) {
      final s = experiment.probabilityCalibration!;
      title = 'Probability calibration';
      source = briefExact(experiment.source, 800);
      lines.addAll([
        briefExact(s.request, 1000),
        s.summary,
        'Brier: A=${briefExact(s.metricsA.brier.toString())}; B=${briefExact(s.metricsB.brier.toString())}',
        'Bin-weighted mean absolute gap: A=${briefExact(s.metricsA.ece.toString())}; B=${briefExact(s.metricsB.ece.toString())}',
        'AUC: A=${s.metricsA.ranking.rocAuc ?? "undefined"}; B=${s.metricsB.ranking.rocAuc ?? "undefined"}; AP: A=${s.metricsA.ranking.averagePrecision ?? "undefined"}; B=${s.metricsB.ranking.averagePrecision ?? "undefined"}',
        'Accuracy at 1/2: A=${s.metricsA.classification.accuracy}; B=${s.metricsB.classification.accuracy}',
        'Selected bin ${s.metricsA.bins[s.selected].label}: A n=${s.metricsA.bins[s.selected].count}; B n=${s.metricsB.bins[s.selected].count}',
        'Descriptive finite-sample reliability only. Brier is not calibration alone; empty bins undefined.',
      ]);
    } else if (experiment != null && experiment.isLogisticTraining) {
      final s = experiment.logisticTraining!;
      title = 'Logistic regression training';
      source = briefExact(experiment.source, 800);
      lines.addAll([
        briefExact(s.request, 1000),
        s.summary,
        'Training-only scaling: origin ${s.origin}; offset ${s.offset}; scale ${s.scale}',
        'Gradient updates: ${s.steps}; weight ≈ ${s.weight}; bias ≈ ${s.bias}; initial loss ≈ ${s.lossHistory.first}',
        'Training cross-entropy ≈ ${s.training.loss}; accuracy ${s.training.accuracy}; TP/TN/FP/FN: ${s.training.tp}/${s.training.tn}/${s.training.fp}/${s.training.fn}',
        'Held-out cross-entropy ≈ ${s.holdout.loss}; accuracy ${s.holdout.accuracy}; TP/TN/FP/FN: ${s.holdout.tp}/${s.holdout.tn}/${s.holdout.fp}/${s.holdout.fn}',
        'Threshold ${s.threshold}; training prefix only, floating-point logit calculations. No calibration or unseen-data guarantee.',
      ]);
    } else if (experiment != null && experiment.isRankingCurves) {
      final s = experiment.rankingCurves!;
      title = 'ROC and precision–recall';
      source = briefExact(experiment.source, 800);
      lines.addAll([
        briefExact(s.request, 1000),
        s.summary,
        'Positives: ${s.positives}; negatives: ${s.negatives}; prevalence: ${s.prevalence}',
        'ROC trapezoid AUC: ${s.rocAuc ?? "undefined"}; independent rank AUC: ${s.rankAuc ?? "undefined"}',
        'Average precision (noninterpolated AP): ${s.averagePrecision ?? "undefined"}',
        'Selected point ${s.selected}: ${s.current.label}; TP=${s.current.tp}, TN=${s.current.tn}, FP=${s.current.fp}, FN=${s.current.fn}',
        'Tied scores enter simultaneously. Precision undefined at no predicted positives; AP is not trapezoidal PR area.',
      ]);
    } else if (experiment != null && experiment.isBinaryClassification) {
      final s = experiment.binaryClassification!;
      title = 'Binary classification';
      source = briefExact(experiment.source, 800);
      lines.addAll([
        briefExact(s.request, 1000),
        s.summary,
        'Threshold: ${s.threshold} (score ≥ threshold predicts 1)',
        'TP=${s.tp}, TN=${s.tn}, FP=${s.fp}, FN=${s.fn}',
        'Accuracy: ${s.accuracy}; precision: ${s.precision ?? "undefined"}; recall: ${s.recall ?? "undefined"}',
        'Specificity: ${s.specificity ?? "undefined"}; FPR: ${s.falsePositiveRate ?? "undefined"}; F1: ${s.f1 ?? "undefined"}; balanced accuracy: ${s.balancedAccuracy ?? "undefined"}',
        'Supplied scores only, no training or calibration. Zero denominator is undefined.',
      ]);
    } else if (experiment != null && experiment.isGradientDescent) {
      final s = experiment.gradientDescent!;
      title = 'Gradient descent lab';
      source = briefExact(experiment.source, 800);
      lines.addAll([
        s.request,
        s.summary,
        s.outcome,
        'Exact factor(s): ${s.factors.join(", ")}; selected iteration: ${s.selected}',
        'Selected x: ${briefExact(s.current.position.join(", "), 320)}; gradient: ${briefExact(s.current.gradient.join(", "), 320)}',
        'Initial loss: ${briefExact(s.trajectory.first.loss.toString())}; selected loss: ${briefExact(s.current.loss.toString())}',
        'Separable convex quadratic and deterministic fixed rate; plots approximate.',
      ]);
    } else if (experiment != null && experiment.isWeightedComparison) {
      final s = experiment.weightedComparison!;
      title = 'Weighted model comparison';
      source = briefExact(experiment.source, 800);
      lines.addAll([
        s.request,
        s.summary,
        'Pooled A: ${s.pooledA} = ${s.pooledA.rate ?? "undefined"}; pooled B: ${s.pooledB} = ${s.pooledB.rate ?? "undefined"}',
        'Strict subgroup reversal: ${s.reversal}',
        'Shared weights: ${s.weights.join(", ")}; standardized A: ${s.standardizedA ?? "undefined"}; B: ${s.standardizedB ?? "undefined"}',
        'Positive-weight missing groups make standardized scores undefined; zero-weight groups omitted. Descriptive arithmetic only, not causal evidence.',
      ]);
    } else if (experiment != null && experiment.isBinomialInterval) {
      final s = experiment.binomialInterval!;
      title = 'Binomial confidence intervals';
      source = briefExact(experiment.source, 800);
      lines.addAll([
        s.request,
        s.summary,
        'Observed proportion: ${s.estimate}; equal-tail cutoff: ${s.tailCutoff}',
        'Interval ≈ [${s.lower.approximate}, ${s.upper.approximate}]',
        'Exact endpoint brackets: ${s.lower.bracket}, ${s.upper.bracket}',
        'Hypothetical p: ${s.probe}; included: ${s.includesProbe}; coverage: ${briefExact(s.coverage.toString())}',
        'Fixed IID Bernoulli trials. Repeated-sampling confidence, not posterior probability.',
      ]);
    } else if (experiment != null && experiment.isSamplingDistribution) {
      final s = experiment.samplingDistribution!;
      title = 'Sampling distributions';
      source = briefExact(experiment.source, 800);
      lines.addAll([
        briefExact(s.request, 1200),
        s.summary,
        'Population mean: ${briefExact(s.populationMean.toString())}; variance: ${briefExact(s.populationVariance.toString())}',
        'Sample mean expectation: ${briefExact(s.distributionMean.toString())}; variance: ${briefExact(s.distributionVariance.toString())}; standard error ≈ ${s.standardError}',
        'Threshold: ${s.threshold}; P(equal)=${briefExact(s.atThreshold.toString())}; P(at most)=${briefExact(s.atMost.toString())}; P(at least)=${briefExact(s.atLeast.toString())}',
        'Exact finite IID sampling with replacement; no normal approximation or inference about an unknown population.',
      ]);
    } else if (experiment != null && experiment.isJointProbability) {
      final s = experiment.jointProbability!;
      title = 'Joint probability';
      source = briefExact(experiment.source, 800);
      lines.addAll([
        briefExact(s.request, 1400),
        s.summary,
        'Input total: ${s.total}',
        'Selected X=${s.x[s.row]}, Y=${s.y[s.column]}; joint: ${briefExact(s.selected.toString())}; marginal product: ${briefExact(s.independentProduct.toString())}',
        'P(Y|X): ${s.conditionalY == null ? "undefined (zero evidence)" : briefExact(s.conditionalY![s.column].toString())}; P(X|Y): ${s.conditionalX == null ? "undefined (zero evidence)" : briefExact(s.conditionalX![s.row].toString())}',
        s.independent ? 'Independent' : 'Dependent',
        'E[X]: ${briefExact(s.meanX.toString())}; E[Y]: ${briefExact(s.meanY.toString())}',
        'Var(X): ${briefExact(s.varianceX.toString())}; Var(Y): ${briefExact(s.varianceY.toString())}',
        'Covariance: ${briefExact(s.covariance.toString())}; correlation (approx.): ${s.correlation ?? "undefined or numeric display withheld"}',
        'Exact finite distribution moments; empirical counts are not population inference.',
      ]);
    } else if (experiment != null && experiment.isRcSampling) {
      final s = experiment.rcSampling!, p = s.selected;
      title = 'RC sampling comparison';
      source = briefExact(experiment.source, 800);
      lines.addAll([
        s.request,
        s.summary,
        'R=${s.resistance} ohm; C=${s.capacitanceUf} µF; τ=${s.tau} s; T=${s.period} s',
        'Ideal pole ≈ ${s.idealPole}',
        for (final m in RcSamplingMethod.values)
          '${m.label}: exact pole ${s.coefficient(m)}; ${s.classification(m)}; max error ≈ ${s.maxError(m)} V',
        'k=${s.index}; t=${p.time} s; ideal ≈ ${p.ideal} V; selected numerical exact ${briefExact(p.value(s.method).toString())} V; error ≈ ${p.error(s.method)} V',
        'Ideal analytic solution evaluated approximately; numerical recurrences use exact rational arithmetic. Same sample times, no physical hardware claim.',
      ]);
    } else if (experiment != null && experiment.isUnitCircle) {
      final s = experiment.unitCircle!, c = s.counts;
      title = 'Unit-circle stability';
      source = briefExact(experiment.source, 800);
      lines.addAll([
        s.request,
        s.expression,
        c.classification,
        'Inside: ${c.inside}; on: ${c.boundary}; outside: ${c.outside}',
        'At -1: ${c.minusOne}; +1: ${c.plusOne}; 0: ${c.zero}',
        'Mapped F(s): ${briefExact(s.mapped.text, 1000)}',
        for (final row in s.rows)
          'Degree ${row.degree}: |${briefExact(row.constant.toString(), 100)}| ${row.passes ? "<" : "≥"} |${row.lead}|; ${row.passes ? "pass" : "strict test fails"}',
        'Exact projected Routh and independent strict Schur agree; root counts, not approximate locations.',
      ]);
    } else if (experiment != null && experiment.isDifferenceEquation) {
      final s = experiment.differenceEquation!, p = s.selected;
      title = 'Difference equations';
      source = briefExact(experiment.source, 800);
      lines.addAll([
        s.request,
        s.summary,
        s.equation,
        'k=${p.k}; total ${briefExact(p.total.toString())}; zero-input ${briefExact(p.zeroInput.toString())}; zero-state ${briefExact(p.zeroState.toString())}; impulse ${briefExact(p.impulse.toString())}',
        s.transformRelation,
        s.transfer,
        if (s.canceled) s.reducedTransfer,
        'Exact finite recurrence verified against zero-state convolution and superposition. Formal unilateral relation, no infinite-time stability claim.',
      ]);
    } else if (experiment != null && experiment.isZTransform) {
      final s = experiment.zTransform!;
      title = 'Z-transform';
      source = briefExact(experiment.source, 800);
      lines.addAll([
        s.request,
        s.summary,
        briefExact(s.formula, 1200),
        'ROC: ${s.rocLabel}; unit circle included: ${s.unitCircleIncluded}',
        'Selected x[${s.index}] = ${briefExact(s.selected.toString())}',
        'Probe: ${exactComplexText(s.z)}; ${s.inRoc ? briefExact(exactComplexText(s.probeValue)) : "outside ROC; transform undefined"}',
        'Window sum: ${briefExact(exactComplexText(s.partial))}',
        if (s.omitted != null)
          'Omitted contribution: ${briefExact(exactComplexText(s.omitted))}',
        'Exact sums and convergence criteria for finite or one-sided geometric sequences; finite sample plots are not convergence evidence.',
      ]);
    } else if (experiment != null && experiment.isLocusGeometry) {
      final s = experiment.locusGeometry!;
      title = 'Root-locus geometry';
      source = experiment.source.length > 800
          ? experiment.source.substring(0, 800) + '…'
          : experiment.source;
      lines.addAll([
        s.request,
        s.summary,
        'Centroid: ${s.centroid}; angles: ${s.angles.join(", ")} degrees',
        'Positive intervals: ${s.intervals.where((i) => i.positiveGain).map((i) => i.label).join(", ")}',
        'Canceled factors: ${s.canceled.join(", ")}',
        'Stationary points: ${s.stationary.length}',
        for (final p in s.stationary)
          '${p.location}; ${p.gainLabel}; ${p.kind}',
        s.probeLabel,
        'Original left: ${s.originalCounts.left}; axis: ${s.originalCounts.axis}; right: ${s.originalCounts.right}',
        'Reduced left: ${s.reducedCounts.left}; axis: ${s.reducedCounts.axis}; right: ${s.reducedCounts.right}',
        'Certified real intervals and stationary root isolation; rays are asymptotes, not full trajectories.',
      ]);
    } else if (experiment != null && experiment.isRootLocus) {
      final s = experiment.rootLocus!;
      title = 'Root locus';
      source = experiment.source;
      lines.addAll([
        s.request,
        s.characteristic.expression,
        s.summary,
        'Left: ${s.analysis.left}; axis: ${s.analysis.axis}; right: ${s.analysis.right}',
        s.meetingLabel,
        s.boundaryLabel,
        for (final p in s.poles) p.expression,
        'Exact characteristic and Routh counts; figure approximates pole positions.',
      ]);
    } else if (experiment != null && experiment.isRouthStability) {
      final s = experiment.routhStability!, a = s.analysis;
      title = 'Routh–Hurwitz stability';
      String excerpt(String x, int n) => x.length <= n
          ? x
          : '${x.substring(0, n)}… [excerpt; full analysis in saved study]';
      source = excerpt(experiment.source, 800);
      lines.addAll([
        s.summary,
        excerpt(s.expression, 900),
        a.classification,
        'Left: ${a.left}; imaginary axis: ${a.axis}; right: ${a.right}; origin: ${a.origin}',
        'Zero pivots: ${a.zeroPivots}; zero rows: ${a.zeroRows}',
        for (final r in a.rows)
          's^${r.power} first sign ${r.firstSign > 0 ? "+" : "−"}; ${excerpt(r.cells.first, 260)}',
        if (a.shiftLeftSigns != null)
          'Shifted signs P(s+ε): ${a.shiftLeftSigns}; P(s−ε): ${a.shiftRightSigns}',
        'Exact rational/infinitesimal Routh algebra, root counts including multiplicity, not pole locations or internal stability of an unspecified realization.',
      ]);
    } else if (experiment != null && experiment.isBlockAlgebra) {
      final s = experiment.blockAlgebra!;
      title = 'Block-diagram algebra';
      String excerpt(String x, int n) => x.length <= n
          ? x
          : '${x.substring(0, n)}… [excerpt; full exact input and result in saved study]';
      source = excerpt(experiment.source, 700);
      lines.addAll([
        s.summary,
        'Edited study: ${excerpt(s.request, 800)}',
        s.signalEquation,
        'Y/R = ${s.connection.formula} = ${s.substitution}',
        'Unreduced: ${excerpt(s.rawTransfer, 1800)}',
        'Reduced: ${excerpt(s.reducedTransfer, 1800)}',
        if (s.canceled)
          'Exact factor: ${excerpt(s.common.text, 800)}; original candidate modes retained.',
        'Original denominator order ${s.rawDenominator.degree}; reduced order ${s.reducedDenominator.degree}',
        'DC gain: ${excerpt(s.dcGain?.toString() ?? "undefined", 400)}',
        'Probe s=${s.probe}; direct=${excerpt(s.directAt?.toString() ?? "undefined", 800)}; reduced=${excerpt(s.reducedAt?.toString() ?? "undefined", 800)}',
        'Exact canonical decimal rational algebra; high-order stability not determined; reduced external stability is not internal stability.',
      ]);
    } else if (experiment != null && experiment.isStepPerformance) {
      final s = experiment.stepPerformance!, m = s.metrics;
      title = 'Step response measurements';
      source = experiment.source;
      lines.addAll([
        s.summary,
        'Edited study: ${s.request}',
        s.transfer.transfer,
        if (s.transfer.canceled)
          'Reduced: ${s.transfer.reducedTransfer}; original free modes not included.',
        'Natural frequency: ${s.naturalFrequency ?? "undefined"}; damping ratio: ${s.dampingRatio ?? "undefined"}; pole time constant: ${s.timeConstant ?? "undefined"}',
        'Zero-state final: ${s.transfer.stepFinal ?? "undefined"}',
        if (m.issue != null)
          m.issue!
        else ...[
          '10% crossing: ${m.t10} s; 90% crossing: ${m.t90} s; rise: ${m.riseTime} s',
          'Peak time: ${m.peakTime ?? "no finite peak"}; percent overshoot: ${m.positiveOvershootBelowPrecision ? "positive below numeric precision" : m.overshootPercent}',
          '${s.tolerancePercent}% settling: ${m.settlingTime ?? "not determined"} s; sufficient envelope bound: ${m.settlingBound} s',
        ],
        'Only canonical stable constant-numerator zero-state step responses; analytical crossings and sufficient settling bound are separate from finite plot horizon.',
      ]);
    } else if (experiment != null && experiment.isTransferResponse) {
      final s = experiment.transferResponse!, curve = s.curve;
      title = 'Transfer function and response';
      source = experiment.source;
      lines.addAll([
        s.summary,
        'Edited model: ${s.request}',
        s.ode,
        s.laplaceInitial,
        s.inputTransform,
        s.transfer,
        s.impulseExpression,
        if (s.canceled || s.zeroTransfer)
          'Reduced: ${s.reducedTransfer}; original free modes retained.',
        'Original poles: ${s.original.poles.map((p) => p.expression).join(", ")}; ${s.original.stabilityLabel}',
        'External poles: ${s.external.poles.map((p) => p.expression).join(", ")}; ${s.biboStable ? "BIBO stable" : "not BIBO stable"}',
        'DC gain: ${s.dcGain ?? "undefined"}',
        if (s.stepFinal != null) 'Zero-state step limit: ${s.stepFinal}',
        if (curve.issue != null)
          curve.issue!
        else
          'Final sample: forced ${curve.points.last.forced}, free ${curve.points.last.free}, total ${curve.points.last.total}',
        'Exact canonical decimal transfer algebra; finite-horizon response uses a numerical matrix exponential, not hardware validation.',
      ]);
    } else if (experiment != null && experiment.isControlState) {
      final s = experiment.controlState!, t = s.trajectory;
      title = 'Eigenvalues and state stability';
      source = experiment.source;
      lines.addAll([
        s.summary,
        'Edited model: ${s.request}',
        s.characteristic,
        'Trace: ${s.trace}; determinant: ${s.determinant}; discriminant: ${s.discriminant}',
        s.rootKind,
        for (final e in s.eigenvalues)
          'Eigenvalue: ${e.expression}${e.exactDirection == null ? (e.symbolicDirection == null ? "" : "; symbolic eigenvector ${e.symbolicDirection}") : "; exact eigenvector (${e.exactDirection!.join(", ")})"}',
        s.stabilityEvidence,
        if (t.issue != null)
          t.issue!
        else
          'Final numerical state: (${t.states.last.join(", ")})',
        'Autonomous two-state model; exact classification on canonical stored decimals; finite-horizon figures approximate. No forced response or hardware claim.',
      ]);
    } else if (experiment != null && experiment.isElimination) {
      final m = experiment.elimination!, a = m.analysis;
      title = 'Matrix elimination';
      String excerpt(String v, int max) => v.length <= max
          ? v
          : '${v.substring(0, max)}… [excerpt; full values in saved study]';
      source = excerpt(experiment.source, 700);
      lines.addAll([
        m.summary,
        'Edited request: ${excerpt(m.request, 1500)}',
        'Rank(A): ${a.rank}; nullity: ${a.nullity}',
        if (a.rankAugmented != null) 'Rank([A | b]): ${a.rankAugmented}',
        'Determinant: ${a.determinant ?? "undefined for nonsquare A"}',
        if (m.square) excerpt(a.determinantExplanation, 700),
        if (m.square && a.inverse == null) 'Singular: no inverse',
        excerpt(a.solutionText, 1200),
        'RREF: ${excerpt(exactRowsText(a.rref), 1500)}',
        if (a.inverse != null)
          'Inverse: ${excerpt(exactRowsText(a.inverse!), 1500)}',
        if (a.nullBasis.isNotEmpty)
          'Null basis: ${excerpt(exactRowsText(a.nullBasis), 1200)}',
        'Exact row reduction, separately verified solution, null-space residuals and inverse. Approximate equation geometry only.',
      ]);
    } else if (experiment != null && experiment.isMatrix) {
      final m = experiment.matrix!;
      title = 'Matrix workbench';
      String excerpt(String value, int limit) => value.length <= limit
          ? value
          : '${value.substring(0, limit)}… [excerpt; full values in saved study]';
      source = excerpt(experiment.source, 700);
      lines.addAll([
        m.summary,
        'Edited operation: ${excerpt(m.request, 2200)}',
        'Exact result: ${excerpt(m.resultLiteral, 4000)}',
        excerpt(m.derivation(0, 0), 1500),
        'Exact arithmetic on stored canonical decimal values; 2D geometry and heatmap colors are approximate.',
      ]);
    } else if (experiment != null && experiment.isVectorSpan) {
      final study = experiment.vectorSpan!, a = study.analysis;
      title = 'Vector span and basis';
      source = experiment.source.length > 700
          ? '${experiment.source.substring(0, 700)}… [excerpt; full source retained in saved study]'
          : experiment.source;
      lines.addAll([
        'Ambient dimension: ${study.dimensions}; generators: ${study.count}; rank: ${a.rank}',
        for (final (i, v) in study.generators.indexed)
          'v${i + 1} = ${vectorText(v.values, exact: true)}',
        'Target: ${vectorText(study.target.values, exact: true)}',
        'Coefficients: ${study.coefficients.join(", ")}',
        'Computed linear combination: ${vectorText(study.combination, exact: true)}',
        'Original basis generators: ${a.basisIndices.isEmpty ? "none (zero span)" : a.basisIndices.map((i) => "v${i + 1}").join(", ")}',
        'Exact membership: ${a.inSpan ? "target in span" : "target outside span"}',
        if (a.solution != null)
          'One exact coefficient solution (free coordinates zero): ${a.solution!.join(", ")}',
        'Current combination equals target: ${study.combinationMatchesTarget ? "yes" : "no"}',
        if (a.orthonormal == null)
          'Numerical orthogonalization unavailable: directions too close for stable normalization.'
        else
          'Approximate orthogonal-projection residual norm: ${_n(study.residualNorm)}',
        'Rank, dependencies and membership use exact canonical stored decimals. Projections are approximate, computed over all coordinates. Component previews are abbreviated; full inputs remain in the saved study.',
      ]);
    } else if (experiment != null && experiment.isCategoryCounts) {
      final c = experiment.categoryCounts!;
      title = 'Category counts';
      source = experiment.source;
      lines.addAll([
        for (final row in c.rows) '${row.label}: ${row.count}',
        c.summary,
        c.leaderDescription,
        'Largest − smallest: ${c.gap}',
        'Responses are not necessarily distinct people; labels and counts are learner supplied.',
      ]);
    } else if (experiment != null && experiment.isNumeracy) {
      final n = experiment.numeracy!;
      title = n.operation.label;
      source = experiment.source;
      lines.addAll([
        'Computed result: ${n.equation}',
        n.explanation,
        'Exact rational arithmetic; bar lengths are illustrative.',
      ]);
    } else if (experiment != null && experiment.isGeometry) {
      title = '${experiment.geometry!.kind.label} geometry study';
      source = experiment.source;
      final g = experiment.geometry!;
      lines.addAll([
        if (g.angleType != null)
          'Saved angle: ${g.a}°; classification: ${g.angleType}'
        else ...[
          'Saved first length: ${g.a} cm',
          if (g.b != null) 'Saved second length: ${g.b} cm',
          'Computed area: ${g.area} cm²',
          'Computed perimeter: ${g.perimeter} cm',
          if (g.hypotenuse != null) 'Computed hypotenuse: ${g.hypotenuse} cm',
        ],
        'Assumptions: Euclidean plane geometry; explicit centimeters or degrees, floating-point results. No physical measurement or automatic shape detection.',
      ]);
    } else if (experiment != null && experiment.isFractions) {
      title = 'Fraction study';
      source = experiment.source;
      final f = experiment.fractions!;
      lines.addAll([
        'Operation: ${f.operation.label}',
        'Saved first fraction: ${f.a.text}',
        if (f.b != null) 'Saved second fraction: ${f.b!.text}',
        if (f.b != null)
          'Common denominator: ${f.commonDenominator}; equivalent numerators ${f.commonA}, ${f.commonB}',
        'Computed result: ${f.equation}',
        if (f.result != null) 'Simplest form: ${f.result!.reduced.text}',
        'Assumptions: exact integer ratios of equal wholes, proper nonnegative input fractions, denominator 1–12.',
      ]);
    } else if (experiment != null && experiment.isArithmetic) {
      title = 'Whole-number arithmetic study';
      source = experiment.source;
      final a = experiment.arithmetic!;
      lines.addAll([
        'Operation: ${a.operation.label}',
        'Saved numbers: ${a.a}, ${a.b}',
        'Computed result: ${a.equation}',
        if (a.operation.name == 'divide')
          'Check: ${a.b} × ${a.result} + ${a.remainder} = ${a.a}',
        'Assumptions: exact whole numbers within bounded counting model; division gives quotient and remainder.',
      ]);
    } else if (experiment != null && experiment.isUncertainty) {
      title = 'Measurement uncertainty study';
      source = experiment.source;
      final u = experiment.uncertainty!;
      lines.addAll([
        'Operation: ${u.operation.expression}',
        'Saved a: ${_n(u.a)} ± ${_n(u.ua)} ${u.unitA.symbol}; b: ${_n(u.b)} ± ${_n(u.ub)} ${u.unitB.symbol}',
        'Canonical a: ${_n(u.canonicalA)} ± ${_n(u.canonicalUa)} ${u.unitA.quantity.canonicalSymbol}; b: ${_n(u.canonicalB)} ± ${_n(u.canonicalUb)} ${u.unitB.quantity.canonicalSymbol}',
        'Supplied correlation ρ: ${_n(u.rho)}',
        'Sensitivity ∂f/∂a: ${_n(u.sensitivityA)}; ∂f/∂b: ${_n(u.sensitivityB)} (canonical units)',
        'Variance terms: a = ${_n(u.varianceA)}; b = ${_n(u.varianceB)}; covariance = ${_n(u.covarianceTerm)}',
        'Computed result: ${_n(u.result)} ± ${_n(u.combinedUncertainty)} ${u.resultUnit} (standard uncertainty)',
        'Relative standard uncertainty: ${_n(u.relativePercent)} %',
        'Assumptions: supplied standard uncertainties and correlation; first-order local linear model, bounded inputs. No instrument uncertainty, coverage interval, or measured accuracy inferred. Products/quotients require each relative input uncertainty at most 20%; this is a worksheet restriction, not assurance of accuracy. A zero result uncertainty from first-order cancellation need not be physically exact.',
      ]);
    } else if (experiment != null && experiment.isUnits) {
      title = 'Unit conversion study';
      source = experiment.source;
      final u = experiment.units!;
      lines.addAll([
        'Quantity group: ${u.quantity.label}',
        'Saved value: ${_n(u.value)} ${u.from.symbol}; target: ${u.to.symbol}',
        'Canonical = (${_n(u.value)} + ${_n(u.from.shift)}) × ${_n(u.from.scale)} = ${_n(u.canonical)} ${u.quantity.canonicalSymbol}',
        'Target = ${u.targetExpression}',
        'Computed result: ${_n(u.result)} ${u.to.symbol}',
        'Assumptions: bounded defined scale factors and offsets, finite floating-point arithmetic. Absolute temperatures and differences are separate quantities. No physical law or measured accuracy inferred.',
      ]);
    } else if (experiment != null && experiment.isWaves) {
      title = 'Wave superposition study';
      source = experiment.source;
      final w = experiment.waves!,
          s = w.atFractions(experiment.probe!, experiment.fraction!);
      lines.addAll([
        'Equation: y = A₁ sin(2π(x/λ − ft)) + A₂ sin(2π(x/λ − ft) + φ)',
        'Saved amplitudes: ${_n(w.amplitudeA)} cm and ${_n(w.amplitudeB)} cm',
        'Saved common wavelength: ${_n(w.wavelength)} m; frequency: ${_n(w.frequency)} Hz',
        'Saved phase offset: ${_n(w.phaseDegrees)} degrees',
        'Calculated resultant amplitude: ${_n(w.resultantAmplitude)} cm (${w.interference})',
        'Calculated period: ${_n(w.period)} s; wave speed: ${_n(w.speed)} m/s',
        'Selected probe: ${_n(s.x)} m; selected time: ${_n(s.time)} s',
        'Computed wave 1: ${_n(s.a)} cm; wave 2: ${_n(s.b)} cm; sum: ${_n(s.sum)} cm',
        'Assumptions: ideal linear sine waves with the same wavelength, frequency, direction and fixed phase offset; no attenuation, boundaries or material-specific prediction. No energy or intensity inference; calculated displacements, not measured data.',
      ]);
    } else if (experiment != null && experiment.isThermal) {
      title = 'Thermal relaxation study';
      source = experiment.source;
      final t = experiment.thermal!, s = t.atFraction(experiment.fraction!);
      lines.addAll([
        'Equation: T(t) = Ta + (T₀ − Ta) exp(−kt)',
        'Saved initial temperature: ${_n(t.initialTemperature)} °C; ambient: ${_n(t.ambientTemperature)} °C',
        'Saved relaxation constant: ${_n(t.rateConstant)} 1/s',
        'Observation time: ${_n(t.duration)} s; selected time: ${_n(s.time)} s',
        'Computed object temperature: ${_n(s.temperature)} °C (${t.direction})',
        'Signed temperature gap: ${_n(s.gap)} °C; change rate: ${_n(s.rate)} °C/s',
        'Remaining initial gap fraction: ${_n(s.remainingFraction)}',
        'Time constant: ${_n(t.timeConstant)} s; half-gap time constant: ${_n(t.halfGapTime)} s',
        'Assumptions: uniform object temperature, constant ambient and positive k, no phase change, heat generation or radiation model. Calculated teaching model, not measured data or material-specific prediction.',
      ]);
    } else if (experiment != null && experiment.isEnzyme) {
      title = 'Enzyme saturation study';
      source = experiment.source;
      final e = experiment.enzyme!, s = e.at(e.substrate);
      lines.addAll([
        'Equation: v = Vmax × S / (Km + S)',
        'Saved substrate: ${_n(e.substrate)} mM',
        'Saved Km: ${_n(e.km)} mM; Vmax: ${_n(e.vmax)} mM/s',
        'Graph range: 0–${_n(e.range)} mM',
        'Computed initial rate: ${_n(s.rate)} mM/s',
        'Fraction of limiting rate: ${_n(s.fractionOfMax)}',
        'Local rate slope: ${_n(s.slope)} 1/s',
        'Half-max concentration: ${_n(e.halfMaxSubstrate)} mM; 90% concentration: ${_n(e.ninetyPercentSubstrate)} mM',
        'Assumptions: single-substrate steady-state initial-rate relationship with constant parameters, no cooperativity, inhibition or competing pathways. Fraction of Vmax is not binding occupancy. Abstract calculation, not measured data or a specific enzyme or procedure.',
      ]);
    } else if (experiment != null && experiment.isKinetics) {
      title = 'Reaction kinetics study';
      source = experiment.source;
      final k = experiment.kinetics!, s = k.atFraction(experiment.fraction!);
      lines.addAll([
        'Saved reaction order: ${k.order.number} (${k.order.label})',
        'Integrated law: ${k.order.equation}',
        'Saved initial A: ${_n(k.initialConcentration)} mol/L',
        'Saved k: ${_n(k.rateConstant)} ${k.order.rateConstantUnit}',
        'Observation time: ${_n(k.duration)} s; selected time: ${_n(s.time)} s',
        'Half-life: ${_n(k.halfLife)} s',
        'Calculated remaining A: ${_n(s.reactant)} mol/L; product B: ${_n(s.product)} mol/L',
        'Calculated disappearance rate: ${_n(s.rate)} mol/L/s',
        'Assumptions: abstract irreversible A → B, 1:1, constant k and fixed volume, no reverse or parallel reactions or transport limitations. Zero order stops at depletion. Calculated model, not measured data or a chemical-specific procedure.',
      ]);
    } else if (experiment != null && experiment.isPractice) {
      title = experiment.practice!.isPhysics
          ? 'Physics practice attempt'
          : 'Algebra practice attempt';
      source = experiment.source;
      lines.addAll(experiment.practice!.reportLines);
    } else if (experiment != null && experiment.isSolve) {
      title = 'Equation solving study';
      source = experiment.source;
      final s = experiment.solve!, f = s.formula;
      final v = f.model.variables.firstWhere((v) => v.symbol == s.unknown);
      final derivation = BalanceDerivation.tryBuild(
        problem: WrittenSolveProblem.tryParse(s.question ?? ''),
        result: s.result,
        lower: s.lower,
        upper: s.upper,
      );
      lines.addAll([
        'Equation: ${f.model.equation}',
        'Unknown: ${s.unknown} ${v.unit}'.trimRight(),
        if (s.isBalance)
          'Balance condition: left side − right side = 0 (fixed)'
        else
          'Target: ${s.target} ${f.model.unit}'.trimRight(),
        if (s.isBalance) 'Exact rational polynomial algebra determines the balance; plotted values and numerical candidates use floating-point evaluation.',
        if (s.result.balanceDenominator != null &&
            s.result.balanceDenominator! > 1)
          'Exact polynomial: multiply the difference by ${s.result.balanceDenominator} to clear constant denominators.',
        'Saved interval: ${s.lower} to ${s.upper}',
        for (final fixed in f.model.variables.where(
          (v) => v.symbol != s.unknown,
        ))
          'Fixed ${fixed.symbol} = ${f.values[fixed.symbol]} ${fixed.unit}'
              .trimRight(),
        s.result.message,
        for (final r in s.result.solutions)
          '${s.unknown} ≈ ${r.value} ${v.unit}; check ${f.model.output} ≈ ${r.output} ${f.model.unit}'
              .trimRight(),
        if (derivation != null) ...derivation.reportLines,
        'Assumptions: bounded real numerical solving for structurally recognized quadratic/linear equations or one quotient; not a general symbolic proof. No alternative is applied automatically.',
      ]);
    } else if (experiment != null && experiment.isIntegral) {
      title = 'Definite integral study';
      source = experiment.source;
      final integral = experiment.integral!,
          formula = integral.formula,
          e = integral.estimate;
      final unit = integral.unit;
      String area(double value) =>
          '${_n(value)}${unit.isEmpty ? '' : ' $unit'}';
      lines.addAll([
        'Equation: ${formula.model.equation}',
        'Integration variable: ${formula.axis}',
        for (final v in formula.model.variables.where(
          (v) => v.symbol != formula.axis,
        ))
          'Fixed ${v.symbol} = ${_n(formula.values[v.symbol])} ${v.unit}'
              .trimRight(),
        'Graph domain: ${formula.domainMin} to ${formula.domainMax}',
        'Saved interval: ${integral.start} to ${integral.end}',
        'Midpoint rectangles: ${integral.rectangles}',
        'Signed integral (numerical estimate): ${area(e.signed)}',
        'Geometric area (numerical estimate): ${area(e.geometric)}',
        'Midpoint signed approximation: ${area(e.midpointSigned)}',
        'Midpoint geometric approximation: ${area(e.midpointGeometric)}',
        'Observed grid disagreement: ${area(e.disagreement)}',
        'Assumptions: finite sampled Simpson and shifted Gauss quadrature; not a proof of continuity, integrability or an error bound. No improper or symbolic integration, no inferred physical meaning.',
      ]);
    } else if (experiment != null && experiment.isBinomial) {
      title = 'Binomial probability study';
      source = experiment.source;
      final b = experiment.binomial!;
      lines.addAll([
        'Saved trials: ${b.trials}',
        'Saved success probability: ${_n(b.probability)}',
        'Selected inclusive interval: ${b.lower}–${b.upper}',
        'Computed interval probability: ${_n(b.intervalProbability)}',
        'Mean: ${_n(b.mean)}; variance: ${_n(b.variance)}',
        'Assumptions: independent Bernoulli trials with constant p and fixed n. Theoretical probability, not observed data.',
      ]);
    } else if (experiment != null && experiment.isPh) {
      title = 'pH dilution study';
      source = experiment.source;
      final ph = experiment.ph!,
          initial = ph.at(1),
          finalState = ph.at(ph.dilution);
      lines.addAll([
        'Saved model: ${ph.kind.label}',
        'Saved starting formal concentration: ${_n(ph.concentration)} mol/L',
        'Saved dilution factor: ${_n(ph.dilution)}',
        'Final formal concentration: ${_n(ph.finalConcentration)} mol/L',
        'Initial pH: ${_n(initial.ph)}; final pH: ${_n(finalState.ph)}',
        'Final pOH: ${_n(finalState.poh)}',
        '[H⁺]: ${_n(finalState.hydrogen)} mol/L; [OH⁻]: ${_n(finalState.hydroxide)} mol/L',
        'Assumptions: fully dissociated ideal monoprotic acid or monobasic base at 25 °C, Kw = 1e-14, activity approximated by concentration. No mixtures, weak acids, buffers or lab procedure.',
      ]);
    } else if (experiment != null && experiment.isGas) {
      title = 'Ideal gas study';
      source = experiment.source;
      final gas = experiment.gas!;
      lines.addAll([
        'Saved amount: ${_n(gas.amount)} mol',
        'Saved temperature: ${_n(gas.temperature)} K',
        'Saved volume: ${_n(gas.volume)} L',
        'Computed absolute pressure: ${_n(gas.pressure)} kPa',
        'Graph variable: ${experiment.gasAxis!.label} (${experiment.gasAxis!.unit})',
        'Assumptions: PV = nRT, absolute temperature, ideal equilibrium, negligible molecular volume/interactions. No real gas process implied.',
      ]);
    } else if (experiment != null && experiment.isRc) {
      title = 'RC charging study';
      source = experiment.source;
      final rc = experiment.rc!;
      final state = rc.at(experiment.fraction!);
      lines.addAll([
        'Saved source: ${_n(rc.voltage)} V',
        'Saved resistance: ${_n(rc.resistance)} ohm',
        'Saved capacitance: ${_n(rc.capacitanceUf)} µF',
        'Time constant: ${_n(rc.tau)} s; simulated time: ${_n(state.time)} s',
        'Capacitor voltage: ${_n(state.vc)} V; resistor voltage: ${_n(state.vr)} V',
        'Current: ${_n(state.currentMa)} mA; charge: ${_n(state.chargeUc)} µC',
        'Stored capacitor energy: ${_n(state.energyMj)} mJ',
        'Assumptions: initially uncharged ideal series RC, constant DC supply, no leakage or parasitics; calculated model, not measured data.',
      ]);
    } else if (experiment != null && experiment.isSpring) {
      title = 'Spring oscillator study';
      source = experiment.source;
      final spring = experiment.spring!;
      final state = spring.at(experiment.phase!);
      lines.addAll([
        'Saved mass: ${_n(spring.mass)} kg',
        'Saved spring constant: ${_n(spring.stiffness)} N/m',
        'Saved amplitude: ${_n(spring.amplitude)} m',
        'Saved phase (fraction of cycle): ${_n(experiment.phase)}',
        'Period: ${_n(spring.period)} s; simulated time: ${_n(state.time)} s',
        'Computed position: ${_n(state.position)} m',
        'Velocity: ${_n(state.velocity)} m/s; acceleration: ${_n(state.acceleration)} m/s²',
        'Kinetic: ${_n(state.kinetic)} J; potential: ${_n(state.potential)} J',
        'Conserved total energy: ${_n(spring.totalEnergy)} J',
        'Assumptions: ideal horizontal spring, no damping; released from +A at rest. Calculated values, not measured data.',
      ]);
    } else if (experiment != null && experiment.isDiffusion) {
      title = 'Diffusion study';
      source = experiment.source;
      final d = experiment.diffusion!;
      final step = experiment.step!;
      final state = d.at(step);
      lines.addAll([
        'Saved inputs: left ${_n(d.left)}, right ${_n(d.right)} mmol/L',
        'Exchange fraction per step: ${_n(d.exchange)}',
        'Model step: $step',
        'Computed left: ${_n(state.left)} mmol/L',
        'Computed right: ${_n(state.right)} mmol/L',
        'Conserved total solute: ${_n(d.totalMmol)} mmol',
        'Equilibrium target: ${_n(d.equilibrium)} mmol/L',
        'Assumptions: two fixed one-litre compartments; discrete ideal exchange. Steps are not physical time or laboratory measurements.',
      ]);
    } else if (experiment != null) {
      title = 'Data analysis study';
      source = experiment.source;
      final d = DataStudy.parse(experiment.pairs!);
      lines.addAll([
        'Saved axes: X = ${experiment.xLabel!.isEmpty ? '(unlabelled)' : experiment.xLabel}; Y = ${experiment.yLabel!.isEmpty ? '(unlabelled)' : experiment.yLabel}',
        if (experiment.csvHeader != null)
          'Original input format: reviewed CSV; ${experiment.csvHeader! ? 'first row interpreted as column labels' : 'no header row'}. Raw CSV above is unchanged; saved pairs below may contain student edits.',
        'Saved pairs: ${experiment.pairs}',
        'Observations: ${d.points.length}',
        'Mean X: ${d.meanX}; mean Y: ${d.meanY}',
        'Median X: ${d.summaryX.median}; median Y: ${d.summaryY.median}',
        'X sample variance: ${_n(d.summaryX.sampleVariance)}; sample standard deviation: ${_n(d.summaryX.sampleStandardDeviation)}',
        'Y sample variance: ${_n(d.summaryY.sampleVariance)}; sample standard deviation: ${_n(d.summaryY.sampleStandardDeviation)}',
        'X range: ${_n(d.summaryX.range)}; Y range: ${_n(d.summaryY.range)} (sample variance uses n−1)',
        'Fit display: ${experiment.showFit! ? 'on' : 'off'}',
      ]);
      final fit = d.fit;
      if (fit == null) {
        lines.add('Linear fit undefined: all X values are identical.');
      } else {
        lines.addAll([
          'Computed least-squares slope: ${_n(fit.slope)}',
          'Intercept: ${_n(fit.intercept)} (approx.)',
          'Centered fit: ŷ = ${fit.originY} + (${fit.offsetY} + ${fit.slope} × ((x − ${fit.originX}) − ${fit.offsetX}))',
          'R²: ${_n(fit.rSquared)}; Pearson r: ${_n(fit.correlation)}',
          'Residual definition: observed Y − fitted Y at each observed X.',
          'Sum of squared residuals: ${_n(d.diagnostics.sumSquaredErrors)}; RMSE (divide by n before square root): ${_n(d.diagnostics.rootMeanSquaredError)}',
          'Mean absolute residual: ${_n(d.diagnostics.meanAbsoluteError)}; largest absolute residual: ${_n(d.diagnostics.maxAbsoluteResidual)}',
        ]);
      }
      lines.add(
        'Assumptions: supplied pairs only; units and measurement accuracy are not inferred. Fit is descriptive, not causal or predictive.',
      );
    } else if (chemistry != null) {
      title = chemistry.isDilution ? 'Dilution study' : 'Composition study';
      source = chemistry.source;
      final c = chemistry.composition;
      final grams = chemistry.amountUnit == AmountUnit.grams;
      lines.addAll([
        'Formula: ${c.formula}',
        'Atom counts: ${c.counts.entries.map((e) => '${e.key}: ${e.value}').join(', ')}',
        'Reference molar mass: ${_n(c.molarMass)} g/mol',
        'Saved amount: ${_n(chemistry.amount)} ${grams ? 'g' : 'mol'}',
      ]);
      if (chemistry.isDilution) {
        final r = chemistry.concentration!;
        lines.addAll([
          'Initial solution volume: ${_n(r.initialLitres)} L',
          'Final solution volume: ${_n(r.finalLitres)} L',
          'Solute amount: ${_n(r.moles)} mol',
          'Initial concentration: ${_n(r.initialMolarity)} mol/L',
          'Final concentration: ${_n(r.finalMolarity)} mol/L',
          'Dilution factor: ${_n(r.dilutionFactor)}',
          'Assumptions: ideal conserved solute; no solubility, activity, reaction or laboratory procedure model.',
        ]);
      } else {
        lines.add(
          'Converted amount: ${_n(chemistry.convertedAmount)} ${grams ? 'mol' : 'g'}',
        );
        lines.add(
          'Assumptions: standard atomic weights for normal materials; isotope-specific mass is not inferred.',
        );
      }
      lines.add('Reference: $atomicWeightEdition — $atomicWeightSource');
    } else if (vector != null) {
      final v = vector.model;
      title = v.dimensions == 2
          ? 'Vector study'
          : '${v.dimensions}D vector study';
      source = vector.source.length > 700
          ? '${vector.source.substring(0, 700)}… [excerpt; full original input retained in saved study]'
          : vector.source;
      lines.addAll([
        'Dimension: ${v.dimensions}; selected operation: ${v.operation.label}; scalar k = ${_n(v.scalar)}',
        'Saved A = ${vectorText(v.a.values, exact: true)}',
        'Saved B = ${vectorText(v.b.values, exact: true)}',
        'Computed A+B = ${vectorText(v.sum, exact: true)}',
        'Computed A−B = ${vectorText(v.difference, exact: true)}',
        'Computed kA = ${vectorText(v.scaledA, exact: true)}',
        'Parametric line point A+kB = ${vectorText(v.linePoint, exact: true)}',
        'Magnitude: ${_n(v.sumMagnitude)}',
        'Dot product: ${_n(v.dot)}',
        if (v.dimensions == 2)
          'Cross product Z: ${_n(v.crossZ)}'
        else if (v.dimensions == 3)
          'Cross product: ${vectorText(v.cross, exact: true)}'
        else
          'Cross product: not supported for this dimension',
        'Angle between: ${_n(v.angleBetweenDegrees)} degrees',
        'Cosine similarity: ${_n(v.cosineSimilarity)}',
        'Distance: ${_n(v.distance)}',
        'Vector projection: ${vectorText(v.projection, exact: true)}',
        'Orthogonal rejection: ${vectorText(v.rejection, exact: true)}',
        if (v.dimensions > 12) 'Component lists are explicitly abbreviated; all original values remain in the saved vector study. All numerical metrics use every component.',
        'Assumptions: Cartesian ${v.dimensions}D components; no physical quantity or units inferred. Coordinate projections are not full higher-dimensional geometry.',
      ]);
    } else if (formula != null) {
      title = 'Formula study';
      source = formula.source;
      final m = formula.model;
      lines.addAll([
        'Equation: ${m.equation}',
        for (final v in m.variables)
          'Saved ${v.symbol} = ${_n(formula.values[v.symbol])} ${v.unit}'
              .trimRight(),
        'Computed ${m.output}: ${_n(m.evaluate(formula.values))} ${m.unit}'
            .trimRight(),
        'Graph axis: ${formula.axis}; range ${_n(formula.domainMin)} to ${_n(formula.domainMax)}',
        'Model: ${m.description}',
        'Assumptions: evaluated using saved model inputs; a computed example, not a physical measurement.',
      ]);
    } else {
      return null;
    }
    return StudyReport._(
      title,
      [
        'From saved visualization (${pin.createdAt.toUtc().toIso8601String()})',
        'Original input: $source',
        '',
        ...lines,
      ].join('\n'),
    );
  }

  /// Freeze both validated saved states in a static, editable report.
  static StudyReport fromComparison(SavedStudyComparison comparison) {
    final a = fromEntry(comparison.a)!;
    final b = fromEntry(comparison.b)!;
    String measurement(double? value, String unit) => value == null
        ? 'unavailable'
        : '${_n(value)}${unit.isEmpty ? '' : ' $unit'}';
    String metric(StudyComparisonRow row) =>
        '${row.a.label}: A ${measurement(row.a.value, row.a.unit)}; '
        'B ${measurement(row.b.value, row.b.unit)}; '
        'B − A: ${measurement(row.delta, row.a.unit)}';
    return StudyReport._(
      'Saved study comparison',
      [
        comparison.explanation,
        if (comparison.comparable) ...[
          'Differences are B minus A; several inputs can change at once. A difference does not isolate cause or prove a relationship.',
          '',
          'Compared saved inputs:',
          for (final row in comparison.rows.where((r) => !r.a.output))
            metric(row),
          '',
          'Compared calculated results:',
          for (final row in comparison.rows.where((r) => r.a.output))
            metric(row),
        ],
        '',
        'Study A: ${a.title}',
        a.evidence,
        '',
        'Study B: ${b.title}',
        b.evidence,
      ].join('\n'),
    );
  }

  static const _reflectionHeading = '\n\nStudent reflection:\n';
  static const _emptyReflection = '(Not yet recorded)';

  // Never silently truncate the evidence or the learner’s reflection. A long
  // pair of studies may need separate reports instead.
  bool get fitsSection =>
      evidence.length + _reflectionHeading.length + _emptyReflection.length <=
      StudyContent.maxSectionText;
  int get reflectionLimit =>
      (StudyContent.maxSectionText -
              evidence.length -
              _reflectionHeading.length)
          .clamp(0, maxReflection);

  StudySection section(String reflection) {
    if (reflection.length > maxReflection) {
      throw const FormatException('Your reflection is too long.');
    }
    final text =
        '$evidence$_reflectionHeading${reflection.trim().isEmpty ? _emptyReflection : reflection.trim()}';
    if (text.length > StudyContent.maxSectionText) {
      throw const FormatException('Report exceeds the study section limit.');
    }
    return StudySection(title: title, text: text);
  }
}
