import 'frequency_response_study.dart';

import 'dart:convert';

import '../canvas/domain/note_library.dart';
import 'formula_snapshot.dart';
import 'formula_engine.dart';
import 'vector_snapshot.dart';
import 'vector_study.dart';
import 'chemistry_snapshot.dart';
import 'concentration_study.dart';
import 'experiment_snapshot.dart';

enum SavedStudySubject {
  physics('Physics'),
  electrical('Electrical'),
  chemistry('Chemistry'),
  biology('Biology'),
  mathematics('Mathematics'),
  data('Data analysis'),
  measurement('Measurement'),
  unavailable('Unavailable');

  const SavedStudySubject(this.label);
  final String label;
}

enum SavedStudySort {
  newest('Newest first'),
  oldest('Oldest first'),
  title('Title A–Z');

  const SavedStudySort(this.label);
  final String label;
}

/// A validated, in-memory entry. Decodes only the kind named by the saved
/// payload once per load. Never indexes arbitrary unsupported payload text.
class SavedStudyEntry {
  const SavedStudyEntry._(
    this.pin,
    this.subject,
    this.title,
    this.subtitle,
    this.searchable, {
    this.formula,
    this.vector,
    this.chemistry,
    this.experiment,
  });
  final SavedFormulaPin pin;
  final SavedStudySubject subject;
  final String title, subtitle, searchable;
  final FormulaSnapshot? formula;
  final VectorSnapshot? vector;
  final ChemistrySnapshot? chemistry;
  final ExperimentSnapshot? experiment;
  bool get available => subject != SavedStudySubject.unavailable;

