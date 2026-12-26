import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/ranking_curves_study.dart';
import 'package:swordnote/features/science_lab/ranking_curves_screen.dart';
import 'package:swordnote/features/science_lab/binary_classification_study.dart';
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
  RankingCurvesStudy parse(String s) => RankingCurvesStudy.parse(s);
  test(
    'mixed example exact ROC and AP, with per-threshold independent counts',
    () {
      final s = parse(RankingCurvesStudy.mixedExample);
      expect(s.points.length, 7);
      expect(s.rocAuc.toString(), '2/3');
      expect(s.rankAuc, s.rocAuc);
      expect(s.averagePrecision.toString(), '34/45');
      expect(s.points.first.threshold, isNull);
      expect(s.points.first.precision, isNull);
      expect(s.points.first.recall, SpanFraction.zero);
      expect(s.points.first.fpr, SpanFraction.zero);
      for (final p in s.points.skip(1)) {
        final direct = BinaryClassificationStudy(
          s.scores,
          s.actual,
          p.threshold!,
        );
        expect(
          [p.tp, p.fp, p.tn, p.fn],
          [direct.tp, direct.fp, direct.tn, direct.fn],
        );
        expect(p.precision, direct.precision);
        expect(p.recall, direct.recall);
        expect(p.fpr, direct.falsePositiveRate);
      }
      expect(s.points.last.recall, SpanFraction.one);
      expect(s.points.last.fpr, SpanFraction.one);
      expect(s.points.last.precision, s.prevalence);
    },
  );
  test('tied scores enter simultaneously with rank half-credit and no artificial points', () {
    final s = parse(RankingCurvesStudy.tieExample);
    expect(s.points.length, 4);
    expect(s.rocAuc.toString(), '7/8');
    expect(s.averagePrecision.toString(), '5/6');
    expect([s.current.tp, s.current.fp], [2, 1]);
    expect(s.current.threshold.toString(), '1/2');
    final permuted = parse(
      'ROC PR: scores=[9/10,1/2,1/2,1/10]; actual=[1,0,1,0]; at=2',
    );
    expect(permuted.rocAuc, s.rocAuc);
    expect(permuted.averagePrecision, s.averagePrecision);
    final all = parse(RankingCurvesStudy.allTieExample);
    expect(all.points.length, 2);
    expect(all.rocAuc.toString(), '1/2');
    expect(all.averagePrecision.toString(), '1/4');
    expect(all.points.first.threshold, isNull);
    expect(all.points.first.tp + all.points.first.fp, 0);
    expect(all.points.last.threshold, SpanFraction.one);
    expect(all.points.last.tp + all.points.last.fp, 4);
  });
  test('perfect and reversed ranking extremes, AP not trapezoidal area', () {
    final a = parse(RankingCurvesStudy.perfectExample),
        b = parse(RankingCurvesStudy.reverseExample);
    expect(a.rocAuc, SpanFraction.one);
    expect(a.averagePrecision, SpanFraction.one);
    expect(b.rocAuc, SpanFraction.zero);
    expect(b.averagePrecision.toString(), '5/12');
  });
  test('missing positive or negative class has explicit undefined metrics', () {
    final n = parse(RankingCurvesStudy.noPositiveExample),
        p = parse(RankingCurvesStudy.noNegativeExample);
    expect(n.rocAuc, isNull);
    expect(n.rankAuc, isNull);
    expect(n.averagePrecision, isNull);
    expect(n.current.recall, isNull);
    expect(n.current.precision, isNull);
    expect(p.rocAuc, isNull);
    expect(p.rankAuc, isNull);
    expect(p.averagePrecision, SpanFraction.one);
    expect(p.current.fpr, isNull);
    expect(p.current.precision, SpanFraction.one);
  });
  test('all 80 rows and near-tied rational scores use exact ordering', () {
    final s = parse(
      'ROC PR: scores=[${List.generate(80, (i) => '$i/79').join(",")}]; actual=[${List.generate(80, (i) => i % 2).join(",")}]; at=80',
    );
    expect(s.points.length, 81);
    expect(s.rocAuc.toString(), '41/80');
    expect(s.current.tp, 40);
    expect(s.current.fp, 40);
    final t = parse(
      'ROC PR: scores=[500000000000/999999999999,1/2]; actual=[1,0]; at=1',
    );
    expect(t.points.length, 3);
    expect(t.rocAuc, SpanFraction.one);
    expect(t.averagePrecision, SpanFraction.one);
  });
  test(
    'invalid labels, bounds, count mismatch and threshold index rejected',
    () {
      final r = RankingCurvesStudy.tieExample;
      for (final bad in [
        r.replaceFirst('at=2', 'at=4'),
        r.replaceFirst('at=2', 'at=-1'),
        r.replaceFirst('9/10', '11/10'),
        r.replaceFirst('actual=[1,1,0,0]', 'actual=[1,0]'),
        r.replaceFirst('actual=[1,1,0,0]', 'actual=[1,2,0,0]'),
        'ROC PR: scores=[0]; actual=[0]; at=0',
      ]) {
        expect(() => parse(bad), throwsFormatException, reason: bad);
      }
    },
  );
  test(
    'canonical snapshot, report, recognized request and comparable curves',
    () {
      final s = parse(RankingCurvesStudy.tieExample), t = s.withSelection(0);
      final snap = ExperimentSnapshot.rankingCurves(
            source: s.request,
            study: t,
          ),
          restored = ExperimentSnapshot.decode(snap.encode());
      expect(restored.source, s.request);
      expect(restored.rankingCurves!.request, t.request);
      final map = jsonDecode(snap.encode()) as Map<String, dynamic>;
      map['rankingCurves'] = t.request + ' ';
      expect(
        () => ExperimentSnapshot.decode(jsonEncode(map)),
        throwsFormatException,
      );
      SavedFormulaPin pin(RankingCurvesStudy v) => SavedFormulaPin(
        id: 's',
        payload: ExperimentSnapshot.rankingCurves(
          source: s.request,
          study: v,
        ).encode(),
        createdAt: DateTime.utc(2026),
      );
      final report = StudyReport.fromPin(pin(t))!;
      expect(report.title, 'ROC and precision–recall');
      expect(report.evidence, contains('7/8'));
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
    'phone composer, sentinel selection, saved exact point and reopen',
    (t) async {
      t.view.physicalSize = const Size(360, 760);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final pins = <SavedFormulaPin>[];
      await t.pumpWidget(
        MaterialApp(
          home: VisualStudyLibraryScreen(
            noteTitle: 'Ranking',
            initialText: RankingCurvesStudy.tieExample,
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
      expect(find.byType(RankingCurvesScreen), findsOneWidget);
      await reveal(t, key('ranking-curves-auc'));
      expect(
        t.widget<SelectableText>(key('ranking-curves-auc')).data,
        contains('7/8'),
      );
      await enter(
        t,
        key('ranking-curves-input'),
        RankingCurvesStudy.allTieExample,
      );
      expect(
        t.widget<FilledButton>(key('save-experiment-study')).onPressed,
        isNull,
      );
      await tap(t, key('ranking-curves-calculate'));
      await reveal(t, key('ranking-curves-slider'));
      t.widget<Slider>(key('ranking-curves-slider')).onChanged!(0);
      await t.pumpAndSettle();
      await reveal(t, key('ranking-curves-rates'));
      expect(
        t.widget<SelectableText>(key('ranking-curves-rates')).data,
        contains('precision: undefined'),
      );
      await tap(t, key('save-experiment-study'));
      expect(pins.single.payload, contains('at=0'));
      await t.pageBack();
      await t.pumpAndSettle();
      await t.pageBack();
      await t.pumpAndSettle();
      await tap(t, find.text('ROC and precision–recall').last);
      await reveal(t, key('ranking-curves-selected'));
      expect(
        t.widget<SelectableText>(key('ranking-curves-selected')).data,
        contains('Above maximum'),
      );
      expect(t.takeException(), isNull);
    },
  );
}
