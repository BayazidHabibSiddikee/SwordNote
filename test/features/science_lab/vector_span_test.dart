import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/archive/domain/study_archive.dart';
import 'package:swordnote/features/science_lab/experiment_snapshot.dart';
import 'package:swordnote/features/science_lab/saved_study_comparison.dart';
import 'package:swordnote/features/science_lab/saved_study_index.dart';
import 'package:swordnote/features/science_lab/study_report.dart';
import 'package:swordnote/features/science_lab/text_visualization_screen.dart';
import 'package:swordnote/features/science_lab/vector_span_study.dart';
import 'package:swordnote/features/science_lab/vector_study.dart';
import 'package:swordnote/features/science_lab/visual_study_library_screen.dart';
import 'package:swordnote/features/science_lab/formula_snapshot.dart';

import '../integration/learning_workspace_test.dart' show openHost, makeNote;

Finder key(String s) => find.byKey(ValueKey(s));
Future<void> reveal(WidgetTester t, Finder f) async {
  if (f.evaluate().isEmpty) {
    final scroll = t
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position;
    scroll.jumpTo(0);
    await t.pumpAndSettle();
    for (var i = 0; i < 100 && f.evaluate().isEmpty; i++) {
      final next = math.min(scroll.pixels + 250, scroll.maxScrollExtent);
      if (next <= scroll.pixels) break;
      scroll.jumpTo(next);
      await t.pumpAndSettle();
    }
  }
  expect(f, findsOneWidget);
  await t.ensureVisible(f);
  await t.pumpAndSettle();
}

Future<void> tap(WidgetTester t, Finder f) async {
  await reveal(t, f);
  await t.tap(f);
  await t.pumpAndSettle();
}

Future<void> enter(WidgetTester t, Finder f, String value) async {
  await reveal(t, f);
  await t.enterText(f, value);
  FocusManager.instance.primaryFocus?.unfocus();
  t.testTextInput.hide();
  await t.pumpAndSettle();
}

double dot(List<double> a, List<double> b) =>
    List.generate(a.length, (i) => a[i] * b[i]).reduce((a, b) => a + b);

