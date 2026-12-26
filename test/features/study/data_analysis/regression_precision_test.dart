import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/text_visualization_screen.dart';
import 'package:swordnote/features/science_lab/experiment_snapshot.dart';
import 'package:swordnote/features/science_lab/formula_snapshot.dart';
import 'package:swordnote/features/science_lab/study_report.dart';
import 'package:swordnote/features/study/data_analysis/data_study.dart';
import 'package:swordnote/features/study/data_analysis/data_csv_import.dart';
import 'package:swordnote/features/study/data_analysis/data_number_format.dart';
import 'package:swordnote/features/study/data_analysis/linear_regression_lesson.dart';

import '../../science_lab/vector_span_test.dart' show reveal;

Finder key(String s) => find.byKey(ValueKey(s));
Future<void> tap(WidgetTester t, Finder f) async {
  await reveal(t, f);
  await t.tap(f);
  await t.pumpAndSettle();
}

void main() {
  const source = DataStudy.shiftedRegressionExample;
  test('large shifted coordinates preserve small differences, first step and exact reference', () {
    final d = DataStudy.parse(source),
        m = LinearRegressionLesson(data: d, trainingCount: 3);
    expect(m.xOrigin, 999999996);
    expect(m.xOffset, 1);
    expect(m.yOrigin, 999999990);
    expect(m.yScale, 4);
    expect(m.referenceFit.slope, 2);
    expect(m.referenceTrainingMse, 0);
    expect(m.referenceHoldoutMse, 0);
    expect(m.trainingMse, closeTo(20 / 3, 1e-12));
    expect(m.holdoutMse, 36);
    m.train(1);
    expect(m.slope, closeTo(.4, 1e-12));
    expect(m.predictRelative(d.points.last.x), closeTo(1.2, 1e-12));
    expect(m.residual(d.points.last), closeTo(4.8, 1e-12));
    expect(m.holdoutMse, closeTo(23.04, 1e-10));
    for (var i = 0; i < 20; i++) m.train(10);
    expect(m.trainingMse, lessThan(1e-15));
    expect(m.holdoutMse, lessThan(1e-15));
  });
  test('shifted reference, scaling and training do not leak held-out features or labels', () {
    final a = LinearRegressionLesson(
      data: DataStudy.parse(source),
      trainingCount: 3,
    );
    final b = LinearRegressionLesson(
      data: DataStudy.parse(
        source.replaceFirst('(999999999,999999996)', '(-999999999,-999999996)'),
      ),
      trainingCount: 3,
    );
    a.train(25);
    b.train(25);
    expect(a.yOrigin, b.yOrigin);
    expect(a.yScale, b.yScale);
    expect(a.xOrigin, b.xOrigin);
    expect(a.weight, b.weight);
    expect(a.bias, b.bias);
    expect(a.lossHistory, b.lossHistory);
    expect(a.referenceFit.slope, b.referenceFit.slope);
    expect(a.referenceTrainingMse, b.referenceTrainingMse);
    expect(b.holdoutMse, isNot(a.holdoutMse));
    expect(b.referenceHoldoutMse, isNot(a.referenceHoldoutMse));
  });
  test('near-ULP coordinates display distinctly; collapsed input is rejected in pairs and CSV', () {
    final s = DataStudy.parse(
      'Data: (999999999.9999998,1),(999999999.9999999,2),(1000000000,3)',
    );
    expect(s.points.map((p) => dataCoordinate(p.x)).toSet().length, 3);
    expect(s.fit, isNotNull);
    for (final bad in [
      'Data: (999999999.99999999,1),(1000000000,2)',
      'Data: (1,999999999.99999999),(2,1000000000)',
    ]) {
      expect(() => DataStudy.parse(bad), throwsFormatException);
    }
    expect(
      () => DataCsvImport.parse(
        '999999999.99999999,1\n1000000000,2',
        hasHeader: false,
      ),
      throwsFormatException,
    );
    expect(
      () => DataCsvImport.parse(
        '1,999999999.99999999\n2,1000000000',
        hasHeader: false,
      ),
      throwsFormatException,
    );
    final equivalent = DataStudy.parse('Data: (1,2),(1.0,2e0),(10e-1,2.00)');
    expect(equivalent.points.length, 3);
    expect(equivalent.fit, isNull);
    final csv = DataCsvImport.parse(
      '1,2\n1.0,2e0\n10e-1,2.00',
      hasHeader: false,
    );
    expect(csv.study.points, equivalent.points);
  });
  test('held-out MSE retains centered errors even when displayed absolute prediction rounds', () {
    final d = DataStudy.parse(
      'Data: (0,999999999.9999998),(1,999999999.9999999),(2,1000000000)',
    );
    final m = LinearRegressionLesson(
      data: d,
      trainingCount: 2,
      learningRate: .45,
    );
    m.train(1);
    final p = d.points.last;
    expect(m.residual(p), isNot(0));
    expect(m.holdoutMse, closeTo(m.residual(p) * m.residual(p), 1e-27));
    expect(
      m.predict(p.x),
      p.y,
    ); // rounded absolute values can match while centered residual remains
  });
  test('saved data report keeps original source and centered fit', () {
    final snap = ExperimentSnapshot.data(
      source: source,
      pairs: source,
      xLabel: 'x',
      yLabel: 'y',
      showFit: true,
    );
    final restored = ExperimentSnapshot.decode(snap.encode());
    expect(restored.pairs, source);
    final report = StudyReport.fromPin(
      SavedFormulaPin(
        id: 's',
        payload: restored.encode(),
        createdAt: DateTime.utc(2026),
      ),
    )!;
    expect(report.evidence, contains('999999996'));
    expect(report.evidence, contains('Centered fit:'));
    expect(report.fitsSection, isTrue);
  });
  testWidgets(
    'phone displays distinct source coordinates, centered formula, model plot and training-only reference',
    (t) async {
      t.view.physicalSize = const Size(360, 760);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(
        MaterialApp(
          builder: (c, child) => MediaQuery(
            data: MediaQuery.of(c)
                .copyWith(textScaler: TextScaler.linear(1.25)),
            child: child!,
          ),
          home: const TextVisualizationScreen(initialText: source),
        ),
      );
      await t.pumpAndSettle();
      await tap(t, key('visualize-submit'));
      await reveal(t, key('data-plot-origin'));
      expect(
        t.widget<Text>(key('data-plot-origin')).data,
        contains('999999996'),
      );
      await reveal(t, key('data-centered-fit'));
      expect(
        t.widget<Text>(key('data-centered-fit')).data,
        contains('999999990'),
      );
      await tap(t, key('open-ml-regression-lesson'));
      await tap(t, key('ml-step-once'));
      await reveal(t, key('ml-centered-x'));
      expect(t.widget<Text>(key('ml-centered-x')).data, contains('999999996'));
      await reveal(t, key('ml-holdout-mse'));
      expect(t.widget<Text>(key('ml-holdout-mse')).data, contains('23.04'));
      await reveal(t, key('ml-reference-holdout'));
      expect(
        t.widget<Text>(key('ml-reference-holdout')).data,
        contains('MSE: 0'),
      );
      await reveal(t, key('ml-prediction-plot'));
      expect(key('ml-prediction-plot'), findsOneWidget);
      for (var i = 0; i < 4; i++) {
        await reveal(t, key('ml-row-$i'));
        expect(
          (t.widget<ListTile>(key('ml-row-$i')).title as Text).data,
          contains('x=${999999996 + i}'),
        );
      }
      await t.pageBack();
      await t.pumpAndSettle();
      await reveal(t, key('data-pairs'));
      expect(t.widget<TextField>(key('data-pairs')).controller!.text, source);
      expect(t.takeException(), isNull);
    },
  );
}
