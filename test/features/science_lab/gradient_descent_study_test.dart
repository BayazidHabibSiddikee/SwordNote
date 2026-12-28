import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/gradient_descent_study.dart';
import 'package:swordnote/features/science_lab/gradient_descent_screen.dart';
import 'package:swordnote/features/science_lab/vector_span_study.dart';
import 'package:swordnote/features/science_lab/experiment_snapshot.dart';
import 'package:swordnote/features/science_lab/formula_snapshot.dart';
import 'package:swordnote/features/science_lab/saved_study_index.dart';
import 'package:swordnote/features/science_lab/study_report.dart';
import 'package:swordnote/features/science_lab/saved_study_comparison.dart';
import 'package:swordnote/features/science_lab/recognized_candidates.dart';
import 'package:swordnote/features/science_lab/visual_study_library_screen.dart';

import 'vector_span_test.dart' show key, reveal, tap, enter;

void main() {
  GradientDescentStudy parse(String s) => GradientDescentStudy.parse(s);
  test('exact monotonic recurrence, gradient and quadratic loss', () {
    final s = parse(GradientDescentStudy.monotoneExample);
    expect(s.factors.single.toString(), '1/2');
    expect(s.globalRateLimit.toString(), '1');
    expect(s.behaviors.single, GradientAxisBehavior.monotone);
    expect(s.trajectory.take(3).map((r) => r.position.single.toString()), [
      '5',
      '3',
      '2',
    ]);
    expect(s.trajectory.take(3).map((r) => r.loss.toString()), [
      '16',
      '4',
      '1',
    ]);
    expect(s.current.gradient.single.toString(), '2');
    expect(s.convergesToMinimum, isTrue);
  });
  test('alternation, critical cycle and divergence are classified exactly', () {
    final a = parse(GradientDescentStudy.alternatingExample),
        b = parse(GradientDescentStudy.cycleExample),
        c = parse(GradientDescentStudy.divergentExample);
    expect(a.behaviors.single, GradientAxisBehavior.alternating);
    expect(a.trajectory[1].position.single.toString(), '-1');
    expect(a.current.loss.toString(), '1');
    expect(b.behaviors.single, GradientAxisBehavior.cycle);
    expect(b.trajectory[1].position.single.toString(), '-3');
    expect(b.trajectory.every((r) => r.loss.toString() == '16'), isTrue);
    expect(b.convergesToMinimum, isFalse);
    expect(c.behaviors.single, GradientAxisBehavior.divergent);
    expect(c.trajectory.take(3).map((r) => r.loss.toString()), [
      '16',
      '36',
      '81',
    ]);
    expect(c.current.position.single.toString(), '10');
  });
  test(
    'anisotropic and flat axes, exact minimizer with nonunique coordinate',
    () {
      final a = parse(GradientDescentStudy.anisotropicExample),
          b = parse(GradientDescentStudy.flatExample);
      expect(a.factors.map((v) => v.toString()), ['3/4', '0']);
      expect(a.current.position.map((v) => v.toString()), ['3', '0']);
      expect(a.current.loss.toString(), '9/2');
      expect(a.globalRateLimit.toString(), '1/2');
      expect(b.behaviors, [
        GradientAxisBehavior.oneStep,
        GradientAxisBehavior.flat,
      ]);
      expect(b.minimizer.map((v) => v.toString()), ['1', '9']);
      expect(b.current.loss, SpanFraction.zero);
    },
  );
  test('zero rate not stationary and inactive unstable axis does not prevent convergence', () {
    final f = parse(GradientDescentStudy.frozenExample);
    expect(f.behaviors.single, GradientAxisBehavior.frozen);
    expect(f.current.loss.toString(), '16');
    expect(f.convergesToMinimum, isFalse);
    final a = parse(
      'Gradient descent: a=[1,4]; center=[0,0]; start=[4,0]; rate=1; steps=3; at=1',
    );
    expect(a.behaviors, [
      GradientAxisBehavior.oneStep,
      GradientAxisBehavior.stationary,
    ]);
    expect(a.convergesToMinimum, isTrue);
    expect(a.current.loss, SpanFraction.zero);
    final flat = parse(
      'Gradient descent: a=[0,0]; center=[1,2]; start=[3,4]; rate=1000; steps=20; at=20',
    );
    expect(flat.globalRateLimit, isNull);
    expect(flat.initiallyOptimal, isTrue);
    expect(flat.current.position, flat.start);
  });
  test(
    'exact closed form equals recurrence even near a stability boundary',
    () {
      final s = parse(
        'Gradient descent: a=[2]; center=[1]; start=[5]; rate=99999/100000; steps=20; at=20',
      );
      final f = s.factors.single;
      expect(s.behaviors.single, GradientAxisBehavior.alternating);
      var power = SpanFraction.one;
      for (final r in s.trajectory) {
        expect(
          r.position.single,
          s.center.single + (s.start.single - s.center.single) * power,
        );
        power *= f;
      }
      final t = parse(
        'Gradient descent: a=[999/997,991/983]; center=[1/977,-1/971]; start=[1/967,1/953]; rate=997/9973; steps=20; at=20',
      );
      expect(t.current.loss.n.isNegative, isFalse);
      expect(t.trajectory.length, 21);
    },
  );
  test(
    'invalid convex parameters, dimensions, rates and step limits rejected',
    () {
      final r = GradientDescentStudy.monotoneExample;
      for (final v in [
        r.replaceFirst('a=[2]', 'a=[-2]'),
        r.replaceFirst('a=[2]', 'a=[2,1]'),
        r.replaceFirst('rate=1/4', 'rate=-1'),
        r.replaceFirst('rate=1/4', 'rate=1/1000001'),
        r.replaceFirst('steps=6', 'steps=21'),
        r.replaceFirst('at=2', 'at=7'),
        r.replaceFirst('a=[2]', 'a=[1001]'),
      ]) {
        expect(() => parse(v), throwsFormatException, reason: v);
      }
    },
  );
  test(
    'snapshot, exact source and comparison metrics preserve selected iteration',
    () {
      final s = parse(GradientDescentStudy.monotoneExample),
          t = s.withView(rate: SpanFraction(BigInt.from(3), BigInt.from(4)));
      final snap = ExperimentSnapshot.gradientDescent(
            source: s.request,
            study: t,
          ),
          restored = ExperimentSnapshot.decode(snap.encode());
      expect(restored.source, s.request);
      expect(restored.gradientDescent!.request, t.request);
      final map = jsonDecode(snap.encode()) as Map<String, dynamic>;
      map['gradientDescent'] = t.request + ' ';
      expect(
        () => ExperimentSnapshot.decode(jsonEncode(map)),
        throwsFormatException,
      );
      SavedFormulaPin pin(GradientDescentStudy v) => SavedFormulaPin(
        id: 's',
        payload: ExperimentSnapshot.gradientDescent(
          source: s.request,
          study: v,
        ).encode(),
        createdAt: DateTime.utc(2026),
      );
      final report = StudyReport.fromPin(pin(t))!;
      expect(report.title, 'Gradient descent lab');
      expect(report.evidence, contains('Exact factor(s)'));
      expect(report.fitsSection, isTrue);
      expect(
        StudyMetricSet.fromEntry(SavedStudyEntry.fromPin(pin(s)))!.signature,
        StudyMetricSet.fromEntry(SavedStudyEntry.fromPin(pin(t)))!.signature,
      );
      expect(
        recognizedCandidates('Lesson\n${s.request}').single.text,
        s.request,
      );
    },
  );
  testWidgets(
    'phone composer, exact rate preview, selected iteration and save/reopen',
    (t) async {
      t.view.physicalSize = const Size(360, 760);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final pins = <SavedFormulaPin>[];
      await t.pumpWidget(
        MaterialApp(
          home: VisualStudyLibraryScreen(
            noteTitle: 'Optimization',
            initialText: GradientDescentStudy.monotoneExample,
            load: () async => List.of(pins),
            save: (_) async => throw StateError('wrong route'),
            saveExperiment: (p) async => pins.add(
              SavedFormulaPin(
                id: 's',
                payload: p.encode(),
                createdAt: DateTime.utc(2026),
              ),
            ),
            remove: (_) async => throw StateError('unexpected deletion'),
          ),
        ),
      );
      await t.pumpAndSettle();
      await tap(t, find.text('New visualization'));
      await tap(t, key('visualize-submit'));
      expect(find.byType(GradientDescentScreen), findsOneWidget);
      await enter(
        t,
        key('gradient-descent-input'),
        GradientDescentStudy.anisotropicExample,
      );
      expect(
        t.widget<FilledButton>(key('save-experiment-study')).onPressed,
        isNull,
      );
      await tap(t, key('gradient-descent-calculate'));
      await reveal(t, key('gradient-descent-loss'));
      expect(
        t.widget<SelectableText>(key('gradient-descent-loss')).data,
        contains('9/2'),
      );
      await tap(t, find.text('Critical limit'));
      await reveal(t, key('gradient-descent-outcome'));
      expect(
        t.widget<SelectableText>(key('gradient-descent-outcome')).data,
        contains('two-cycle'),
      );
      await reveal(t, key('gradient-descent-iteration'));
      t.widget<Slider>(key('gradient-descent-iteration')).onChanged!(2);
      await t.pumpAndSettle();
      await reveal(t, key('gradient-descent-position'));
      expect(
        t.widget<SelectableText>(key('gradient-descent-position')).data,
        contains('[1, 4]'),
      );
      await tap(t, key('save-experiment-study'));
      expect(pins.single.payload, contains('rate=1/2; steps=8; at=2'));
      await t.pageBack();
      await t.pumpAndSettle();
      await t.pageBack();
      await t.pumpAndSettle();
      await tap(t, find.text('Gradient descent lab').last);
      await reveal(t, key('gradient-descent-position'));
      expect(
        t.widget<SelectableText>(key('gradient-descent-position')).data,
        contains('[1, 4]'),
      );
      expect(t.takeException(), isNull);
    },
  );
}
