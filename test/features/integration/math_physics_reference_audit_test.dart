import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/binomial_study.dart';
import 'package:swordnote/features/science_lab/formula_change.dart';
import 'package:swordnote/features/science_lab/formula_engine.dart';
import 'package:swordnote/features/science_lab/formula_integral.dart';
import 'package:swordnote/features/science_lab/formula_snapshot.dart';
import 'package:swordnote/features/science_lab/ideal_gas_study.dart';
import 'package:swordnote/features/science_lab/measurement_uncertainty.dart';
import 'package:swordnote/features/science_lab/rc_charge_study.dart';
import 'package:swordnote/features/science_lab/spring_oscillator.dart';
import 'package:swordnote/features/science_lab/thermal_study.dart';
import 'package:swordnote/features/science_lab/vector_study.dart';
import 'package:swordnote/features/science_lab/wave_superposition.dart';
import 'package:swordnote/features/science_lab/text_visualization_screen.dart';
import 'package:swordnote/features/study/data_analysis/data_study.dart';
import 'package:swordnote/features/study/examples/curriculum_examples.dart';

import '../science_lab/chemical_composition_screen_test.dart' show reveal;

final parser = FormulaParser();
FormulaModel model(String source) => parser.parse(source).model!;
void near(double? actual, double expected, {String? reason}) => expect(
  actual,
  closeTo(expected, math.max(1e-11, expected.abs() * 1e-10)),
  reason: reason,
);

