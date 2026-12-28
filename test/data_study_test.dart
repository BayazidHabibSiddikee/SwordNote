import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/study/data_analysis/data_study.dart';
import 'package:swordnote/features/science_lab/recognized_candidates.dart';
import 'package:swordnote/features/science_lab/text_visualization_screen.dart';

void main() {
  test('Perfect fit and known non-perfect fit', () {
    final data = DataStudy.parse('Data: (1, 2), (2, 4), (3, 6)');
    expect(data.meanX, 2);
    expect(data.meanY, 4);
    expect(data.fit!.slope, 2);
    expect(data.fit!.intercept, 0);
    expect(data.fit!.rSquared, 1);
    final noisy = DataStudy.parse('Data: (1, 2), (2, 4), (3, 3)');
    expect(noisy.fit!.slope, closeTo(.5, 1e-12));
    expect(noisy.fit!.intercept, closeTo(2, 1e-12));
    expect(noisy.fit!.rSquared, closeTo(.25, 1e-12));
    expect(noisy.fit!.predict(3), closeTo(3.5, 1e-12));
  });

  test('Constant axes, duplicate observations and shifted fit', () {
    expect(DataStudy.parse('Data: (1, 2), (1, 3)').fit, isNull);
    final constant = DataStudy.parse('Data: (-1, 2), (1, 2), (1, 2)');
    expect(constant.points.length, 3);
    expect(constant.fit!.slope, 0);
    expect(constant.fit!.rSquared, isNull);
    final shifted = DataStudy.parse(
      'Data: (999999999, 1), (999999999.0000001, 3)',
    );
    expect(shifted.fit!.rSquared, closeTo(1, 1e-10));
    expect(shifted.fit!.predict(shifted.minX), closeTo(1, 1e-9));
    expect(shifted.fit!.predict(shifted.maxX), closeTo(3, 1e-9));
  });

  test('Strict grammar, bounded input and no partial or underflowed data', () {
    for (final bad in [
      'Data: (1, 2)',
      'Data: (1, 2), 3, 4',
      'Data: (1, 2), (3, 4),',
      'Data: (1, 2) (3, 4)',
      'Data: (NaN, 0), (3, 4)',
      'Data: (1e-999, 2), (3, 4)',
      'Data: (1e300, 2), (3, 4)',
      'Data: (1, 2), (3, 4) extra',
      'Data: ${List.filled(81, '(1, 2)').join(', ')}',
    ]) {
      expect(() => DataStudy.parse(bad), throwsFormatException, reason: bad);
    }
    expect(DataStudy.parse('Data: (-1e-2, +2.5), (.3, 0)').points.length, 2);
    expect(
      recognizedCandidates('Lab notes\n${DataStudy.example}').single.text,
      DataStudy.example,
    );
  });

  testWidgets('Recognized note routes to editable real scatter study', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      const MaterialApp(
        home: TextVisualizationScreen(
          initialText: 'Lab notes\nData: (1, 2), (2, 4), (3, 6)',
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('recognized-line-2')));
    await tester.pumpAndSettle();
    final submit = find.byKey(const ValueKey('visualize-submit'));
    await tester.ensureVisible(submit);
    await tester.pumpAndSettle();
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(find.text('Data analysis'), findsOneWidget);
    final pairs = find.byKey(const ValueKey('data-pairs'));
    await tester.enterText(pairs, 'Data: (1, 2), (2, 4), (3, 6)');
    tester.testTextInput.hide();
    await tester.pumpAndSettle();
    final scatter = find.byKey(const ValueKey('data-scatter'));
    await tester.scrollUntilVisible(
      scatter,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(tester.widget<CustomPaint>(scatter).painter, isNotNull);
    final slope = find.byKey(const ValueKey('data-slope'));
    await tester.scrollUntilVisible(
      slope,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Slope: 2'), findsOneWidget);
    expect(find.text('R²: 1'), findsOneWidget);
    await tester.scrollUntilVisible(
      pairs,
      -250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(pairs);
    await tester.pumpAndSettle();
    await tester.enterText(pairs, 'Data: (1, 2), (2, 8)');
    tester.testTextInput.hide();
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      slope,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Slope: 6'), findsOneWidget);
    await tester.scrollUntilVisible(
      pairs,
      -250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(pairs);
    await tester.pumpAndSettle();
    await tester.enterText(pairs, 'Data: (1, 2), invalid');
    tester.testTextInput.hide();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('data-scatter')), findsNothing);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('visualization-input')))
          .controller!
          .text,
      'Data: (1, 2), (2, 4), (3, 6)',
    );
    expect(tester.takeException(), isNull);
  });
}