void main() {
  test('three-dimensional span: rank, independent generators, exact coefficients and orthonormal projection', () {
    final v = VectorSpanStudy.parse(VectorSpanStudy.example), a = v.analysis;
    expect(v.dimensions, 3);
    expect(a.rank, 2);
    expect(a.basisIndices, [0, 1]);
    expect(a.inSpan, isTrue);
    expect(a.solution!.map((q) => q.toString()), ['2', '3']);
    expect(v.combination, [2, 3, 5]);
    expect(v.combinationMatchesTarget, isTrue);
    final q = a.orthonormal!;
    expect(q, hasLength(2));
    expect(vectorNorm(q[0]), closeTo(1, 1e-12));
    expect(vectorNorm(q[1]), closeTo(1, 1e-12));
    expect(dot(q[0], q[1]), closeTo(0, 1e-12));
    expect(v.residualNorm, closeTo(0, 1e-12));
    for (var i = 0; i < 3; i++)
      expect(v.projection![i], closeTo(v.target.values[i], 1e-12));
  });

  test('dependent generators, outside target, zero span and non-consecutive pivots', () {
    final v = VectorSpanStudy.parse(VectorSpanStudy.dependentExample),
        a = v.analysis;
    expect(a.rank, 1);
    expect(a.basisIndices, [0]);
    expect(a.inSpan, isFalse);
    expect(a.solution, isNull);
    expect(a.dependencies[1]!.map((q) => q.toString()), ['2']);
    expect(a.dependencies[2]!.map((q) => q.toString()), ['0']);
    expect(v.projection![0], closeTo(1.4, 1e-12));
    expect(v.projection![1], closeTo(2.8, 1e-12));
    expect(v.residualNorm, closeTo(math.sqrt(.2), 1e-12));
    final z = VectorSpanStudy.parse('Span: [0,0]; [0,0] -> [0,0]');
    expect(z.analysis.rank, 0);
    expect(z.analysis.inSpan, isTrue);
    expect(z.analysis.orthonormal, isEmpty);
    expect(z.analysis.solution!.map((q) => q.toString()), ['0', '0']);
    expect(z.projection, [0, 0]);
    final p = VectorSpanStudy.parse(
      'Span: [0,0]; [0,1]; [1,0]; [1,1] -> [1,2]',
    );
    expect(p.analysis.rank, 2);
    expect(p.analysis.basisIndices, [1, 2]);
    expect(p.analysis.solution!.map((q) => q.toString()), ['0', '2', '1', '0']);
    expect(p.analysis.dependencies[3]!.map((q) => q.toString()), ['1', '1']);
    expect(p.analysis.steps.first, contains('exchanged rows'));
  });

  test('near dependence is not rounded into zero rank; exact decimal and fraction coefficient solutions', () {
    final s = VectorSpanStudy.parse(
      'Span: [1,1,0]; [1,1.000000000001,0] -> [0,1,0]',
    );
    expect(s.analysis.rank, 2);
    expect(s.analysis.inSpan, isTrue);
    expect(s.analysis.solution!.map((f) => f.toString()), [
      '-1000000000000',
      '1000000000000',
    ]);
    expect(
      s.analysis.orthonormal,
      isNull,
      reason: 'No numerically unsafe projection',
    );
    expect(s.projection, isNull);
    expect(s.residualNorm, isNull);
    final d = VectorSpanStudy.parse('Span: [0.1,0.2] -> [0.3,0.6]; c=[3]');
    expect(d.analysis.solution!.single.toString(), '3');
    expect(d.combinationMatchesTarget, isTrue);
    final f = VectorSpanStudy.parse('Span: [3,6] -> [1,2]');
    expect(f.analysis.solution!.single.toString(), '1/3');
    expect(f.combinationMatchesTarget, isFalse);
    for (final input in [
      'Span: [1,0]; [0,1,0] -> [1,1]',
      'Span: [1,0] -> [1,1]; c=[1,2]',
      'Span: [1,0]; [0,1]; [1,1]; [2,2]; [3,3] -> [1,1]',
      'Span: [1e-400,0] -> [0,0]',
      'Span: [1,0) -> [0,0]',
    ])
      expect(
        () => VectorSpanStudy.parse(input),
        throwsFormatException,
        reason: input,
      );
  });

  test('512-dimensional generators and exact saved span roundtrip, archive ownership and bounded report', () async {
    final aa = List<double>.generate(512, (i) => (i + 1) * .0012345678901234);
    final bb = List<double>.generate(
      512,
      (i) => i.isEven ? .1234567890123456 : -.1234567890123456,
    );
    final cc = List<double>.generate(
      512,
      (i) => i % 3 == 0 ? .2345678901234567 : -.2345678901234567,
    );
    final study = VectorSpanStudy(
      generators: [
        StudyVector.components(aa),
        StudyVector.components(bb),
        StudyVector.components(cc),
        StudyVector.components(aa),
      ],
      target: StudyVector.components(aa),
      coefficients: [1, 0, 0, 0],
    );
    expect(study.analysis.rank, 3);
    expect(study.analysis.inSpan, isTrue);
    expect(study.combinationMatchesTarget, isTrue);
    expect(study.analysis.solution!.map((q) => q.toString()), [
      '1',
      '0',
      '0',
      '0',
    ]);
    final snapshot = ExperimentSnapshot.vectorSpan(
      source: study.request,
      study: study,
    );
    expect(snapshot.encode().length, greaterThan(65536));
    final restored = ExperimentSnapshot.decode(snapshot.encode());
    expect(restored.vectorSpan!.generators.first.values, aa);
    expect(restored.vectorSpan!.analysis.rank, 3);
    expect(restored.encode(), snapshot.encode());
    final raw = jsonDecode(snapshot.encode()) as Map<String, dynamic>;
    for (final change in [
      {'rank': 2},
      {'vectors': 'Span: [1,0] -> [1,2]; c=[1,2]'},
      {'vectors': study.request + ' '},
      {'source': 'invalid'},
    ])
      expect(
        () => ExperimentSnapshot.decode(jsonEncode({...raw, ...change})),
        throwsFormatException,
      );
    final repo = await openHost();
    await repo.save(makeNote('span', 'Span practice', 'alice'));
    await repo.saveExperimentPin('span', 'alice', snapshot);
    expect(await repo.listFormulaPins('span', 'bob'), isEmpty);
    final archive = await repo.archive.capture('alice');
    await repo.archive.restore(StudyArchive.parse(archive.bytes), 'bob');
    final note = (await repo.listNotesForUser('bob')).single;
    final pin = (await repo.listFormulaPins(note.id, 'bob')).single;
    final entry = SavedStudyEntry.fromPin(pin);
    expect(entry.available, isTrue);
    expect(entry.experiment!.vectorSpan!.generators.first.values, aa);
    final report = StudyReport.fromPin(pin)!;
    expect(report.fitsSection, isTrue);
    expect(report.evidence, contains('rank: 3'));
    final other = SavedStudyEntry.fromPin(
      SavedFormulaPin(
        id: 'other',
        payload: pin.payload,
        createdAt: DateTime.utc(2026),
      ),
    );
    expect(SavedStudyComparison.compare(entry, other).comparable, isTrue);
  });

  testWidgets(
    'real notebook opens span, discards stale calculation, changes target, saves, reopens exact result',
    (t) async {
      t.view.physicalSize = const Size(360, 760);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final pins = <SavedFormulaPin>[];
      await t.pumpWidget(
        MaterialApp(
          home: VisualStudyLibraryScreen(
            noteTitle: 'Vector spaces',
            initialText: VectorSpanStudy.example,
            load: () async => List.of(pins),
            save: (_) async => throw StateError('wrong route'),
            saveExperiment: (p) async => pins.add(
              SavedFormulaPin(
                id: 'p${pins.length}',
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
      await reveal(t, key('span-rank'));
      expect(t.widget<Text>(key('span-rank')).data, contains('2 of 3'));
      await reveal(t, key('span-solution'));
      expect(
        t.widget<SelectableText>(key('span-solution')).data,
        contains('(2, 3)'),
      );
      await enter(t, key('span-target'), '2,3,6');
      await reveal(t, key('span-stale'));
      expect(key('span-rank'), findsNothing);
      await tap(t, key('span-analyze'));
      await reveal(t, key('span-membership'));
      expect(
        t.widget<SelectableText>(key('span-membership')).data,
        contains('outside'),
      );
      await tap(t, key('save-experiment-study'));
      expect(pins.single.experimentSnapshot!.vectorSpan!.target.values, [
        2,
        3,
        6,
      ]);
      await t.pageBack();
      await t.pumpAndSettle();
      expect(
        t.widget<TextField>(key('visualization-input')).controller!.text,
        VectorSpanStudy.example,
      );
      await t.pageBack();
      await t.pumpAndSettle();
      await tap(t, find.text('3D vector span and basis'));
      await reveal(t, key('span-membership'));
      expect(
        t.widget<SelectableText>(key('span-membership')).data,
        contains('outside'),
      );
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'higher-dimensional projection and full coordinate probe from a 310-dimensional vector pair',
    (t) async {
      t.view.physicalSize = const Size(390, 844);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final aa = List.generate(310, (i) => i + 1),
          bb = List.generate(310, (i) => i.isEven ? 1 : -1);
      final source = 'Vectors [${aa.join(",")}] dot [${bb.join(",")}]';
      await t.pumpWidget(
        MaterialApp(home: TextVisualizationScreen(initialText: source)),
      );
      await t.pumpAndSettle();
      await tap(t, key('visualize-submit'));
      await tap(t, key('open-vector-span'));
      await reveal(t, key('span-rank'));
      expect(t.widget<Text>(key('span-rank')).data, contains('2 of 310'));
      await reveal(t, key('span-component-plot'));
      expect(key('span-component-plot'), findsOneWidget);
      await enter(t, key('span-axis-x'), '310');
      await enter(t, key('span-axis-y'), '309');
      await reveal(t, key('span-diagram'));
      expect(key('span-diagram'), findsOneWidget);
      await enter(t, key('span-probe'), '310');
      await reveal(t, key('span-probe-result'));
      final txt = t.widget<SelectableText>(key('span-probe-result')).data!;
      expect(txt, contains('target=310 · combination=309'));
      await t.pageBack();
      await t.pumpAndSettle();
      await t.pageBack();
      await t.pumpAndSettle();
      final spanSource =
          'Span: [${aa.join(",")}]; [${bb.join(",")}] -> [${aa.join(",")}]; c=[1,0]';
      await enter(t, key('visualization-input'), spanSource);
      expect(
        t.widget<TextField>(key('visualization-input')).controller!.text,
        spanSource,
      );
      await tap(t, key('visualize-submit'));
      await reveal(t, key('span-rank'));
      expect(t.widget<Text>(key('span-rank')).data, contains('2 of 310'));
      expect(t.takeException(), isNull);
    },
  );
}
