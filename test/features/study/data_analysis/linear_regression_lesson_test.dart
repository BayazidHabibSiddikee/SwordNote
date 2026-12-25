import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/text_visualization_screen.dart';
import 'package:swordnote/features/study/data_analysis/data_study.dart';
import 'package:swordnote/features/study/data_analysis/linear_regression_lesson.dart';

import '../../science_lab/chemical_composition_screen_test.dart' show reveal;

const source = 'Data: (0,1),(1,3),(2,5),(3,7)';
Finder key(String k) => find.byKey(ValueKey(k));
Future<void> tap(WidgetTester t, Finder f) async {
  await reveal(t, f);
  await t.tap(f);
  await t.pumpAndSettle();
}

void main() {
  test('actual gradient update matches independently calculated slope, intercept and loss', () {
    final data = DataStudy.parse(source);
    final m = LinearRegressionLesson(data: data, trainingCount: 3);
    expect(m.steps, 0);
    expect(m.trainingMse, closeTo(35 / 3, 1e-12));
    expect(m.holdoutMse, closeTo(49, 1e-12));
    expect(m.xCenter, 1);
    expect(m.xScale, closeTo(math.sqrt(2 / 3), 1e-12));
    expect(m.yScale, 5);
    m.train(1);
    // With eta=.1, standardized gradient produces slope .4, intercept .2.
    expect(m.slope, closeTo(.4, 1e-12));
    expect(m.intercept, closeTo(.2, 1e-12));
    expect(m.predict(3), closeTo(1.4, 1e-12));
    expect(m.holdoutMse, closeTo(31.36, 1e-10));
    expect(m.trainingMse, closeTo((.8 * .8 + 2.4 * 2.4 + 4 * 4) / 3, 1e-12));
    expect(m.lossHistory, hasLength(2));
    for (var j = 0; j < 20; j++) m.train(10);
    expect(m.steps, 200);
    expect(m.lossHistory, hasLength(201));
    expect(m.slope, closeTo(2, 1e-10));
    expect(m.intercept, closeTo(1, 1e-10));
    expect(m.holdoutMse, closeTo(0, 1e-15));
    final loss = m.lossHistory;
    for (var i = 1; i < loss.length; i++)
      expect(loss[i], lessThanOrEqualTo(loss[i - 1] + 1e-20));
    expect(data.points.last, (x: 3.0, y: 7.0));
  });

  test('held-out labels and features cannot affect normalization or weights; learning rate changes actual updates', () {
    final a = LinearRegressionLesson(
      data: DataStudy.parse(source),
      trainingCount: 3,
    );
    final b = LinearRegressionLesson(
      data: DataStudy.parse('Data: (0,1),(1,3),(2,5),(300,-700)'),
      trainingCount: 3,
    );
    a.train(10);
    b.train(10);
    expect(a.xCenter, b.xCenter);
    expect(a.xScale, b.xScale);
    expect(a.yScale, b.yScale);
    expect(a.weight, b.weight);
    expect(a.bias, b.bias);
    expect(a.lossHistory, b.lossHistory);
    expect(a.holdoutMse, isNot(b.holdoutMse));
    final fast = LinearRegressionLesson(
      data: DataStudy.parse(source),
      trainingCount: 3,
      learningRate: .25,
    );
    fast.train(1);
    expect(fast.slope, closeTo(1, 1e-12));
    expect(fast.intercept, closeTo(.5, 1e-12));
  });

  test('invalid train split, unsupported learning rate, constant x, and bounded training', () {
    for (final count in [0, 1, 4, 9]) {
      expect(
        () => LinearRegressionLesson(
          data: DataStudy.parse(source),
          trainingCount: count,
        ),
        throwsFormatException,
      );
    }
    expect(
      () => LinearRegressionLesson(
        data: DataStudy.parse(source),
        trainingCount: 3,
        learningRate: 1,
      ),
      throwsFormatException,
    );
    expect(
      () => LinearRegressionLesson(
        data: DataStudy.parse('Data: (1,1),(1,2),(2,3)'),
        trainingCount: 2,
      ),
      throwsFormatException,
    );
    final m = LinearRegressionLesson(
      data: DataStudy.parse('Data: (0,0),(1,0),(2,0),(3,1)'),
      trainingCount: 3,
    );
    expect(m.trainingMse, 0);
    expect(m.holdoutMse, 1);
    expect(() => m.train(26), throwsFormatException);
    m.train(25);
    expect(m.trainingMse, 0);
    expect(m.holdoutMse, 1);
    final extreme = LinearRegressionLesson(
      data: DataStudy.parse(
        'Data: (999999999,1e-9),(1000000000,2e-9),(-1000000000,1e9)',
      ),
      trainingCount: 2,
    );
    extreme.train(25);
    expect(extreme.trainingMse.isFinite, isTrue);
    expect(extreme.holdoutMse.isFinite, isTrue);
  });

  testWidgets(
    'actual written paired-data worksheet opens offline training, advances and resets without altering original data',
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
      await tap(t, key('open-ml-regression-lesson'));
      await reveal(t, key('ml-step'));
      expect(t.widget<Text>(key('ml-step')).data, contains('step 0'));
      await tap(t, key('ml-step-once'));
      await reveal(t, key('ml-prediction'));
      expect(t.widget<Text>(key('ml-prediction')).data, contains('0.4'));
      await reveal(t, key('ml-holdout-mse'));
      expect(t.widget<Text>(key('ml-holdout-mse')).data, contains('31.36'));
      await tap(t, key('ml-step-ten'));
      await reveal(t, key('ml-step'));
      expect(t.widget<Text>(key('ml-step')).data, contains('step 11'));
      await reveal(t, key('ml-loss-curve'));
      expect(key('ml-loss-curve'), findsOneWidget);
      await reveal(t, key('ml-row-3'));
      expect(
        t.widget<ListTile>(key('ml-row-3')).title.toString(),
        contains('Held-out'),
      );
      await tap(t, key('ml-reset'));
      await reveal(t, key('ml-step'));
      expect(t.widget<Text>(key('ml-step')).data, contains('step 0'));
      await t.pageBack();
      await t.pumpAndSettle();
      await reveal(t, key('data-pairs'));
      expect(t.widget<TextField>(key('data-pairs')).controller!.text, source);
      await t.pageBack();
      await t.pumpAndSettle();
      expect(
        t.widget<TextField>(key('visualization-input')).controller!.text,
        source,
      );
      expect(t.takeException(), isNull);
    },
  );
}
