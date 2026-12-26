import 'nyquist_criterion_study.dart';
import 'frequency_response_study.dart';
import 'z_transform_study.dart';
import 'joint_probability_study.dart';
import 'frequency_crossover_study.dart';

import 'dart:convert';

import '../study/data_analysis/data_study.dart';
import 'concentration_study.dart';
import 'formula_snapshot.dart';
import 'saved_study_index.dart';

class StudyMetric {
  StudyMetric(
    this.key,
    this.label,
    num? value,
    this.unit, {
    this.output = false,
  }) : value = value != null && value.isFinite ? value.toDouble() : null;
  final String key, label, unit;
  final double? value;
  final bool output;
}

class StudyMetricSet {
  StudyMetricSet(
    List<Object?> signature,
    Iterable<StudyMetric> metrics,
    this.note,
  ) : signature = jsonEncode(signature),
      metrics = List.unmodifiable(metrics);
  final String signature, note;
  final List<StudyMetric> metrics;

  static List<Object?> _formulaSignature(FormulaSnapshot f) => [
    f.model.equation,
    f.model.scene.name,
    f.model.output,
    f.model.unit,
    for (final v in f.model.variables) [v.symbol, v.unit],
  ];

  static StudyMetricSet? fromEntry(SavedStudyEntry entry) {
    if (!entry.available) return null;
    final m = <StudyMetric>[];
    void input(String key, String label, num? value, [String unit = '']) =>
        m.add(StudyMetric(key, label, value, unit));
    void output(String key, String label, num? value, [String unit = '']) =>
        m.add(StudyMetric(key, label, value, unit, output: true));
    StudyMetricSet finish(
      List<Object?> sign, [
      String note = 'Calculated values from each saved input set.',
    ]) => StudyMetricSet(sign, m, note);
    final f = entry.formula;
    if (f != null) {
      for (final v in f.model.variables)
        input('input:${v.symbol}', v.label, f.values[v.symbol], v.unit);
      output(
        'result',
        'Computed ${f.model.output}',
        f.model.evaluate(f.values),
        f.model.unit,
      );
      return finish(
        ['formula', ..._formulaSignature(f)],
        'Same interpreted equation; units are unspecified where absent. Graph settings remain separate.',
      );
    }
    final vector = entry.vector;
    if (vector != null) {
      final v = vector.model;
      if (v.dimensions <= 3) {
        input('ax', 'A.x', v.a.x);
        input('ay', 'A.y', v.a.y);
        input('bx', 'B.x', v.b.x);
        input('by', 'B.y', v.b.y);
        output('sumx', 'Sum x', v.sumX);
        output('sumy', 'Sum y', v.sumY);
        if (v.dimensions == 3) {
          input('az', 'A.z', v.a.z);
          input('bz', 'B.z', v.b.z);
          output('sumz', 'Sum z', v.sum[2]);
          output('crossx', 'Cross product x', v.cross![0]);
          output('crossy', 'Cross product y', v.cross![1]);
        }
        output('cross', 'Cross product z', v.crossZ);
      }
      input('scalar', 'Scalar k', v.scalar);
      output('norma', 'Magnitude A', v.a.magnitude);
      output('normb', 'Magnitude B', v.b.magnitude);
      output('magnitude', 'Sum magnitude', v.sumMagnitude);
      output('distance', 'Distance between', v.distance);
      output('dot', 'Dot product', v.dot);
      output('angle', 'Angle between', v.angleBetweenDegrees, 'degrees');
      output('cosine', 'Cosine similarity', v.cosineSimilarity);
      output('projection', 'Signed scalar projection', v.scalarProjection);
      return finish(
        ['vector', v.dimensions],
        v.dimensions > 3
            ? 'Same dimension. Summary metrics use all coordinates; component-by-component differences are not displayed. No physical units inferred.'
            : 'Same-dimensional Cartesian components; no physical units or quantities are inferred.',
      );
    }
    final c = entry.chemistry;
    if (c != null) {
      // Canonical amounts allow matching comparisons across g/mol input choices.
      final moles = c.amountUnit == AmountUnit.moles
          ? c.amount
          : c.convertedAmount;
      final grams = c.amountUnit == AmountUnit.grams
          ? c.amount
          : c.convertedAmount;
      input('amountMol', 'Amount (converted)', moles, 'mol');
      input('amountGrams', 'Amount (converted)', grams, 'g');
      if (c.isDilution) {
        final d = c.concentration!;
        input('initialL', 'Initial volume', d.initialLitres, 'L');
        input('finalL', 'Final volume', d.finalLitres, 'L');
        output('initialC', 'Initial concentration', d.initialMolarity, 'mol/L');
        output('finalC', 'Final concentration', d.finalMolarity, 'mol/L');
        output('factor', 'Dilution factor', d.dilutionFactor);
      } else {
        output(
          'molarMass',
          'Reference molar mass',
          c.composition.molarMass,
          'g/mol',
        );
      }
      return finish(
        ['chemistry', c.composition.formula, c.isDilution],
        'Same compound and worksheet; amounts and volumes converted to common units. Original amount units remain in each saved study.',
      );
    }
    final e = entry.experiment;
    if (e == null) return null;
    // Root sets can differ in count and identity; compare independent reports.
    if (e.isSolve || e.isPractice) return null;
    if (e.isGeometry) {
      final g = e.geometry!;
      input(
        'a',
        g.angleType == null
            ? (g.kind.name == 'circle' ? 'Radius' : 'First length')
            : 'Angle',
        g.a,
        g.angleType == null ? 'cm' : 'degrees',
      );
      if (g.b != null) input('b', 'Second length', g.b, 'cm');
      if (g.area != null) output('area', 'Area', g.area, 'cm²');
      if (g.perimeter != null)
        output('perimeter', 'Perimeter', g.perimeter, 'cm');
      if (g.hypotenuse != null)
        output('hypotenuse', 'Hypotenuse', g.hypotenuse, 'cm');
      return finish(
        ['planeGeometry', g.kind.name],
        'Same shape with explicit measurements; calculated geometry, not physical measurement.',
      );
    }
    if (e.isFrequencyResponse) {
      if (FrequencyResponseStudy.isMarginRequest(e.source)) {
        try {
          final a = MarginAnalysis.compute(e.frequencyResponse!);
          output(
            'gainMargin',
            'Conventional gain margin',
            a.conventionalGainDb,
            'dB',
          );
          output(
            'phaseMargin',
            'Conventional phase margin',
            a.conventionalPhaseDegrees,
            'degrees',
          );
          output(
            'gainCount',
            'Global isolated negative-real points',
            a.realContinuum ? null : a.gain.length,
          );
          output(
            'phaseCount',
            'Global isolated unity-gain points',
            a.unityContinuum ? null : a.phase.length,
          );
          return finish(
            ['marginAnalysis'],
            'Same conservative abstract-loop assumptions. Withheld values are neither zero nor infinite.',
          );
        } on FormatException {
          return null;
        }
      }
      if (FrequencyResponseStudy.isResonanceRequest(e.source)) {
        try {
          final a = ResonanceAnalysis.compute(e.frequencyResponse!);
          output(
            'stationary',
            'Global stationary root count',
            a.globalStationaryCount,
          );
          output(
            'half',
            'Global half-power root count',
            a.globalHalfPowerCount,
          );
          output(
            'cutoff',
            'DC-connected half-power cutoff',
            (a.bandwidth?.interval.omega ?? 0) > 0
                ? a.bandwidth!.interval.omega
                : null,
            'rad/s',
          );
          return finish(
            ['resonance'],
            'Exact classifications with approximate root frequencies. Undefined cutoff is not zero or infinity.',
          );
        } on FormatException {
          return null;
        }
      }
      if (FrequencyResponseStudy.isCriterionRequest(e.source)) {
        try {
          final a = NyquistCriterionStudy(e.frequencyResponse!);
          a.verify();
          output(
            'openRight',
            'Reduced open-loop RHP roots P',
            a.reducedOpen.right,
          );
          output(
            'closedRight',
            'Reduced characteristic RHP roots Z',
            a.wellPosed ? a.reducedClosed?.right : null,
          );
          output('winding', 'Clockwise algebraic winding', a.clockwise);
          output(
            'originalRight',
            'Original characteristic RHP roots',
            a.wellPosed ? a.originalClosed?.right : null,
          );
          return finish(
            ['nyquistCriterion'],
            'Abstract unity negative feedback. Withheld winding is not zero; no internal stability inference.',
          );
        } on FormatException {
          return null;
        }
      }
      final s = e.frequencyResponse!, r = s.at(s.probe);
      output(
        'db',
        'Reduced gain',
        r != null && r.decibels.isFinite ? r.decibels : null,
        'dB',
      );
      output('phase', 'Principal phase', r?.phaseDegrees, 'degrees');
      return finish(
        ['frequencyResponse', s.probe.toString()],
        'Same exact angular frequency. Principal phase differences may wrap; undefined and infinite values are not finite comparison metrics.',
      );
    }
    if (e.isRidgeRegression) {
      final s = e.ridgeRegression!;
      output('slope', 'Browsed slope', probabilityNumber(s.current.slope));
      output(
        'trainMse',
        'Browsed training MSE',
        probabilityNumber(s.current.trainingMse),
      );
      output(
        'validationMse',
        'Browsed validation MSE',
        probabilityNumber(s.current.validationMse),
      );
      return finish(
        [
          'ridgeRegression',
          s.x.join(","),
          s.y.join(","),
          s.trainingCount.toString(),
          s.validationCount.toString(),
        ],
        'Same observations and split; browsers compare training/validation only. Final test remains outside model-selection comparison.',
      );
    }
    if (e.isProbabilityCalibration) {
      final s = e.probabilityCalibration!;
      output('brierA', 'A Brier score', probabilityNumber(s.metricsA.brier));
      output('brierB', 'B Brier score', probabilityNumber(s.metricsB.brier));
      output(
        'eceA',
        'A binned absolute gap',
        probabilityNumber(s.metricsA.ece),
      );
      output(
        'eceB',
        'B binned absolute gap',
        probabilityNumber(s.metricsB.ece),
      );
      return finish(
        ['probabilityCalibration', s.actual.join(","), s.binCount.toString()],
        'Same ordered actual labels and equal-width bin count; label order alone does not prove underlying examples match. Brier is not calibration alone.',
      );
    }
    if (e.isLogisticTraining) {
      final s = e.logisticTraining!;
      output('trainLoss', 'Training cross entropy', s.training.loss);
      output('holdoutLoss', 'Held-out cross entropy', s.holdout.loss);
      output(
        'trainAcc',
        'Training accuracy',
        probabilityNumber(s.training.accuracy),
      );
      output(
        'holdoutAcc',
        'Held-out accuracy',
        probabilityNumber(s.holdout.accuracy),
      );
      return finish(
        [
          'logisticTraining',
          s.x.join(","),
          s.actual.join(","),
          s.trainingCount.toString(),
          s.threshold.toString(),
        ],
        'Same exact features, labels, split and threshold; rate and update count may differ. Floating-point learning metrics.',
      );
    }
    if (e.isRankingCurves) {
      final s = e.rankingCurves!;
      output(
        'auc',
        'ROC AUC',
        s.rocAuc == null ? null : probabilityNumber(s.rocAuc!),
      );
      output(
        'ap',
        'Average precision',
        s.averagePrecision == null
            ? null
            : probabilityNumber(s.averagePrecision!),
      );
      return finish(
        ['rankingCurves', s.actual.join(",")],
        'Same ordered actual labels; scores may differ. Label order alone does not prove underlying examples match. AP is not trapezoidal PR area.',
      );
    }
    if (e.isBinaryClassification) {
      final s = e.binaryClassification!;
      output('accuracy', 'Accuracy', probabilityNumber(s.accuracy));
      output(
        'precision',
        'Precision',
        s.precision == null ? null : probabilityNumber(s.precision!),
      );
      output(
        'recall',
        'Recall',
        s.recall == null ? null : probabilityNumber(s.recall!),
      );
      output('f1', 'F1', s.f1 == null ? null : probabilityNumber(s.f1!));
      return finish(
        ['binaryClassification', s.actual.join(",")],
        'Same ordered actual labels; scores and thresholds may differ. Label order alone does not prove the underlying examples match. Undefined metrics remain unavailable.',
      );
    }
    if (e.isGradientDescent) {
      final s = e.gradientDescent!;
      output(
        'initialLoss',
        'Initial loss',
        probabilityNumber(s.trajectory.first.loss),
      );
      output(
        'selectedLoss',
        'Selected loss',
        probabilityNumber(s.current.loss),
      );
      return finish(
        [
          'gradientDescent',
          ...s.curvature.map((v) => v.toString()),
          'center',
          ...s.center.map((v) => v.toString()),
          'start',
          ...s.start.map((v) => v.toString()),
          s.selected.toString(),
        ],
        'Same exact objective, start and selected iteration; learning rates may differ. Numeric displayed loss is approximate.',
      );
    }
    if (e.isWeightedComparison) {
      final s = e.weightedComparison!;
      output(
        'pooledA',
        'A pooled',
        s.pooledA.rate == null ? null : probabilityNumber(s.pooledA.rate!),
      );
      output(
        'pooledB',
        'B pooled',
        s.pooledB.rate == null ? null : probabilityNumber(s.pooledB.rate!),
      );
      output(
        'standardizedA',
        'A standardized',
        s.standardizedA == null ? null : probabilityNumber(s.standardizedA!),
      );
      output(
        'standardizedB',
        'B standardized',
        s.standardizedB == null ? null : probabilityNumber(s.standardizedB!),
      );
      return finish(
        [
          'weightedComparison',
          ...s.groups,
          ...s.weights.map((w) => w.toString()),
        ],
        'Same ordered group labels and exact shared weights. Counts may differ; missing rates remain undefined. Descriptive comparison only.',
      );
    }
    if (e.isBinomialInterval) {
      final s = e.binomialInterval!;
      output('lower', 'Lower endpoint (approx.)', s.lower.approximate);
      output('upper', 'Upper endpoint (approx.)', s.upper.approximate);
      output(
        'coverage',
        'Coverage at hypothetical p',
        probabilityNumber(s.coverage),
      );
      return finish(
        ['binomialInterval', s.confidence.toString(), s.probe.toString()],
        'Same nominal confidence and hypothetical p; observed counts and sample sizes may differ. Coverage is a repeated-sampling property.',
      );
    }
    if (e.isSamplingDistribution) {
      final s = e.samplingDistribution!;
      output(
        'mean',
        'Mean of sample mean',
        probabilityNumber(s.distributionMean),
      );
      output(
        'variance',
        'Sample mean variance',
        probabilityNumber(s.distributionVariance),
      );
      output(
        'atMost',
        'P(sample mean ≤ threshold)',
        probabilityNumber(s.atMost),
      );
      return finish(
        ['samplingDistribution', s.threshold.toString()],
        'Same exact threshold; sample sizes and population distributions may differ. Exact inputs and IID model retained.',
      );
    }
    if (e.isJointProbability) {
      final s = e.jointProbability!;
      double? finite(double v) => v.isFinite ? v : null;
      output(
        'joint',
        'Selected joint probability',
        finite(probabilityNumber(s.selected)),
      );
      output(
        'covariance',
        'Covariance',
        finite(probabilityNumber(s.covariance)),
      );
      output('correlation', 'Correlation (approx.)', s.correlation);
      return finish(
        ['jointProbability', s.x.join(','), s.y.join(','), s.row, s.column],
        'Same supports and selected cell; empirical and assigned probability tables describe distributions, not population inference.',
      );
    }
    if (e.isRcSampling) {
      final s = e.rcSampling!, p = s.selected;
      output('ideal', 'Ideal sample (approx.)', p.ideal, 'V');
      output(
        'numerical',
        'Numerical sample (approx.)',
        zNumber(p.value(s.method)),
        'V',
      );
      output('error', 'Signed sample error (approx.)', p.error(s.method), 'V');
      return finish(
        ['rcSampling', p.time.toString()],
        'Same exact sample time. Different parameters and numerical methods may be compared; numerical approximation is not physical measurement error.',
      );
    }
    if (e.isUnitCircle) {
      final s = e.unitCircle!, c = s.counts;
      output('inside', 'Inside unit disk', c.inside);
      output('on', 'On unit circle', c.boundary);
      output('outside', 'Outside unit disk', c.outside);
      return finish(
        ['unitCircle', s.degree],
        'Same polynomial degree; counts include multiplicity, not equality of root locations.',
      );
    }
    if (e.isDifferenceEquation) {
      final s = e.differenceEquation!, p = s.selected;
      double? finite(double v) => v.isFinite ? v : null;
      output('total', 'Total sample', finite(zNumber(p.total)));
      output('zeroInput', 'Zero-input sample', finite(zNumber(p.zeroInput)));
      output('zeroState', 'Zero-state sample', finite(zNumber(p.zeroState)));
      return finish(
        ['differenceEquation', s.index],
        'Same discrete index; inputs and histories may differ. Finite samples are not stability claims.',
      );
    }
    if (e.isZTransform) {
      final s = e.zTransform!, p = s.probeValue;
      double? finite(double v) => v.isFinite ? v : null;
      output('sample', 'Selected sample', finite(zNumber(s.selected)));
      output(
        'real',
        'Real part of transform',
        p == null ? null : finite(zNumber(p.real)),
      );
      output(
        'imaginary',
        'Imaginary part of transform',
        p == null ? null : finite(zNumber(p.imaginary)),
      );
      return finish(
        ['zTransform', s.index, s.z.real.toString(), s.z.imaginary.toString()],
        'Same index and exact complex probe; transform metrics are withheld outside the ROC.',
      );
    }
    if (e.isLocusGeometry) {
      final s = e.locusGeometry!, a = s.originalCounts;
      output('left', 'Original left-half-plane roots', a.left);
      output('axis', 'Original imaginary-axis roots', a.axis);
      output('right', 'Original right-half-plane roots', a.right);
      return finish(
        [
          'locusGeometry',
          s.originalD.coefficients.join(','),
          s.originalN.coefficients.join(','),
        ],
        'Same original factored rational family; root counts do not establish equal locations.',
      );
    }
    if (e.isRootLocus) {
      final s = e.rootLocus!, a = s.analysis;
      output('left', 'Left-half-plane roots', a.left);
      output('axis', 'Imaginary-axis roots', a.axis);
      output('right', 'Right-half-plane roots', a.right);
      return finish(
        ['rootLocus', s.denominator.join(',')],
        'Same exact denominator family; root counts are not equal pole locations.',
      );
    }
    if (e.isRouthStability) {
      final s = e.routhStability!, a = s.analysis;
      output('left', 'Left-half-plane roots', a.left);
      output('axis', 'Imaginary-axis roots', a.axis);
      output('right', 'Right-half-plane roots', a.right);
      return finish(
        ['routhStability', s.degree],
        'Same polynomial degree. Counts include multiplicity, not equality of root locations.',
      );
    }
    if (e.isBlockAlgebra) {
      final s = e.blockAlgebra!;
      output('rawOrder', 'Unreduced order', s.rawDenominator.degree);
      output('reducedOrder', 'Reduced order', s.reducedDenominator.degree);
      output('cancelDegree', 'Common factor degree', s.common.degree);
      return finish(
        ['blockAlgebra', s.connection.name],
        'Same topology. Degree summaries do not establish equal transfer functions or stability.',
      );
    }
    if (e.isStepPerformance) {
      final s = e.stepPerformance!, m = s.metrics;
      input('horizon', 'Horizon', s.transfer.horizon, 's');
      input('band', 'Settling band', s.tolerancePercent, '%');
      if (m.issue == null) {
        output('rise', '10–90% rise time', m.riseTime, 's');
        output(
          'over',
          'Percent overshoot',
          m.positiveOvershootBelowPrecision ? null : m.overshootPercent,
          '%',
        );
        output('settle', 'Settling crossing', m.settlingTime, 's');
        output('bound', 'Sufficient settling bound', m.settlingBound, 's');
      }
      return finish(
        ['stepPerformance', s.order, s.tolerancePercent],
        'Same external order and settling tolerance; compare canonical zero-state metrics, not plot endpoints.',
      );
    }
    if (e.isTransferResponse) {
      final s = e.transferResponse!, curve = s.curve;
      input('horizon', 'Horizon', s.horizon, 's');
      input('amplitude', 'Amplitude', s.amplitude);
      if (curve.issue == null) {
        output('forced', 'Final forced output', curve.points.last.forced);
        output('free', 'Final free output', curve.points.last.free);
        output('total', 'Final total output', curve.points.last.total);
      }
      return finish(
        ['transferResponse', s.input.name, s.order],
        'Same order and input type; compare finite-horizon samples, not stability or steady-state equality.',
      );
    }
    if (e.isControlState) {
      final s = e.controlState!, t = s.trajectory;
      input(
        'horizon',
        'Horizon',
        s.horizon,
        s.mode.name == 'continuous' ? 's' : 'steps',
      );
      if (t.issue == null) {
        output('x1', 'Final x₁', t.states.last[0]);
        output('x2', 'Final x₂', t.states.last[1]);
      }
      return finish(
        ['controlState', s.mode.name],
        'Same time domain, compare finite-horizon numerical states; inspect each stability classification independently.',
      );
    }
    if (e.isElimination) {
      final m = e.elimination!, a = m.analysis;
      output('rank', 'Rank(A)', a.rank);
      output('nullity', 'Nullity', a.nullity);
      if (a.rankAugmented != null)
        output('rankAug', 'Rank([A | b])', a.rankAugmented);
      return finish(
        ['elimination', m.a.shape, m.rhs != null],
        'Same matrix dimensions and system mode. Rank summaries do not establish equal solutions; inspect exact reports.',
      );
    }
    if (e.isMatrix) {
      final m = e.matrix!;
      // Comparisons use summary metrics; exact cells remain in each report.
      output('rows', 'Result rows', m.resultRows);
      output('columns', 'Result columns', m.resultColumns);
      output(
        'nonzero',
        'Nonzero result entries',
        m.result.expand((r) => r).where((v) => !v.isZero).length,
      );
      return finish(
        [
          'matrix',
          m.operation.name,
          m.a.shape,
          m.b?.shape ?? '',
          m.resultShape,
        ],
        'Same operation and dimensions. Counts do not establish matrix equality; inspect each exact result.',
      );
    }
    if (e.isVectorSpan) {
      final v = e.vectorSpan!;
      input('generators', 'Generator count', v.count);
      output('rank', 'Span dimension', v.analysis.rank);
      output('targetNorm', 'Target norm', v.target.magnitude);
      output(
        'residual',
        'Approximate projection residual norm',
        v.residualNorm,
      );
      return finish(
        ['span', v.dimensions],
        'Same ambient dimension; exact rank and approximate residual are separate results. Full coordinate differences are not displayed.',
      );
    }
    if (e.isCategoryCounts) {
      final c = e.categoryCounts!;
      final ordered = c.rows.toList()
        ..sort((a, b) => a.label.compareTo(b.label));
      for (final row in ordered)
        input('count:${row.label}', row.label, row.count, 'responses');
      output('total', 'Total responses', c.total, 'responses');
      output('gap', 'Largest − smallest', c.gap, 'responses');
      return finish(
        ['categoryCounts', for (final row in ordered) row.label],
        'Same explicit category labels; counts compare arithmetically, with no claim of identical sampling or distinct people.',
      );
    }
    if (e.isNumeracy) {
      final n = e.numeracy!;
      input('a', 'First input', n.x.approximate);
      input('b', 'Second input', n.y.approximate);
      if (n.z != null) input('c', 'Third input', n.z!.approximate);
      output(
        'result',
        'Result',
        n.result?.approximate ?? (n.x - n.y).approximate,
      );
      if (n.secondResult != null)
        output('second', 'Second result', n.secondResult!.approximate);
      return finish(
        ['numeracy', n.operation.name],
        'Same operation; comparison table uses approximate numeric values. Open the saved study for exact results.',
      );
    }
    if (e.isFractions) {
      final f = e.fractions!;
      input('an', 'First numerator', f.a.numerator);
      input('ad', 'First denominator', f.a.denominator);
      if (f.b != null) {
        input('bn', 'Second numerator', f.b!.numerator);
        input('bd', 'Second denominator', f.b!.denominator);
      }
      if (f.result != null) {
        output(
          'result',
          'Computed fraction as ratio',
          f.result!.numerator / f.result!.denominator,
        );
      } else {
        output(
          'compare',
          'First minus second ratio',
          f.commonA / f.commonDenominator - f.commonB! / f.commonDenominator,
        );
      }
      return finish(
        ['fractions', f.operation.name],
        'Same operation; numerical comparison uses ratios, while each saved worksheet retains exact fractions.',
      );
    }
    if (e.isArithmetic) {
      final a = e.arithmetic!;
      input('a', 'First whole number', a.a);
      input('b', 'Second whole number', a.b);
      output('result', 'Whole-number result', a.result);
      if (a.operation.name == 'divide')
        output('remainder', 'Remainder', a.remainder);
      return finish(
        ['arithmetic', a.operation.name],
        'Exact whole-number calculations with the same operation; division reports quotient and remainder.',
      );
    }
    if (e.isUncertainty) {
      final u = e.uncertainty!;
      input(
        'a',
        'Canonical input a',
        u.canonicalA,
        u.unitA.quantity.canonicalSymbol,
      );
      input(
        'ua',
        'Standard uncertainty a',
        u.canonicalUa,
        u.unitA.quantity.canonicalSymbol,
      );
      input(
        'b',
        'Canonical input b',
        u.canonicalB,
        u.unitB.quantity.canonicalSymbol,
      );
      input(
        'ub',
        'Standard uncertainty b',
        u.canonicalUb,
        u.unitB.quantity.canonicalSymbol,
      );
      input('rho', 'Supplied correlation', u.rho);
      output('result', 'Computed result', u.result, u.resultUnit);
      output(
        'uncertainty',
        'Combined standard uncertainty',
        u.combinedUncertainty,
        u.resultUnit,
      );
      output(
        'relative',
        'Relative standard uncertainty',
        u.relativePercent,
        '%',
      );
      return finish(
        [
          'uncertainty',
          u.operation.name,
          u.unitA.quantity.name,
          u.unitB.quantity.name,
        ],
        'Same operation and operand quantity groups, using canonical units. Combined standard uncertainties rely on the supplied correlation and first-order approximation, not an inferred confidence interval.',
      );
    }
    if (e.isUnits) {
      final u = e.units!;
      output(
        'canonical',
        'Canonical quantity',
        u.canonical,
        u.quantity.canonicalSymbol,
      );
      return finish(
        ['units', u.quantity.name],
        'Same quantity group; values are normalized to a shared canonical unit before subtraction. Individual source and target units remain in each report; absolute temperatures are not compared to temperature differences.',
      );
    }
    if (e.isWaves) {
      final w = e.waves!, s = w.atFractions(e.probe!, e.fraction!);
      input('a', 'Wave 1 amplitude', w.amplitudeA, 'cm');
      input('b', 'Wave 2 amplitude', w.amplitudeB, 'cm');
      input('lambda', 'Common wavelength', w.wavelength, 'm');
      input('freq', 'Common frequency', w.frequency, 'Hz');
      input('phase', 'Entered phase offset', w.phaseDegrees, 'degrees');
      input('x', 'Selected probe position', s.x, 'm');
      input('time', 'Selected time', s.time, 's');
      output(
        'resultAmplitude',
        'Resultant amplitude',
        w.resultantAmplitude,
        'cm',
      );
      output('speed', 'Wave speed', w.speed, 'm/s');
      output('period', 'Period', w.period, 's');
      output('componentA', 'Wave 1 at probe', s.a, 'cm');
      output('componentB', 'Wave 2 at probe', s.b, 'cm');
      output('sum', 'Resultant at probe', s.sum, 'cm');
      return finish(
        ['waves'],
        'Same ideal co-propagating wave model. Phase difference is the raw B minus A entered offset, not the shortest circular angle. Each study uses its own time and position. No energy/intensity inference.',
      );
    }
    if (e.isThermal) {
      final t = e.thermal!, s = t.atFraction(e.fraction!);
      input(
        'initial',
        'Initial object temperature',
        t.initialTemperature,
        '°C',
      );
      input('ambient', 'Ambient temperature', t.ambientTemperature, '°C');
      input('k', 'Relaxation constant', t.rateConstant, '1/s');
      input('duration', 'Observation time', t.duration, 's');
      input('time', 'Selected time', s.time, 's');
      output('temperature', 'Object temperature', s.temperature, '°C');
      output('gap', 'Signed temperature gap', s.gap, '°C');
      output('rate', 'Temperature change rate', s.rate, '°C/s');
      output(
        'remaining',
        'Remaining initial gap fraction',
        s.remainingFraction,
      );
      output('tau', 'Time constant', t.timeConstant, 's');
      output('half', 'Half-gap time constant', t.halfGapTime, 's');
      return finish(
        ['thermal'],
        'Uniform-temperature Newtonian relaxation toward a fixed ambient. Calculated at each saved time; no measured material behavior.',
      );
    }
    if (e.isEnzyme) {
      final z = e.enzyme!, s = z.at(z.substrate);
      input('s', 'Substrate', z.substrate, 'mM');
      input('km', 'Km', z.km, 'mM');
      input('vmax', 'Vmax', z.vmax, 'mM/s');
      input('range', 'Graph range', z.range, 'mM');
      output('rate', 'Initial rate', s.rate, 'mM/s');
      output('fraction', 'Fraction of Vmax', s.fractionOfMax);
      output('slope', 'Local rate slope', s.slope, '1/s');
      return finish(
        ['enzyme'],
        'Abstract initial-rate relationship; not a time course, binding occupancy, or experimental data.',
      );
    }
    if (e.isKinetics) {
      final k = e.kinetics!, s = k.atFraction(e.fraction!);
      input('a0', 'Initial reactant', k.initialConcentration, 'mol/L');
      input('k', 'Rate constant', k.rateConstant, k.order.rateConstantUnit);
      input('duration', 'Observation time', k.duration, 's');
      input('time', 'Selected time', s.time, 's');
      output('half', 'Half-life', k.halfLife, 's');
      output('a', 'Remaining reactant', s.reactant, 'mol/L');
      output('b', 'Product', s.product, 'mol/L');
      output('rate', 'Disappearance rate', s.rate, 'mol/L/s');
      return finish(
        ['kinetics', k.order.name],
        'Same reaction order and coefficient dimensions. Each study is evaluated at its own saved time.',
      );
    }
    if (e.isIntegral) {
      final i = e.integral!, value = i.estimate;
      final axis = i.formula.model.variables.firstWhere(
        (v) => v.symbol == i.formula.axis,
      );
      for (final v in i.formula.model.variables.where(
        (v) => v.symbol != axis.symbol,
      ))
        input('fixed:${v.symbol}', v.label, i.formula.values[v.symbol], v.unit);
      input('start', 'Start bound', i.start, axis.unit);
      input('end', 'End bound', i.end, axis.unit);
      input('rect', 'Rectangles', i.rectangles);
      output('signed', 'Signed integral estimate', value.signed, i.unit);
      output('area', 'Geometric area estimate', value.geometric, i.unit);
      output(
        'midpoint',
        'Midpoint signed estimate',
        value.midpointSigned,
        i.unit,
      );
      output(
        'midArea',
        'Midpoint geometric estimate',
        value.midpointGeometric,
        i.unit,
      );
      return finish(
        ['integral', i.formula.axis, ..._formulaSignature(i.formula)],
        'Same equation and integration variable. Numerical estimates, not exact symbolic results or a rigorous error bound.',
      );
    }
    if (e.isBinomial) {
      final b = e.binomial!;
      input('trials', 'Trials', b.trials);
      input('p', 'Success probability', b.probability);
      input('lo', 'Lower outcome', b.lower);
      input('hi', 'Upper outcome', b.upper);
      output('prob', 'Interval probability', b.intervalProbability);
      output('mean', 'Mean', b.mean);
      output('variance', 'Variance', b.variance);
      return finish(
        ['binomial'],
        'Theoretical probabilities for each saved interval; no observed data.',
      );
    }
    if (e.isPh) {
      final p = e.ph!, a = p.at(1), b = p.at(p.dilution);
      input('c', 'Starting concentration', p.concentration, 'mol/L');
      input('factor', 'Dilution factor', p.dilution);
      output('initialPh', 'Initial pH', a.ph);
      output('finalPh', 'Final pH', b.ph);
      output('poh', 'Final pOH', b.poh);
      output(
        'finalC',
        'Final formal concentration',
        p.finalConcentration,
        'mol/L',
      );
      return finish(
        ['ph', p.kind.name],
        'Same ideal acid/base type at the modeled temperature; pH differences are logarithmic, not linear concentration changes.',
      );
    }
    if (e.isGas) {
      final g = e.gas!;
      input('n', 'Amount', g.amount, 'mol');
      input('t', 'Temperature', g.temperature, 'K');
      input('v', 'Volume', g.volume, 'L');
      output('p', 'Absolute pressure', g.pressure, 'kPa');
      return finish([
        'gas',
      ], 'Ideal equilibrium, not measurements or a real gas process.');
    }
    if (e.isRc) {
      final r = e.rc!, s = r.at(e.fraction!);
      input('v', 'Supply voltage', r.voltage, 'V');
      input('r', 'Resistance', r.resistance, 'Ω');
      input('c', 'Capacitance', r.capacitanceUf, 'µF');
      input('time', 'Selected time', s.time, 's');
      output('tau', 'Time constant', r.tau, 's');
      output('vc', 'Capacitor voltage', s.vc, 'V');
      output('vr', 'Resistor voltage', s.vr, 'V');
      output('i', 'Current', s.currentMa, 'mA');
      output('q', 'Charge', s.chargeUc, 'µC');
      output('energy', 'Capacitor energy', s.energyMj, 'mJ');
      return finish([
        'rc',
      ], 'Ideal series RC; each study is evaluated at its own saved time.');
    }
    if (e.isSpring) {
      final sp = e.spring!, s = sp.at(e.phase!);
      input('mass', 'Mass', sp.mass, 'kg');
      input('stiff', 'Spring constant', sp.stiffness, 'N/m');
      input('amp', 'Amplitude', sp.amplitude, 'm');
      input('phase', 'Cycle fraction', e.phase);
      output('period', 'Period', sp.period, 's');
      output('position', 'Position', s.position, 'm');
      output('velocity', 'Velocity', s.velocity, 'm/s');
      output('acceleration', 'Acceleration', s.acceleration, 'm/s²');
      output('energy', 'Total energy', sp.totalEnergy, 'J');
      return finish([
        'spring',
      ], 'Ideal oscillator; each state uses its own saved phase.');
    }
    if (e.isDiffusion) {
      final d = e.diffusion!, s = d.at(e.step!);
      input('left', 'Initial left', d.left, 'mmol/L');
      input('right', 'Initial right', d.right, 'mmol/L');
      input('exchange', 'Exchange fraction', d.exchange);
      input('step', 'Model step', e.step);
      output('outLeft', 'Computed left', s.left, 'mmol/L');
      output('outRight', 'Computed right', s.right, 'mmol/L');
      output('eq', 'Equilibrium concentration', d.equilibrium, 'mmol/L');
      return finish([
        'diffusion',
      ], 'Ideal two-compartment exchange. Steps are not physical time.');
    }
    // Numeric comparison of arbitrary datasets requires matching explicit
    // labels. Even then the app cannot verify units, so no physical units inferred.
    if (e.xLabel == null ||
        e.yLabel == null ||
        e.xLabel!.trim().isEmpty ||
        e.yLabel!.trim().isEmpty)
      return null;
    final d = DataStudy.parse(e.pairs!);
    input('n', 'Observations', d.points.length);
    output('meanx', 'Mean X', d.meanX);
    output('meany', 'Mean Y', d.meanY);
    output('medianx', 'Median X', d.summaryX.median);
    output('mediany', 'Median Y', d.summaryY.median);
    output(
      'sdx',
      'Sample standard deviation X',
      d.summaryX.sampleStandardDeviation,
    );
    output(
      'sdy',
      'Sample standard deviation Y',
      d.summaryY.sampleStandardDeviation,
    );
    output('rangeX', 'Range X', d.summaryX.range);
    output('rangeY', 'Range Y', d.summaryY.range);
    output('correlation', 'Pearson r', d.fit?.correlation);
    output('rmse', 'Residual RMSE (n)', d.diagnostics.rootMeanSquaredError);
    output('mae', 'Mean absolute residual', d.diagnostics.meanAbsoluteError);
    output('slope', 'Least-squares slope', d.fit?.slope);
    output('intercept', 'Intercept', d.fit?.intercept);
    output('r2', 'R²', d.fit?.rSquared);
    return finish(
      ['data', e.xLabel, e.yLabel],
      'Identical user-supplied axis labels; physical units and observational accuracy are not verified. Descriptive fit only.',
    );
  }
}