void main() {
  test('independent changed SI inputs for every named physics relationship, units and bounds', () {
    for (final (source, values, expected, unit) in [
      ('F=mg', {'m': 7.5, 'g': 9.8}, 73.5, 'N'),
      ('F=ma', {'m': 4.0, 'a': 2.5}, 10.0, 'N'),
      ('K=½mv²', {'m': 3.0, 'v': 4.0}, 24.0, 'J'),
      ('W=1/2mv²', {'m': 3.0, 'v': 4.0}, 24.0, 'J'),
      ('E=mgh', {'m': 3.0, 'g': 9.8, 'h': 2.0}, 58.8, 'J'),
      ('V=IR', {'I': 1.5, 'R': 8.0}, 12.0, 'V'),
      ('P=VI', {'V': 12.0, 'I': 1.5}, 18.0, 'W'),
      ('p=mv', {'m': 3.0, 'v': 4.0}, 12.0, 'kg·m/s'),
      ('ρ=m/V', {'m': 3.0, 'V': .25}, 12.0, 'kg/m³'),
      ('v=d/t', {'d': 9.0, 't': 2.0}, 4.5, 'm/s'),
      ('F=kx', {'k': 8.0, 'x': .5}, 4.0, 'N'),
      ('P=F/A', {'F': 90.0, 'A': .75}, 120.0, 'Pa'),
      ('v=fλ', {'f': 3.0, 'L': 2.5}, 7.5, 'm/s'),
      ('f=1/T', {'T': .25}, 4.0, 'Hz'),
    ]) {
      final f = model(source);
      expect(f.scene, isNot(FormulaScene.generic), reason: source);
      expect(f.unit, unit, reason: source);
      near(f.evaluate(values), expected, reason: source);
      expect(
        f.evaluate({
          ...values,
          f.variables.first.symbol: f.variables.first.max + 1,
        }),
        isNull,
      );
      expect(
        f.evaluate({...values, f.variables.last.symbol: double.nan}),
        isNull,
      );
      final axis = f.variables.first.symbol;
      final p = f.plot(axis, values)!;
      for (final segment in p.segments) {
        expect(segment.every((r) => r.y.isFinite), isTrue, reason: source);
        expect(
          segment.every(
            (r) => r.x >= f.variables.first.min && r.x <= f.variables.first.max,
          ),
          isTrue,
        );
      }
    }
    expect(model('W=½mv²').description, contains('initial speed is zero'));
    expect(model('ρ=m/V').evaluate({'m': 2, 'V': 0}), isNull);
    expect(model('P=F/A').evaluate({'F': 10, 'A': 0}), isNull);
    expect(model('f=1/T').evaluate({'T': 0}), isNull);
  });

  test('ideal physics experiments obey independent invariants across parameter and time sweeps', () {
    for (final m in [.1, 2.0, 10.0]) {
      for (final k in [1.0, 8.0, 100.0]) {
        final spring = SpringOscillator(mass: m, stiffness: k, amplitude: .5);
        near(spring.period, 2 * math.pi * math.sqrt(m / k));
        for (var j = 0; j <= 40; j++) {
          final s = spring.at(j / 40);
          near(s.kinetic + s.potential, k / 8);
          near(m * s.acceleration, -k * s.position);
        }
      }
    }
    for (final v in [0.0, 5.0, 12.0]) {
      for (final r in [100.0, 1000.0, 10000.0]) {
        final rc = RcChargeStudy(
          voltage: v,
          resistance: r,
          capacitanceUf: 1000,
        );
        near(rc.tau, r / 1000);
        near(rc.at(.2).vc, v * (1 - math.exp(-1)));
        for (var j = 0; j <= 40; j++) {
          final a = rc.at(j / 40);
          near(a.vr + a.vc, v);
          near(a.currentMa * r / 1000, a.vr);
          near(a.chargeUc, 1000 * a.vc);
          near(a.energyMj, .5 * a.vc * a.vc);
        }
      }
    }
    for (final (initial, ambient) in [
      (80.0, 20.0),
      (5.0, 25.0),
      (20.0, 20.0),
    ]) {
      final t = ThermalStudy(
        initialTemperature: initial,
        ambientTemperature: ambient,
        rateConstant: .05,
        duration: 60,
      );
      near(t.at(20).temperature, ambient + (initial - ambient) / math.e);
      near(t.at(t.halfGapTime).temperature, (initial + ambient) / 2);
      for (var j = 0; j <= 30; j++) {
        final s = t.at(j * 2.0);
        expect(
          s.temperature,
          inInclusiveRange(
            math.min(initial, ambient),
            math.max(initial, ambient),
          ),
        );
        near(s.rate, -.05 * (s.temperature - ambient));
      }
    }
    final w = WaveSuperposition(
      amplitudeA: 3,
      amplitudeB: 4,
      wavelength: 2,
      frequency: .5,
      phaseDegrees: 90,
    );
    near(w.resultantAmplitude, 5);
    near(w.speed, 1);
    for (var j = 0; j <= 40; j++) {
      final a = w.atFractions(j / 40, .25);
      final phase = 2 * math.pi * (a.x / 2 - .5 * a.time);
      near(a.sum, 3 * math.sin(phase) + 4 * math.cos(phase));
      expect(a.sum.abs(), lessThanOrEqualTo(5 + 1e-10));
    }
    final gas = IdealGasStudy(amount: 1, temperature: 300, volume: 24);
    near(gas.pressure, 103.9307827269155);
    near(gas.pressureAt(GasAxis.volume, 48), gas.pressure / 2);
    near(gas.pressureAt(GasAxis.temperature, 600), 2 * gas.pressure);
  });

  test(
    'calculus, vector and statistics reference values and undefined cases',
    () {
      FormulaChangeAnalyzer analyzer(String s) => FormulaChangeAnalyzer(
        model: model(s),
        axis: 'x',
        values: {'x': 1},
        min: -5,
        max: 5,
      );
      expect(analyzer('y=x³').localRate(2)!.estimate, closeTo(12, 1e-5));
      expect(analyzer('y=sin(x)').localRate(0)!.estimate, closeTo(1, 1e-6));
      expect(analyzer('y=abs(x)').localRate(0), isNull);
      final a = FormulaIntegralAnalyzer(analyzer('y=x'));
      near(a.estimate(-2, 2)!.signed, 0);
      near(a.estimate(-2, 2)!.geometric, 4);
      near(
        FormulaIntegralAnalyzer(analyzer('y=x²')).estimate(2, 0)!.signed,
        -8 / 3,
      );
      expect(
        FormulaIntegralAnalyzer(analyzer('y=1/x')).estimate(-2, 2),
        isNull,
      );
      final v = VectorStudy.parse('Vectors (2,3) + (3,-2)');
      near(v.dot, 0);
      near(v.crossZ, -13);
      near(v.angleBetweenDegrees, 90);
      expect(
        VectorStudy.parse('Vectors (0,0) + (3,-2)').angleBetweenDegrees,
        isNull,
      );
      for (final n in [1, 10, 100]) {
        for (final p in [0.0, .01, .3, .5, .99, 1.0]) {
          final b = BinomialStudy(
            trials: n,
            probability: p,
            lower: 0,
            upper: n,
          );
          final mean = List.generate(
            n + 1,
            (k) => k * b.probabilities[k],
          ).reduce((a, b) => a + b);
          final variance = List.generate(
            n + 1,
            (k) => math.pow(k - mean, 2).toDouble() * b.probabilities[k],
          ).reduce((a, b) => a + b);
          near(mean, n * p);
          near(variance, n * p * (1 - p));
          near(b.intervalProbability, 1);
        }
      }
      final data = DataStudy.parse('Data: (1,2),(2,4),(3,3)');
      near(data.fit!.slope, .5);
      near(data.fit!.intercept, 2);
      near(data.diagnostics.rootMeanSquaredError, math.sqrt(.5));
      expect(DataStudy.parse('Data: (2,1),(2,3)').fit, isNull);
      near(
        MeasurementUncertainty.parse(MeasurementUncertainty.correlatedExample)
            .combinedUncertainty,
        0,
      );
    },
  );

  test('scientific notation remains an atomic number, not Euler constant or hidden multiplication', () {
    for (final (source, x, expected) in [
      ('y=1e-3*x', 2.0, .002),
      ('y=2E2+1.5e-1', 1.0, 200.15),
      ('y=.5e-2*x', 4.0, .02),
      ('y=1e-3^2', 1.0, 1e-6),
      ('y=1/(1e-3)', 1.0, 1000.0),
      ('y=2*e-3', 1.0, 2 * math.e - 3),
      ('y=১e-৩*x', 3.0, .003),
    ])
      near(model(source).evaluate({'x': x}), expected, reason: source);
    for (final source in [
      'y=1e-1000',
      'y=1e1000',
      'y=1e-3.5',
      'y=1 e-3',
      'y=1e- 3',
      'y=1e-3e-2',
    ]) {
      expect(parser.parse(source).valid, isFalse, reason: source);
    }
    const source = 'y=1e-3*x';
    final f = model(source);
    final pin = FormulaSnapshot.capture(
      source: source,
      model: f,
      values: {'x': 2},
      axis: 'x',
      domainMin: -2,
      domainMax: 2,
    );
    near(FormulaSnapshot.decode(pin.encode()).model.evaluate({'x': 2}), .002);
    // Do not quietly reinterpret an older incorrectly normalized snapshot.
    final old = jsonDecode(pin.encode()) as Map<String, dynamic>;
    old['equation'] = 'y = 1*e-3*x';
    expect(
      () => FormulaSnapshot.decode(jsonEncode(old)),
      throwsFormatException,
    );
  });

  test(
    'college example links use verified spring energy and binomial moments',
    () {
      final p = CurriculumExamples.entries.singleWhere(
        (e) => e.id == 'college-mech',
      );
      final s = SpringOscillator.parse(p.modelInput!);
      near(s.at(0).potential, 1);
      final q = CurriculumExamples.entries.singleWhere(
        (e) => e.id == 'college-prob',
      );
      final b = BinomialStudy.parse(q.modelInput!);
      near(b.mean, 3);
      near(b.variance, 2.1);
    },
  );

  testWidgets(
    'actual written scientific-notation composer visualizes result and keeps original source',
    (t) async {
      const source = 'y=1e-3*x';
      await t.pumpWidget(
        const MaterialApp(home: TextVisualizationScreen(initialText: source)),
      );
      await t.pumpAndSettle();
      final f = find.byKey(const ValueKey('visualize-submit'));
      await reveal(t, f);
      await t.tap(f);
      await t.pumpAndSettle();
      expect(find.text('Function relationship'), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.pageBack();
      await t.pumpAndSettle();
      expect(
        t
            .widget<TextField>(
              find.byKey(const ValueKey('visualization-input')),
            )
            .controller!
            .text,
        source,
      );
    },
  );
}
