import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/binomial_interval_study.dart';
import 'package:swordnote/features/science_lab/binomial_interval_screen.dart';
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
  BinomialIntervalStudy parse(String input) =>
      BinomialIntervalStudy.parse(input);
  test('balanced and boundary counts match independent reference roots', () {
    final s = parse(BinomialIntervalStudy.balancedExample);
    expect(s.lower.approximate, closeTo(.187086028447, 1e-11));
    expect(s.upper.approximate, closeTo(.812913971553, 1e-11));
    expect(s.estimate.toString(), '1/2');
    expect(s.lowerTailAtProbe.toString(), '319/512');
    expect(s.upperTailAtProbe.toString(), '319/512');
    final a = parse(BinomialIntervalStudy.zeroExample),
        b = parse(BinomialIntervalStudy.allExample);
    expect(a.lower.low, SpanFraction.zero);
    expect(a.upper.approximate, closeTo(.308497107819, 1e-11));
    expect(b.lower.approximate, closeTo(.691502892181, 1e-11));
    expect(b.upper.high, SpanFraction.one);
  });
  test('four-trial Bernoulli exact repeated coverage', () {
    final s = parse(BinomialIntervalStudy.coverageExample);
    expect(
      s.points
          .map((p) => p.mass * SpanFraction(BigInt.from(256), BigInt.one))
          .map((v) => v.toString()),
      ['81', '108', '54', '12', '1'],
    );
    expect(s.points.map((p) => p.includesProbe), [
      true,
      true,
      true,
      true,
      false,
    ]);
    expect(s.coverage.toString(), '255/256');
  });
  test('exact endpoint and coverage at equality versus outside', () {
    final a = parse(BinomialIntervalStudy.boundaryExample),
        b = parse(BinomialIntervalStudy.outsideExample);
    expect(a.upper.low.toString(), '3/4');
    expect(a.upper.low, a.upper.high);
    expect(a.includesProbe, isTrue);
    expect(a.coverage, SpanFraction.one);
    expect(b.includesProbe, isFalse);
    expect(b.coverage.toString(), '4/5');
    expect(b.points.map((p) => p.includesProbe), [false, true]);
    expect(b.points.map((p) => p.mass.toString()), ['1/5', '4/5']);
  });
  test('all probe grid coverage and exact endpoint enclosures', () {
    for (final n in [1, 2, 5, 10, 60]) {
      for (final c in ['1/2', '19/20', '9/10']) {
        for (final p in ['0', '1/100', '1/4', '1/2', '3/4', '99/100', '1']) {
          final s = parse(
                'Binomial interval: n=$n; k=0; confidence=$c; probe=$p',
              ),
              r = s.coverage;
          expect(r.n * s.confidence.d >= s.confidence.n * r.d, isTrue);
          expect(
            s.points.fold(SpanFraction.zero, (sum, p) => sum + p.mass),
            SpanFraction.one,
          );
          if (p == '0' || p == '1') expect(r, SpanFraction.one);
          final t = s.withView(k: n ~/ 2);
          final l = t.lower, h = t.upper, scale = BigInt.one << 40;
          for (final endpoint in [l, h]) {
            final width = endpoint.high - endpoint.low;
            expect(width.n * scale <= width.d, isTrue);
          }
          expect(l.approximate <= h.approximate, isTrue);
        }
      }
    }
  });
  test('endpoint brackets enclose exact tail sign, including large n', () {
    for (final n in [1, 10, 60]) {
      for (final k in [0, n ~/ 2, n].toSet()) {
        final s = parse(
          'Binomial interval: n=$n; k=$k; confidence=19/20; probe=1/2',
        );
        final q = s.tailCutoff;
        int cmp(SpanFraction a) => (a.n * q.d).compareTo(q.n * a.d);
        // Dyadic denominator is up to 2^40; direct constructor allows
        // the exact root-bracket probes via an independent integer sum.
        SpanFraction tail(SpanFraction p, bool upper) {
          var c = BigInt.one, sum = BigInt.zero;
          for (var j = 0; j <= n; j++) {
            if (upper ? j >= k : j <= k)
              sum += c * p.n.pow(j) * (p.d - p.n).pow(n - j);
            if (j < n) c = c * BigInt.from(n - j) ~/ BigInt.from(j + 1);
          }
          return SpanFraction(sum, p.d.pow(n));
        }

        if (k > 0) {
          expect(cmp(tail(s.lower.low, true)) <= 0, isTrue);
          expect(cmp(tail(s.lower.high, true)) >= 0, isTrue);
        }
        if (k < n) {
          expect(cmp(tail(s.upper.low, false)) >= 0, isTrue);
          expect(cmp(tail(s.upper.high, false)) <= 0, isTrue);
        }
      }
    }
  });
  test(
    'invalid counts, confidence, probability and huge denominator rejected',
    () {
      for (final replacement in [
        'n=0',
        'n=61',
        'n=99999999999999999',
        'k=11',
        'confidence=0',
        'confidence=1',
        'confidence=2',
        'probe=-1/10',
        'probe=11/10',
        'probe=1/1000000000001',
      ]) {
        final field = replacement.split('=').first;
        final r = BinomialIntervalStudy.balancedExample.replaceFirst(
          RegExp('$field=[^;]+'),
          replacement,
        );
        expect(() => parse(r), throwsFormatException, reason: r);
      }
    },
  );
  test(
    'snapshot, report, recognized request and comparison preserve exact inputs',
    () {
      final s = parse(BinomialIntervalStudy.balancedExample),
          t = s.withView(k: 3);
      final snap = ExperimentSnapshot.binomialInterval(
        source: s.request,
        study: t,
      );
      final restored = ExperimentSnapshot.decode(snap.encode());
      expect(restored.source, s.request);
      expect(restored.binomialInterval!.request, t.request);
      final map = jsonDecode(snap.encode()) as Map<String, dynamic>;
      map['binomialInterval'] = t.request + ' ';
      expect(
        () => ExperimentSnapshot.decode(jsonEncode(map)),
        throwsFormatException,
      );
      SavedFormulaPin pin(BinomialIntervalStudy v) => SavedFormulaPin(
        id: 's',
        payload: ExperimentSnapshot.binomialInterval(
          source: s.request,
          study: v,
        ).encode(),
        createdAt: DateTime.utc(2026),
      );
      final report = StudyReport.fromPin(pin(t))!;
      expect(report.title, 'Binomial confidence intervals');
      expect(report.evidence, contains('Exact endpoint brackets'));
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
    'phone composer edits probe, saves and reopens observed interval',
    (t) async {
      t.view.physicalSize = const Size(360, 760);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final pins = <SavedFormulaPin>[];
      await t.pumpWidget(
        MaterialApp(
          home: VisualStudyLibraryScreen(
            noteTitle: 'Interval study',
            initialText: BinomialIntervalStudy.boundaryExample,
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
      expect(find.byType(BinomialIntervalScreen), findsOneWidget);
      await enter(
        t,
        key('binomial-interval-input'),
        BinomialIntervalStudy.outsideExample,
      );
      expect(
        t.widget<FilledButton>(key('save-experiment-study')).onPressed,
        isNull,
      );
      await tap(t, key('binomial-interval-calculate'));
      await reveal(t, key('binomial-interval-coverage'));
      expect(
        t.widget<SelectableText>(key('binomial-interval-coverage')).data,
        contains('4/5'),
      );
      await reveal(t, key('binomial-interval-probe'));
      t.widget<Slider>(key('binomial-interval-probe')).onChanged!(.75);
      await t.pumpAndSettle();
      await reveal(t, key('binomial-interval-inclusion'));
      expect(
        t.widget<SelectableText>(key('binomial-interval-inclusion')).data,
        contains('includes'),
      );
      await tap(t, key('save-experiment-study'));
      expect(pins.single.payload, contains('probe=3/4'));
      await t.pageBack();
      await t.pumpAndSettle();
      await t.pageBack();
      await t.pumpAndSettle();
      await tap(t, find.text('Binomial confidence intervals').last);
      await reveal(t, key('binomial-interval-coverage'));
      expect(
        t.widget<SelectableText>(key('binomial-interval-coverage')).data,
        contains('Coverage = 1'),
      );
      expect(t.takeException(), isNull);
    },
  );
}
