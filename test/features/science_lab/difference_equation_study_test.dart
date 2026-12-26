import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/difference_equation_study.dart';
import 'package:swordnote/features/science_lab/difference_equation_screen.dart';
import 'package:swordnote/features/science_lab/experiment_snapshot.dart';
import 'package:swordnote/features/science_lab/formula_snapshot.dart';
import 'package:swordnote/features/science_lab/saved_study_index.dart';
import 'package:swordnote/features/science_lab/study_report.dart';
import 'package:swordnote/features/science_lab/saved_study_comparison.dart';
import 'package:swordnote/features/science_lab/recognized_candidates.dart';
import 'package:swordnote/features/science_lab/visual_study_library_screen.dart';

import 'vector_span_test.dart' show key, reveal, tap, enter;

void main() {
  test(
    'step response matches exact closed form and causal impulse convolution',
    () {
      final s = DifferenceEquationStudy.parse(
        DifferenceEquationStudy.stepExample,
      );
      expect(s.steps.take(3).map((p) => p.total.toString()), [
        '1',
        '3/2',
        '7/4',
      ]);
      expect(s.steps.take(3).map((p) => p.impulse.toString()), [
        '1',
        '1/2',
        '1/4',
      ]);
      expect(s.selected.zeroState.toString(), '7/4');
      expect(s.selected.zeroInput.isZero, isTrue);
      expect(s.initialTerm.isZero, isTrue);
      expect(s.denominator.coefficients.map((x) => x.toString()), [
        '-1/2',
        '1',
      ]);
    },
  );
  test('mixed response and exact initial polynomial', () {
    final s = DifferenceEquationStudy.parse(
      DifferenceEquationStudy.mixedExample,
    );
    expect(s.steps.map((p) => p.total.toString()).toSet(), {'2'});
    expect(s.selected.zeroInput.toString(), '1/4');
    expect(s.selected.zeroState.toString(), '7/4');
    expect(s.initialTerm.coefficients.single.toString(), '1');
    final t = DifferenceEquationStudy.parse(
      'Difference: a=[1,2]; b=[3]; history=[4,5]; input=impulse(1); n=3; index=0',
    );
    expect(t.initialTerm.coefficients.map((v) => v.toString()), ['8', '14']);
    expect(t.selected.total.toString(), '17');
    expect(t.steps[1].total.toString(), '25');
    expect(t.selected.zeroInput.toString(), '14');
    expect(t.selected.zeroState.toString(), '3');
  });
  test('zero-order finite convolution and exact unilateral coefficient identity', () {
    final f = DifferenceEquationStudy.parse(
      'Difference: a=[]; b=[1/2,1/2]; history=[]; input=[2,4,0]; n=5; index=1',
    );
    expect(f.steps.take(5).map((p) => p.total.toString()), [
      '1',
      '3',
      '2',
      '0',
      '0',
    ]);
    expect(f.initialTerm.isZero, isTrue);
    expect(f.characteristic, '1');
    final s = DifferenceEquationStudy.parse(
      'Difference: a=[1/2,-1/3,1/4]; b=[0,2/3,-1/2]; history=[1,2,-1]; input=[3,-1,1/2]; n=12; index=5',
    );
    for (final p in s.steps) {
      final k = p.k;
      var lhs = p.total;
      for (var j = 1; j <= s.a.length && j <= k; j++) {
        lhs = lhs - s.a[j - 1] * s.steps[k - j].total;
      }
      var rhs = s.initialTerm.degree >= k
          ? s.initialTerm.coefficients[s.initialTerm.degree - k]
          : s.a[0] - s.a[0];
      for (var j = 0; j < s.b.length && j <= k; j++) {
        rhs = rhs + s.b[j] * s.inputAt(k - j);
      }
      expect(lhs, rhs);
    }
  });
  test('delayed impulse with exact prehistory zero', () {
    final s = DifferenceEquationStudy.parse(
      DifferenceEquationStudy.delayExample,
    );
    expect(s.steps.take(4).map((p) => p.total.toString()), [
      '0',
      '1',
      '1/2',
      '1/4',
    ]);
    expect(s.inputAt(-1).isZero, isTrue);
    expect(s.numerator.coefficients.map((v) => v.toString()), ['1', '0']);
    expect(s.selected.impulse.toString(), '1/2');
  });
  test('second order repeated roots and fourth-order history indexing', () {
    final s = DifferenceEquationStudy.parse(
      DifferenceEquationStudy.secondExample,
    );
    expect(s.steps.take(4).map((v) => v.total.toString()), [
      '1',
      '1',
      '3/4',
      '1/2',
    ]);
    final q = DifferenceEquationStudy.parse(
      'Difference: a=[0,0,0,1]; b=[0]; history=[1,2,3,4]; input=step(9); n=8; index=4',
    );
    expect(q.steps.take(5).map((v) => v.total.toString()), [
      '4',
      '3',
      '2',
      '1',
      '4',
    ]);
    expect(q.steps.every((v) => v.zeroState.isZero), isTrue);
  });
  test(
    'cancellation preserves zero-input response and finite input zero padding',
    () {
      final s = DifferenceEquationStudy.parse(
        DifferenceEquationStudy.cancellationExample,
      );
      expect(s.canceled, isTrue);
      expect(s.selected.zeroState.isZero, isTrue);
      expect(s.selected.total.toString(), '8');
      expect(s.reducedA.degree, 0);
      expect(s.reducedB.degree, 0);
      final f = DifferenceEquationStudy.parse(
        DifferenceEquationStudy.finiteExample,
      );
      expect(f.steps.take(5).map((p) => p.total.toString()), [
        '1',
        '2',
        '-1',
        '0',
        '0',
      ]);
      expect(f.canceled, isTrue);
      expect(f.inputAt(3).isZero, isTrue);
    },
  );
  test(
    'invalid history, last zero, excessive input, malformed request and index',
    () {
      for (final r in [
        DifferenceEquationStudy.stepExample.replaceFirst(
          'history=[0]',
          'history=[0,1]',
        ),
        DifferenceEquationStudy.stepExample.replaceFirst('a=[1/2]', 'a=[0]'),
        DifferenceEquationStudy.stepExample.replaceFirst('n=8', 'n=41'),
        DifferenceEquationStudy.stepExample.replaceFirst('index=2', 'index=9'),
        DifferenceEquationStudy.stepExample.replaceFirst(
          'input=step(1)',
          'input=step(0/0)',
        ),
      ]) {
        expect(() => DifferenceEquationStudy.parse(r), throwsFormatException);
      }
    },
  );
  test(
    'saved canonical recurrence, exact report, recognition and comparison',
    () {
      final s = DifferenceEquationStudy.parse(
            DifferenceEquationStudy.mixedExample,
          ),
          edited = s.withIndex(5);
      final snapshot = ExperimentSnapshot.differenceEquation(
        source: s.request,
        study: edited,
      );
      final decoded = ExperimentSnapshot.decode(snapshot.encode());
      expect(decoded.source, s.request);
      expect(decoded.differenceEquation!.index, 5);
      final map = jsonDecode(snapshot.encode()) as Map<String, dynamic>;
      map['differenceEquation'] = edited.request + ' ';
      expect(
        () => ExperimentSnapshot.decode(jsonEncode(map)),
        throwsFormatException,
      );
      SavedFormulaPin pin(DifferenceEquationStudy v) => SavedFormulaPin(
        id: 'd',
        payload: ExperimentSnapshot.differenceEquation(
          source: s.request,
          study: v,
        ).encode(),
        createdAt: DateTime.utc(2026),
      );
      final report = StudyReport.fromPin(pin(edited))!;
      expect(report.title, 'Difference equations');
      expect(report.evidence, contains('zero-state'));
      expect(report.fitsSection, isTrue);
      expect(
        StudyMetricSet.fromEntry(SavedStudyEntry.fromPin(pin(s)))!.signature,
        isNot(
          StudyMetricSet.fromEntry(SavedStudyEntry.fromPin(pin(edited)))!
              .signature,
        ),
      );
      expect(
        recognizedCandidates('Lesson\n${s.request}').single.text,
        s.request,
      );
    },
  );
  testWidgets(
    'written recurrence edit and slider, canceled expression, save/reopen',
    (t) async {
      t.view.physicalSize = const Size(360, 760);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final pins = <SavedFormulaPin>[];
      await t.pumpWidget(
        MaterialApp(
          home: VisualStudyLibraryScreen(
            noteTitle: 'Difference equation study',
            initialText: DifferenceEquationStudy.stepExample,
            load: () async => List.of(pins),
            save: (_) async => throw StateError('wrong route'),
            saveExperiment: (p) async => pins.add(
              SavedFormulaPin(
                id: 'd',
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
      expect(find.byType(DifferenceEquationScreen), findsOneWidget);
      await enter(
        t,
        key('difference-input'),
        DifferenceEquationStudy.cancellationExample,
      );
      expect(
        t.widget<FilledButton>(key('save-experiment-study')).onPressed,
        isNull,
      );
      await tap(t, key('difference-calculate'));
      await reveal(t, key('difference-slider'));
      t.widget<Slider>(key('difference-slider')).onChanged!(3);
      await t.pumpAndSettle();
      await reveal(t, key('difference-total'));
      expect(
        t.widget<SelectableText>(key('difference-total')).data,
        contains('16'),
      );
      await tap(t, find.text('Zero-input').first);
      await reveal(t, key('difference-canceled'));
      expect(
        t.widget<SelectableText>(key('difference-canceled')).data,
        contains('Reduced zero-state'),
      );
      await tap(t, key('save-experiment-study'));
      expect(pins.single.payload, contains('index=3'));
      await t.pageBack();
      await t.pumpAndSettle();
      await t.pageBack();
      await t.pumpAndSettle();
      await tap(t, find.text('Difference equations').last);
      await reveal(t, key('difference-total'));
      expect(
        t.widget<SelectableText>(key('difference-total')).data,
        contains('16'),
      );
      expect(t.takeException(), isNull);
    },
  );
}
