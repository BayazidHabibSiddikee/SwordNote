import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/archive/domain/study_archive.dart';
import 'package:swordnote/features/science_lab/formula_snapshot.dart';
import 'package:swordnote/features/science_lab/saved_study_comparison.dart';
import 'package:swordnote/features/science_lab/saved_study_index.dart';
import 'package:swordnote/features/science_lab/study_report.dart';
import 'package:swordnote/features/science_lab/text_visualization_screen.dart';
import 'package:swordnote/features/science_lab/vector_snapshot.dart';
import 'package:swordnote/features/science_lab/vector_study.dart';

import '../integration/learning_workspace_test.dart' show openHost, makeNote;

const spatial = 'Vectors (1,2,3) cross (4,-1,2)';
const feature = 'Vectors [1,2,3,4,5,6] dot [6,5,4,3,2,1]';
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
  test(
    '2D and 3D exact reference operations, projection, rejection and cosine',
    () {
      final v = VectorStudy.parse('$spatial; k=-2');
      expect(v.dimensions, 3);
      expect(v.operation, VectorOperation.cross);
      expect(v.sum, [5, 1, 5]);
      expect(v.difference, [-3, 3, 1]);
      expect(v.scaledA, [-2, -4, -6]);
      expect(v.linePoint, [-7, 4, -1]);
      expect(v.dot, 8);
      expect(v.cross, [7, 10, -9]);
      expect(dot(v.cross!, v.a.values), 0);
      expect(dot(v.cross!, v.b.values), 0);
      expect(vectorNorm(v.cross!), closeTo(math.sqrt(230), 1e-12));
      expect(v.a.magnitude, closeTo(math.sqrt(14), 1e-12));
      expect(v.b.magnitude, closeTo(math.sqrt(21), 1e-12));
      expect(vectorNorm(v.unitA!), closeTo(1, 1e-12));
      expect(v.cosineSimilarity, closeTo(8 / math.sqrt(294), 1e-12));
      expect(
        v.angleBetweenDegrees,
        closeTo(math.atan2(math.sqrt(230), 8) * 180 / math.pi, 1e-12),
      );
      expect(v.projection![0], closeTo(32 / 21, 1e-12));
      expect(v.projection![1], closeTo(-8 / 21, 1e-12));
      expect(v.projection![2], closeTo(16 / 21, 1e-12));
      expect(dot(v.rejection!, v.b.values), closeTo(0, 1e-12));
      expect(v.scalarProjection, closeTo(8 / math.sqrt(21), 1e-12));
      expect(v.a.directionDegrees, isNull);
      final w = VectorStudy.parse('Vectors (3,4) - (-1,2); k=2.5');
      expect(w.difference, [4, 2]);
      expect(w.scaledA, [7.5, 10]);
      expect(w.angleBetweenDegrees, closeTo(63.434948823, 1e-8));
      expect(
        VectorStudy.parse('Vectors (0,0) project (0,0)').projection,
        isNull,
      );
      expect(
        VectorStudy.parse('Vectors (0,0) dot (2,3)').cosineSimilarity,
        isNull,
      );
      expect(VectorStudy.parse('Vectors (0,0) project (2,3)').projection, [
        0,
        0,
      ]);
    },
  );
  test('high-dimensional ML vectors use all coordinates; near-parallel, orthogonal and opposite cases', () {
    final v = VectorStudy.parse(feature);
    expect(v.dot, 56);
    expect(v.cosineSimilarity, closeTo(56 / 91, 1e-12));
    expect(v.distance, closeTo(math.sqrt(70), 1e-12));
    expect(v.cross, isNull);
    expect(v.crossZ, isNull);
    final line = VectorStudy.parse('Vectors [1,2,3,4] line [4,3,2,1]; k=2');
    expect(line.linePoint, [9, 8, 7, 6]);
    expect(dot(v.rejection!, v.b.values), closeTo(0, 1e-11));
    final a = List<double>.filled(512, 1);
    final b = List<double>.generate(512, (i) => i.isEven ? 1 : -1);
    final full = VectorStudy(
      StudyVector.components(a),
      StudyVector.components(b),
    );
    expect(full.dot, 0);
    expect(full.a.magnitude, closeTo(math.sqrt(512), 1e-12));
    expect(full.angleBetweenDegrees, closeTo(90, 1e-12));
    expect(full.projection, List<double>.filled(512, 0));
    final small = VectorStudy.parse('Vectors (1,0,0,0) angle (1,1e-9,0,0)');
    expect(small.angleBetweenDegrees, closeTo(1e-9 * 180 / math.pi, 1e-14));
    final opposite = VectorStudy.parse('Vectors (1,2,3,4) angle (-1,-2,-3,-4)');
    expect(opposite.angleBetweenDegrees, closeTo(180, 1e-12));
    for (final invalid in [
      'Vectors (1,2,3,4) cross (4,3,2,1)',
      'Vectors [1,2) + (2,3]',
      'Vectors (1,2,3,4) dot (1,2,3)',
      'Vectors (1,2) + (3,4); k=1e-400',
      'Vectors (1,2) + (3,4); k=1000001',
      'Vectors (${List.filled(513, 1).join(",")}) dot (${List.filled(513, 1).join(",")})',
    ])
      expect(
        () => VectorStudy.parse(invalid),
        throwsFormatException,
        reason: invalid,
      );
  });
  test('large parameter-vector snapshot roundtrip, malformed v2 rejection, real SQLite archive and comparison', () async {
    final coords = List.generate(512, (i) => (i + 1) * .0012345678901234);
    final other = List.generate(512, (i) => (i.isEven ? 1 : -1) * coords[i]);
    final source =
        'Vectors [${coords.join(",")}] dot [${other.join(",")}]; k=-2';
    expect(source.length, greaterThan(512));
    final snap = VectorSnapshot.capture(
      source: source,
      model: VectorStudy.parse(source),
    );
    expect(snap.model.dimensions, 512);
    expect(snap.encode().length, greaterThan(12000));
    final decoded = VectorSnapshot.decode(snap.encode());
    expect(decoded.model.a.values, coords);
    expect(decoded.model.b.values, other);
    expect(decoded.model.scalar, -2);
    expect(decoded.encode(), snap.encode());
    final raw = jsonDecode(snap.encode()) as Map<String, dynamic>;
    for (final patch in [
      {'dimension': 513},
      {'dimension': 511},
      {'operation': 'cross'},
      {'scalar': '1e-400'},
      {
        'components': [1, 2, 3, 4],
      },
      {'output': 'forged'},
    ])
      expect(
        () => VectorSnapshot.decode(jsonEncode({...raw, ...patch})),
        throwsFormatException,
      );
    final repo = await openHost();
    await repo.save(makeNote('vectors', 'Feature vectors', 'alice'));
    await repo.saveVectorPin('vectors', 'alice', snap);
    expect(await repo.listFormulaPins('vectors', 'bob'), isEmpty);
    final archive = await repo.archive.capture('alice');
    await repo.archive.restore(StudyArchive.parse(archive.bytes), 'bob');
    final n = (await repo.listNotesForUser('bob')).single;
    final pin = (await repo.listFormulaPins(n.id, 'bob')).single;
    final e = SavedStudyEntry.fromPin(pin);
    expect(e.vector!.encode(), snap.encode());
    expect(e.title, '512D vector study');
    final report = StudyReport.fromPin(pin)!;
    expect(report.fitsSection, isTrue);
    expect(report.evidence, contains('All numerical metrics'));
    final otherEntry = SavedStudyEntry.fromPin(
      SavedFormulaPin(
        id: 'different-vector',
        payload: pin.payload,
        createdAt: DateTime.utc(2026),
      ),
    );
    final c = SavedStudyComparison.compare(e, otherEntry);
    expect(c.comparable, isTrue);
    expect(c.rows.length, lessThan(20));
    expect(c.explanation, contains('all coordinates'));
    final spatialPin = SavedFormulaPin(
      id: 'r',
      payload: VectorSnapshot.capture(
        source: spatial,
        model: VectorStudy.parse(spatial),
      ).encode(),
      createdAt: DateTime.utc(2026),
    );
    expect(
      SavedStudyComparison.compare(
        e,
        SavedStudyEntry.fromPin(spatialPin),
      ).comparable,
      isFalse,
    );
  });
  testWidgets(
    'actual 3D composer, cross figure, axis view and save/reopen edited vector',
    (t) async {
      t.view.physicalSize = const Size(360, 760);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      VectorSnapshot? saved;
      await t.pumpWidget(
        MaterialApp(
          home: TextVisualizationScreen(
            initialText: spatial,
            onSaveVector: (s) async {
              saved = s;
            },
          ),
        ),
      );
      await t.pumpAndSettle();
      await tap(t, key('visualize-submit'));
      await reveal(t, key('vector-cross'));
      expect(t.widget<SelectableText>(key('vector-cross')).data, '(7, 10, -9)');
      await reveal(t, key('vector-diagram'));
      expect(key('vector-diagram'), findsOneWidget);
      await tap(t, key('vector-isometric'));
      await enter(t, key('vector-axis-x'), '3');
      await enter(t, key('vector-axis-y'), '2');
      await reveal(t, key('vector-diagram'));
      expect(key('vector-diagram'), findsOneWidget);
      await enter(t, key('vector-scalar'), '-2');
      await reveal(t, key('vector-scaled'));
      expect(
        t.widget<SelectableText>(key('vector-scaled')).data,
        '(-2, -4, -6)',
      );
      await tap(t, key('save-vector-study'));
      expect(saved!.model.scalar, -2);
      expect(saved!.model.dimensions, 3);
      expect(VectorSnapshot.decode(saved!.encode()).model.cross, [7, 10, -9]);
      await t.pageBack();
      await t.pumpAndSettle();
      expect(
        t.widget<TextField>(key('visualization-input')).controller!.text,
        spatial,
      );
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    '310-component ML vector paste is not truncated; plot all coordinates, select high axes and inspect a component',
    (t) async {
      t.view.physicalSize = const Size(390, 844);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final a = List.generate(310, (i) => i + 1),
          b = List.generate(310, (i) => i.isEven ? 1 : -1);
      final written = 'Vectors [${a.join(",")}] dot [${b.join(",")}]';
      VectorSnapshot? saved;
      await t.pumpWidget(
        MaterialApp(
          builder: (c, child) => MediaQuery(
            data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(1.2)),
            child: child!,
          ),
          home: TextVisualizationScreen(
            initialText: '',
            onSaveVector: (s) async {
              saved = s;
            },
          ),
        ),
      );
      await t.pumpAndSettle();
      await enter(t, key('visualization-input'), written);
      expect(
        t.widget<TextField>(key('visualization-input')).controller!.text,
        written,
      );
      await tap(t, key('visualize-submit'));
      expect(find.text('Vector study'), findsOneWidget);
      await reveal(t, key('vector-component-plot'));
      expect(key('vector-component-plot'), findsOneWidget);
      await enter(t, key('vector-axis-x'), '310');
      await enter(t, key('vector-axis-y'), '309');
      await reveal(t, key('vector-diagram'));
      expect(key('vector-diagram'), findsOneWidget);
      await enter(t, key('vector-axis-y'), '310');
      await reveal(t, key('vector-projection-invalid'));
      expect(key('vector-projection-invalid'), findsOneWidget);
      await enter(t, key('vector-axis-y'), '309');
      await enter(t, key('vector-probe-index'), '310');
      await reveal(t, key('vector-probe-result'));
      expect(
        t.widget<SelectableText>(key('vector-probe-result')).data,
        contains('A=310 · B=-1 · A+B=309'),
      );
      await reveal(t, key('vector-cross'));
      expect(
        t.widget<SelectableText>(key('vector-cross')).data,
        contains('Not supported'),
      );
      await tap(t, key('save-vector-study'));
      expect(saved!.model.dimensions, 310);
      expect(saved!.model.a.values.last, 310);
      expect(t.takeException(), isNull);
    },
  );
}