  factory SavedStudyEntry.fromPin(SavedFormulaPin pin) {
    SavedStudyEntry entry(
      SavedStudySubject subject,
      String title,
      String subtitle,
      String source, {
      String extra = '',
      FormulaSnapshot? formula,
      VectorSnapshot? vector,
      ChemistrySnapshot? chemistry,
      ExperimentSnapshot? experiment,
    }) => SavedStudyEntry._(
      pin,
      subject,
      title,
      subtitle,
      '$source\n$title\n${subject.label}\n$subtitle\n$extra',
      formula: formula,
      vector: vector,
      chemistry: chemistry,
      experiment: experiment,
    );
    try {
      if (pin.payload.length > ExperimentSnapshot.maxAcceptedPayloadLength)
        throw const FormatException('Too large');
      final data = jsonDecode(pin.payload);
      if (data is! Map<String, dynamic>)
        throw const FormatException('Invalid study');
      switch (data['kind']) {
        case 'formula':
          final f = FormulaSnapshot.decode(pin.payload), model = f.model;
          final subject = switch (model.scene) {
            FormulaScene.circuit ||
            FormulaScene.power => SavedStudySubject.electrical,
            FormulaScene.concentration ||
            FormulaScene.amount => SavedStudySubject.chemistry,
            FormulaScene.generic => SavedStudySubject.mathematics,
            _ => SavedStudySubject.physics,
          };
          final values = model.variables
              .map(
                (v) =>
                    '${v.symbol} = ${f.values[v.symbol]} ${v.unit}'.trimRight(),
              )
              .join(' · ');
          return entry(
            subject,
            model.equation,
            '${model.title}\n$values\nGraph: ${f.axis} · ${f.domainMin}–${f.domainMax}',
            f.source,
            formula: f,
          );
        case 'vector2d':
        case 'vector':
          final v = VectorSnapshot.decode(pin.payload), m = v.model;
          return entry(
            SavedStudySubject.mathematics,
            m.dimensions == 2
                ? 'Cartesian vector study'
                : '${m.dimensions}D vector study',
            'A = ${vectorText(m.a.values)} · B = ${vectorText(m.b.values)} · ${m.operation.label}',
            v.source,
            extra:
                'A.x = ${m.a.x} A.y = ${m.a.y} B.x = ${m.b.x} B.y = ${m.b.y} ${m.a.values.join(" ")} ${m.b.values.join(" ")}',
            vector: v,
          );
        case 'chemistry':
          final c = ChemistrySnapshot.decode(pin.payload);
          final title = c.isDilution
              ? 'Dilution · ${c.composition.formula}'
              : 'Composition · ${c.composition.formula}';
          final unit = c.amountUnit == AmountUnit.grams ? 'g' : 'mol';
          final volumes = c.isDilution
              ? '\nInitial volume ${c.initialVolume} ${c.initialUnit!.name} · Final volume ${c.finalVolume} ${c.finalUnit!.name}'
              : '';
          return entry(
            SavedStudySubject.chemistry,
            title,
            '${c.source}\nAmount: ${c.amount} $unit$volumes',
            c.source,
            chemistry: c,
          );
        case 'experiment':
          final e = ExperimentSnapshot.decode(pin.payload);
          SavedStudyEntry exp(
            SavedStudySubject s,
            String title,
            String subtitle, {
            String extra = '',
          }) =>
              entry(s, title, subtitle, e.source, extra: extra, experiment: e);
          if (e.isFrequencyResponse) {
            final s = e.frequencyResponse!;
            return exp(
              SavedStudySubject.mathematics,
              FrequencyResponseStudy.isMarginRequest(e.source)
                  ? 'Gain and phase margins'
                  : FrequencyResponseStudy.isResonanceRequest(e.source)
                  ? 'Resonance and bandwidth'
                  : FrequencyResponseStudy.isCriterionRequest(e.source)
                  ? 'Nyquist criterion'
                  : FrequencyResponseStudy.isNyquistRequest(e.source)
                  ? 'Nyquist complex response'
                  : 'Bode frequency response',
              s.summary,
              extra: s.request,
            );
          }
          if (e.isRidgeRegression) {
            final s = e.ridgeRegression!;
            return exp(
              SavedStudySubject.mathematics,
              'Ridge regularization',
              s.summary,
              extra: s.request,
            );
          }
          if (e.isProbabilityCalibration) {
            final s = e.probabilityCalibration!;
            return exp(
              SavedStudySubject.mathematics,
              'Probability calibration',
              s.summary,
              extra: s.request,
            );
          }
          if (e.isLogisticTraining) {
            final s = e.logisticTraining!;
            return exp(
              SavedStudySubject.mathematics,
              'Logistic regression training',
              s.summary,
              extra: s.request,
            );
          }
          if (e.isRankingCurves) {
            final s = e.rankingCurves!;
            return exp(
              SavedStudySubject.mathematics,
              'ROC and precision–recall',
              s.summary,
              extra: s.request,
            );
          }
          if (e.isBinaryClassification) {
            final s = e.binaryClassification!;
            return exp(
              SavedStudySubject.mathematics,
              'Binary classification',
              s.summary,
              extra: s.request,
            );
          }
          if (e.isGradientDescent) {
            final s = e.gradientDescent!;
            return exp(
              SavedStudySubject.mathematics,
              'Gradient descent lab',
              s.summary,
              extra: s.request,
            );
          }
          if (e.isWeightedComparison) {
            final s = e.weightedComparison!;
            return exp(
              SavedStudySubject.mathematics,
              'Weighted model comparison',
              s.summary,
              extra: s.request,
            );
          }
          if (e.isBinomialInterval) {
            final s = e.binomialInterval!;
            return exp(
              SavedStudySubject.mathematics,
              'Binomial confidence intervals',
              s.summary,
              extra: s.request,
            );
          }
          if (e.isSamplingDistribution) {
            final s = e.samplingDistribution!;
            return exp(
              SavedStudySubject.mathematics,
              'Sampling distributions',
              s.summary,
              extra: s.request,
            );
          }
          if (e.isJointProbability) {
            final s = e.jointProbability!;
            return exp(
              SavedStudySubject.mathematics,
              'Joint probability',
              s.summary,
              extra: s.request,
            );
          }
          if (e.isRcSampling) {
            final s = e.rcSampling!;
            return exp(
              SavedStudySubject.mathematics,
              'RC sampling comparison',
              s.summary,
              extra: s.request,
            );
          }
          if (e.isUnitCircle) {
            final s = e.unitCircle!;
            return exp(
              SavedStudySubject.mathematics,
              'Unit-circle stability',
              s.summary,
              extra: s.request,
            );
          }
          if (e.isDifferenceEquation) {
            final s = e.differenceEquation!;
            return exp(
              SavedStudySubject.mathematics,
              'Difference equations',
              s.summary,
              extra: s.request,
            );
          }
          if (e.isZTransform) {
            final s = e.zTransform!;
            return exp(
              SavedStudySubject.mathematics,
              'Z-transform',
              s.summary,
              extra: s.request,
            );
          }
          if (e.isLocusGeometry) {
            final s = e.locusGeometry!;
            return exp(
              SavedStudySubject.mathematics,
              'Root-locus geometry',
              s.summary,
              extra: s.request,
            );
          }
          if (e.isRootLocus) {
            final s = e.rootLocus!;
            return exp(
              SavedStudySubject.mathematics,
              'Root locus',
              s.summary,
              extra: s.request,
            );
          }
          if (e.isRouthStability) {
            final s = e.routhStability!, a = s.analysis;
            return exp(
              SavedStudySubject.mathematics,
              'Routh–Hurwitz stability',
              '${s.summary} · ${a.classification}',
              extra: s.request,
            );
          }
          if (e.isBlockAlgebra) {
            final s = e.blockAlgebra!;
            return exp(
              SavedStudySubject.mathematics,
              'Block-diagram algebra',
              s.summary,
              extra: s.request,
            );
          }
          if (e.isStepPerformance) {
            final s = e.stepPerformance!;
            return exp(
              SavedStudySubject.mathematics,
              'Step response measurements',
              s.summary,
              extra: s.request,
            );
          }
          if (e.isTransferResponse) {
            final s = e.transferResponse!;
            return exp(
              SavedStudySubject.mathematics,
              'Transfer function and response',
              s.summary,
              extra: s.request,
            );
          }
          if (e.isControlState) {
            final s = e.controlState!;
            return exp(
              SavedStudySubject.mathematics,
              'Eigenvalues and state stability',
              s.summary,
              extra: s.request,
            );
          }
          if (e.isElimination) {
            final m = e.elimination!;
            return exp(
              SavedStudySubject.mathematics,
              'Matrix elimination',
              m.summary,
              extra: m.request,
            );
          }
          if (e.isMatrix) {
            final m = e.matrix!;
            return exp(
              SavedStudySubject.mathematics,
              'Matrix workbench',
              m.summary,
              extra: m.request,
            );
          }
          if (e.isVectorSpan) {
            final v = e.vectorSpan!;
            return exp(
              SavedStudySubject.mathematics,
              '${v.dimensions}D vector span and basis',
              '${v.count} generators · rank ${v.analysis.rank} · target ${v.analysis.inSpan ? "in span" : "outside span"}',
              extra: v.request,
            );
          }
          if (e.isCategoryCounts) {
            final c = e.categoryCounts!;
            return exp(
              SavedStudySubject.data,
              'Category counts',
              c.summary,
              extra: '${c.lines} ${c.leaderDescription}',
            );
          }
          if (e.isNumeracy) {
            final n = e.numeracy!;
            return exp(
              SavedStudySubject.mathematics,
              n.operation.label,
              n.equation,
              extra: n.explanation,
            );
          }
          if (e.isGeometry) {
            final g = e.geometry!;
            return exp(
              SavedStudySubject.mathematics,
              '${g.kind.label} geometry study',
              g.angleType != null
                  ? '${g.a}° · ${g.angleType}'
                  : '${g.a} cm${g.b == null ? '' : ' by ${g.b} cm'}',
              extra:
                  g.angleType ??
                  'Area ${g.area} cm² perimeter ${g.perimeter} cm',
            );
          }
          if (e.isFractions) {
            final f = e.fractions!;
            return exp(
              SavedStudySubject.mathematics,
              'Fraction study',
              f.equation,
              extra: f.operation.label,
            );
          }
          if (e.isArithmetic) {
            final a = e.arithmetic!;
            return exp(
              SavedStudySubject.mathematics,
              'Whole-number arithmetic study',
              a.equation,
              extra: a.operation.label,
            );
          }
          if (e.isUncertainty) {
            final u = e.uncertainty!;
            return exp(
              SavedStudySubject.measurement,
              'Measurement uncertainty study',
              '${u.operation.label} · a = ${u.a} ± ${u.ua} ${u.unitA.symbol} · b = ${u.b} ± ${u.ub} ${u.unitB.symbol}',
              extra:
                  'rho = ${u.rho} · result ${u.result} ± ${u.combinedUncertainty} ${u.resultUnit}',
            );
          }
          if (e.isUnits) {
            final u = e.units!;
            return exp(
              SavedStudySubject.measurement,
              'Unit conversion study',
              '${u.quantity.label} · ${u.value} ${u.from.symbol} → ${u.result} ${u.to.symbol}',
              extra:
                  'unit conversion measurement canonical ${u.canonical} ${u.quantity.canonicalSymbol}',
            );
          }
          if (e.isWaves) {
            final w = e.waves!, s = w.atFractions(e.probe!, e.fraction!);
            return exp(
              SavedStudySubject.physics,
              'Wave superposition experiment',
              '${w.interference} · A₁ = ${w.amplitudeA} cm · A₂ = ${w.amplitudeB} cm\nλ = ${w.wavelength} m · f = ${w.frequency} Hz · φ = ${w.phaseDegrees}°',
              extra:
                  'probe x = ${s.x} m · t = ${s.time} s · interference resultant amplitude = ${w.resultantAmplitude} cm',
            );
          }
          if (e.isThermal) {
            final t = e.thermal!;
            return exp(
              SavedStudySubject.physics,
              'Thermal relaxation experiment',
              '${t.direction} · T₀ = ${t.initialTemperature} °C · Ta = ${t.ambientTemperature} °C\nk = ${t.rateConstant} 1/s · t = ${t.atFraction(e.fraction!).time} s',
              extra:
                  'Newtonian heating cooling thermal equilibrium time = ${t.duration} s',
            );
          }
          if (e.isEnzyme) {
            final z = e.enzyme!;
            return exp(
              SavedStudySubject.biology,
              'Enzyme saturation experiment',
              'S = ${z.substrate} mM · Km = ${z.km} mM\nVmax = ${z.vmax} mM/s · range ${z.range} mM',
            );
          }
          if (e.isKinetics) {
            final k = e.kinetics!;
            return exp(
              SavedStudySubject.chemistry,
              'Reaction kinetics experiment',
              '${k.order.label} · A0 = ${k.initialConcentration} mol/L\nk = ${k.rateConstant} ${k.order.rateConstantUnit} · t = ${k.atFraction(e.fraction!).time} s',
              extra: 'time = ${k.duration} s',
            );
          }
          if (e.isPractice) {
            final a = e.practice!;
            return exp(
              a.isPhysics
                  ? (a.tutor.question.model.scene == FormulaScene.circuit
                        ? SavedStudySubject.electrical
                        : SavedStudySubject.physics)
                  : SavedStudySubject.mathematics,
              a.isPhysics
                  ? 'Physics practice attempt'
                  : 'Algebra practice attempt',
              '${e.source}\n${a.records.length} steps · ${a.struggled} to review',
              extra:
                  '${a.isFocused ? "focused practice" : "full practice"} ${a.difficultKinds.map((k) => a.stepFor(k).title).join(" ")}',
            );
          }
          if (e.isSolve) {
            final s = e.solve!, model = s.formula.model;
            final subject = switch (model.scene) {
              FormulaScene.circuit ||
              FormulaScene.power => SavedStudySubject.electrical,
              FormulaScene.concentration ||
              FormulaScene.amount => SavedStudySubject.chemistry,
              FormulaScene.generic => SavedStudySubject.mathematics,
              _ => SavedStudySubject.physics,
            };
            return exp(
              subject,
              'Equation solving study',
              '${e.source}\nSolve ${s.unknown} · target ${s.target} · ${s.lower} to ${s.upper}',
              extra:
                  '${s.result.message} ${s.result.solutions.map((r) => r.value).join(" ")} ${s.formula.values.entries.where((v) => v.key != s.unknown).map((v) => '${v.key} = ${v.value}').join(" · ")}',
            );
          }
          if (e.isIntegral) {
            final i = e.integral!;
            return exp(
              SavedStudySubject.mathematics,
              'Definite integral study',
              '${e.source}\n${i.formula.axis}: ${i.start} to ${i.end} · ${i.rectangles} rectangles',
              extra: i.formula.values.entries
                  .map((v) => '${v.key} = ${v.value}')
                  .join(' · '),
            );
          }
          if (e.isBinomial) {
            final b = e.binomial!;
            return exp(
              SavedStudySubject.mathematics,
              'Binomial probability experiment',
              '${e.source}\nn = ${b.trials} · p = ${b.probability} · interval ${b.lower}–${b.upper}',
            );
          }
          if (e.isPh) {
            final ph = e.ph!;
            return exp(
              SavedStudySubject.chemistry,
              'pH dilution experiment',
              '${e.source}\n${ph.kind.label} · c = ${ph.concentration} mol/L · factor = ${ph.dilution}',
            );
          }
          if (e.isGas) {
            final g = e.gas!;
            return exp(
              SavedStudySubject.chemistry,
              'Ideal gas experiment',
              '${e.source}\nn = ${g.amount} mol · T = ${g.temperature} K · V = ${g.volume} L',
            );
          }
          if (e.isRc) {
            final r = e.rc!;
            return exp(
              SavedStudySubject.electrical,
              'RC charging experiment',
              '${e.source}\nV = ${r.voltage} V · R = ${r.resistance} ohm · C = ${r.capacitanceUf} uF',
            );
          }
          if (e.isSpring) {
            final s = e.spring!;
            return exp(
              SavedStudySubject.physics,
              'Spring oscillator experiment',
              '${e.source}\nm = ${s.mass} kg · k = ${s.stiffness} N/m · A = ${s.amplitude} m',
            );
          }
          if (e.isDiffusion) {
            final d = e.diffusion!;
            return exp(
              SavedStudySubject.biology,
              'Diffusion experiment',
              '${e.source}\nStep ${e.step} · exchange ${d.exchange * 100}%',
              extra: 'left ${d.left} right ${d.right} mmol/L',
            );
          }
          return exp(
            SavedStudySubject.data,
            'Data analysis experiment',
            '${e.xLabel} / ${e.yLabel}\n${e.source}',
            extra:
                '${e.csvHeader == null ? '' : 'Reviewed CSV import '} ${e.pairs ?? ''}',
          );
      }
    } on FormatException {
      // Incompatible/malformed rows remain visible for explicit removal.
    }
    return SavedStudyEntry._(
      pin,
      SavedStudySubject.unavailable,
      'Unavailable saved visualization',
      'Unsupported or invalid saved data. You can remove this item.',
      'Unavailable saved visualization',
    );
  }
}

List<SavedStudyEntry> filterSavedStudies(
  Iterable<SavedStudyEntry> entries, {
  String query = '',
  SavedStudySubject? subject,
  SavedStudySort sort = SavedStudySort.newest,
}) {
  final terms = normalizeNoteSearch(query)
      .split(' ')
      .where((t) => t.isNotEmpty)
      .toList();
  final result = entries.where((e) {
    if (subject != null && e.subject != subject) return false;
    final searchable = normalizeNoteSearch(e.searchable);
    return terms.every(searchable.contains);
  }).toList();
  result.sort((a, b) {
    final comparison = switch (sort) {
      SavedStudySort.newest => b.pin.createdAt.compareTo(a.pin.createdAt),
      SavedStudySort.oldest => a.pin.createdAt.compareTo(b.pin.createdAt),
      SavedStudySort.title => normalizeNoteSearch(
        a.title,
      ).compareTo(normalizeNoteSearch(b.title)),
    };
    return comparison != 0 ? comparison : a.pin.id.compareTo(b.pin.id);
  });
  return List.unmodifiable(result);
}
