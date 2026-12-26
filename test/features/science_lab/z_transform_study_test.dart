import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/z_transform_study.dart';
import 'package:swordnote/features/science_lab/z_transform_screen.dart';
import 'package:swordnote/features/science_lab/experiment_snapshot.dart';
import 'package:swordnote/features/science_lab/formula_snapshot.dart';
import 'package:swordnote/features/science_lab/saved_study_index.dart';
import 'package:swordnote/features/science_lab/study_report.dart';
import 'package:swordnote/features/science_lab/saved_study_comparison.dart';
import 'package:swordnote/features/science_lab/recognized_candidates.dart';
import 'package:swordnote/features/science_lab/visual_study_library_screen.dart';

import 'vector_span_test.dart' show key, reveal, tap, enter;

void main() {
  test('finite Laurent polynomial exact signed indices and omitted contribution', () {
    final s = ZTransformStudy.parse(ZTransformStudy.finiteExample);
    expect(s.selected.toString(), '2');
    expect(exactComplexText(s.probeValue), '11/2');
    expect(exactComplexText(s.partial), '11/2');
    expect(exactComplexText(s.omitted), '0');
    expect(s.roc, ZRocKind.punctured);
    expect(s.unitCircleIncluded, isTrue);
    final truncated = ZTransformStudy.parse(
      'Z transform: samples=[1,2,3]; start=-1; from=0; to=1; z=(2,0); index=0',
    );
    expect(exactComplexText(truncated.partial), '7/2');
    expect(exactComplexText(truncated.omitted), '2');
  });
  test('same rational transform, different bilateral sequences and ROC', () {
    final r = ZTransformStudy.parse(ZTransformStudy.rightExample),
        l = ZTransformStudy.parse(ZTransformStudy.leftExample);
    expect(r.formula, l.formula);
    expect(r.roc, ZRocKind.exterior);
    expect(l.roc, ZRocKind.interior);
    expect(r.selected.toString(), '1/8');
    expect(l.selected.toString(), '-4');
    expect(exactComplexText(r.probeValue), '4/3');
    expect(exactComplexText(l.probeValue), '-1');
    expect(exactComplexText(r.omitted), '1/3145728');
    expect(exactComplexText(l.omitted), '-1/256');
    expect(r.unitCircleIncluded, isTrue);
    expect(l.unitCircleIncluded, isFalse);
  });
  test('outside and exact complex boundary with finite partial sums', () {
    final s = ZTransformStudy.parse(ZTransformStudy.outsideExample);
    expect(s.inRoc, isFalse);
    expect(s.probeValue, isNull);
    expect(s.partial, isNotNull);
    expect(s.omitted, isNull);
    final boundary = ZTransformStudy.parse(
      ZTransformStudy.rightExample.replaceFirst('z=(2,0)', 'z=(3/10,2/5)'),
    );
    expect(boundary.onBoundary, isTrue);
    expect(boundary.inRoc, isFalse);
    expect(boundary.probeValue, isNull);
  });
  test('step and growing left sequence distinguish unit-circle inclusion', () {
    final step = ZTransformStudy.parse(
      ZTransformStudy.rightExample
          .replaceFirst('a=1/2', 'a=1')
          .replaceFirst('z=(2,0)', 'z=(1,0)'),
    );
    expect(step.unitCircleIncluded, isFalse);
    expect(step.onBoundary, isTrue);
    expect(step.probeValue, isNull);
    final left = ZTransformStudy.parse(
      ZTransformStudy.leftExample
          .replaceFirst('a=1/2', 'a=2')
          .replaceFirst('z=(1/4,0)', 'z=(1,0)'),
    );
    expect(left.unitCircleIncluded, isTrue);
    expect(exactComplexText(left.probeValue), '-1');
    final finite = ZTransformStudy.parse(
      'Z transform: samples=[0,0,0]; start=2; from=-2; to=5; z=(0,0); index=3',
    );
    expect(finite.roc, ZRocKind.whole);
    expect(exactComplexText(finite.probeValue), '0');
  });
  test('complex exact probe and alternating stems', () {
    final s = ZTransformStudy.parse(ZTransformStudy.complexExample);
    expect(s.selected.toString(), '-1/8');
    expect(exactComplexText(s.probeValue), '4/5 + 2/5i');
    expect(s.inRoc, isTrue);
    expect(s.unitCircleIncluded, isTrue);
  });
  test('correct origin inclusion for shift and finite support', () {
    final s = ZTransformStudy.parse(ZTransformStudy.delayExample);
    expect(s.roc, ZRocKind.puncturedInterior);
    expect(s.probeValue, isNull);
    expect(s.partial, isNull);
    final q = ZTransformStudy.parse(
      ZTransformStudy.delayExample.replaceFirst('shift=2', 'shift=1'),
    );
    expect(q.roc, ZRocKind.interior);
    expect(exactComplexText(q.probeValue), '1/2');
    final left = ZTransformStudy.parse(
      ZTransformStudy.leftExample.replaceFirst('z=(1/4,0)', 'z=(0,0)'),
    );
    expect(exactComplexText(left.probeValue), '0');
    final finite = ZTransformStudy.parse(
      'Z transform: samples=[1,2,0]; start=-1; from=-3; to=3; z=(0,0); index=0',
    );
    expect(finite.roc, ZRocKind.whole);
    expect(exactComplexText(finite.probeValue), '2');
    final impulse = ZTransformStudy.parse(
      ZTransformStudy.rightExample.replaceFirst('a=1/2', 'a=0'),
    );
    expect(impulse.finiteSupport, isTrue);
    expect(impulse.sampleAt(0).toString(), '1');
    expect(impulse.sampleAt(1).toString(), '0');
    final zero = ZTransformStudy.parse(
      ZTransformStudy.rightExample
          .replaceFirst('amp=1', 'amp=0')
          .replaceFirst('z=(2,0)', 'z=(0,0)'),
    );
    expect(zero.roc, ZRocKind.whole);
    expect(exactComplexText(zero.probeValue), '0');
  });
  test('shifted right series and unsupported input limits', () {
    final s = ZTransformStudy.parse(
      ZTransformStudy.rightExample.replaceFirst('shift=0', 'shift=2'),
    );
    expect(exactComplexText(s.probeValue), '1/3');
    expect(s.sampleAt(1).toString(), '0');
    expect(s.sampleAt(2).toString(), '1');
    for (final r in [
      ZTransformStudy.leftExample.replaceFirst('a=1/2', 'a=0'),
      ZTransformStudy.rightExample.replaceFirst('from=-4', 'from=-25'),
      ZTransformStudy.rightExample.replaceFirst('index=3', 'index=11'),
      ZTransformStudy.finiteExample.replaceFirst('start=-1', 'start=100'),
    ]) {
      expect(() => ZTransformStudy.parse(r), throwsFormatException);
    }
  });
  test('snapshot, comparison, report and exact recognition', () {
    final s = ZTransformStudy.parse(ZTransformStudy.rightExample),
        edited = s.withIndex(5);
    final snapshot = ExperimentSnapshot.zTransform(
      source: s.request,
      study: edited,
    );
    final restored = ExperimentSnapshot.decode(snapshot.encode());
    expect(restored.source, s.request);
    expect(restored.zTransform!.index, 5);
    final map = jsonDecode(snapshot.encode()) as Map<String, dynamic>;
    map['zTransform'] = edited.request + ' ';
    expect(
      () => ExperimentSnapshot.decode(jsonEncode(map)),
      throwsFormatException,
    );
    SavedFormulaPin pin(ZTransformStudy v) => SavedFormulaPin(
      id: 'z',
      payload: ExperimentSnapshot.zTransform(
        source: s.request,
        study: v,
      ).encode(),
      createdAt: DateTime.utc(2026),
    );
    final report = StudyReport.fromPin(pin(edited))!;
    expect(report.title, 'Z-transform');
    expect(report.evidence, contains('ROC: |z| > 1/2'));
    expect(report.fitsSection, isTrue);
    expect(
      StudyMetricSet.fromEntry(SavedStudyEntry.fromPin(pin(s)))!.signature,
      isNot(
        StudyMetricSet.fromEntry(SavedStudyEntry.fromPin(pin(edited)))!
            .signature,
      ),
    );
    expect(recognizedCandidates('Lesson\n${s.request}').single.text, s.request);
  });
  testWidgets('written entry, edit ROC, slider and save/reopen', (t) async {
    t.view.physicalSize = const Size(360, 760);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final pins = <SavedFormulaPin>[];
    await t.pumpWidget(
      MaterialApp(
        home: VisualStudyLibraryScreen(
          noteTitle: 'Z-transform study',
          initialText: ZTransformStudy.rightExample,
          load: () async => List.of(pins),
          save: (_) async => throw StateError('wrong route'),
          saveExperiment: (p) async => pins.add(
            SavedFormulaPin(
              id: 'z',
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
    expect(find.byType(ZTransformScreen), findsOneWidget);
    await enter(t, key('z-transform-input'), ZTransformStudy.leftExample);
    expect(
      t.widget<FilledButton>(key('save-experiment-study')).onPressed,
      isNull,
    );
    await tap(t, key('z-transform-calculate'));
    await reveal(t, key('z-transform-slider'));
    t.widget<Slider>(key('z-transform-slider')).onChanged!(-3);
    await t.pumpAndSettle();
    await reveal(t, key('z-transform-selected'));
    expect(
      t.widget<SelectableText>(key('z-transform-selected')).data,
      contains('-8'),
    );
    await tap(t, key('save-experiment-study'));
    expect(pins.single.payload, contains('index=-3'));
    await t.pageBack();
    await t.pumpAndSettle();
    await t.pageBack();
    await t.pumpAndSettle();
    await tap(t, find.text('Z-transform').last);
    await reveal(t, key('z-transform-value'));
    expect(
      t.widget<SelectableText>(key('z-transform-value')).data,
      contains('X(z) = -1'),
    );
    expect(t.takeException(), isNull);
  });
}