class StudyComparisonRow {
  const StudyComparisonRow(this.a, this.b);
  final StudyMetric a, b;
  double? get delta {
    if (a.value == null || b.value == null || a.unit != b.unit) return null;
    final d = b.value! - a.value!;
    return d.isFinite ? d : null;
  }
}

class SavedStudyComparison {
  SavedStudyComparison._(this.a, this.b, this.rows, this.explanation);
  final SavedStudyEntry a, b;
  final List<StudyComparisonRow> rows;
  final String explanation;
  bool get comparable => rows.isNotEmpty;

  factory SavedStudyComparison.compare(SavedStudyEntry a, SavedStudyEntry b) {
    if (!a.available || !b.available || a.pin.id == b.pin.id)
      throw const FormatException('Choose two different available studies.');
    if (a.experiment?.isPractice == true || b.experiment?.isPractice == true) {
      return SavedStudyComparison._(
        a,
        b,
        const [],
        'Review practice attempts independently. A difference in help or mistake counts is not a measure of mastery.',
      );
    }
    if (a.experiment?.isSolve == true || b.experiment?.isSolve == true) {
      return SavedStudyComparison._(
        a,
        b,
        const [],
        'Review the two independent results. Distinct solution sets cannot be paired as scalar differences.',
      );
    }
    final left = StudyMetricSet.fromEntry(a),
        right = StudyMetricSet.fromEntry(b);
    if (left == null || right == null || left.signature != right.signature) {
      return SavedStudyComparison._(
        a,
        b,
        const [],
        'No numeric difference: these studies have different models, interpretations, coefficient dimensions, or unverified axis labels. Review their individual results instead.',
      );
    }
    final lookup = {for (final metric in right.metrics) metric.key: metric};
    final rows = <StudyComparisonRow>[];
    for (final metric in left.metrics) {
      final match = lookup[metric.key];
      if (match != null &&
          match.unit == metric.unit &&
          match.output == metric.output)
        rows.add(StudyComparisonRow(metric, match));
    }
    return SavedStudyComparison._(a, b, List.unmodifiable(rows), left.note);
  }
}
