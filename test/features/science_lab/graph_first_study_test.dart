import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/core/theme/theme.dart';
import 'package:swordnote/features/science_lab/text_visualization_screen.dart';

Finder section(String key) => find.byKey(ValueKey(key));

Future<void> openStudy(
  WidgetTester tester,
  String input, {
  Size size = const Size(390, 844),
  double textScale = 1,
  String submitKey = 'visualize-submit',
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.studentTheme(),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: TextVisualizationScreen(initialText: input),
    ),
  );
  expect(tester.takeException(), isNull, reason: 'input review layout');
  final submit = section(submitKey);
  await tester.ensureVisible(submit);
  await tester.tap(submit);
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull, reason: 'study result layout');
}

void expectOrder(WidgetTester tester, List<String> keys) {
  for (final key in keys) {
    expect(section(key), findsOneWidget);
  }
  for (var i = 1; i < keys.length; i++) {
    expect(
      tester.getTopLeft(section(keys[i])).dy,
      greaterThanOrEqualTo(tester.getBottomLeft(section(keys[i - 1])).dy),
      reason: '${keys[i]} must follow ${keys[i - 1]}',
    );
  }
}

void main() {
  testWidgets(
    'recognized physics opens graph, equation, explanation in order',
    (tester) async {
      await openStudy(tester, 'F = mg');
      expectOrder(tester, [
        'formula-graph-section',
        'formula-equation-section',
        'formula-explanation-section',
        'formula-tools-section',
      ]);
      expect(section('formula-graph-plot').hitTestable(), findsOneWidget);
      expect(
        tester.getSize(section('formula-graph-plot')).height,
        lessThanOrEqualTo(220),
      );
      expect(find.text('F = mg'), findsOneWidget);
      expect(tester.widget<Text>(section('formula-readout')).data, '49.05 N');
      expect(
        find.textContaining('Doubling mass at fixed gravity'),
        findsOneWidget,
      );
      expect(
        find.text('Schematic illustration; labels carry numerical values.'),
        findsNothing,
      );
      final input = section('formula-input-m');
      await tester.ensureVisible(input);
      await tester.enterText(input, '10');
      await tester.pumpAndSettle();
      expect(tester.widget<Text>(section('formula-readout')).data, '98.1 N');
      final backToGraph = section('formula-back-to-graph');
      await tester.ensureVisible(backToGraph);
      await tester.tap(backToGraph);
      await tester.pumpAndSettle();
      expect(section('formula-graph-plot').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('wide study figures keep the larger reading layout', (
    tester,
  ) async {
    await openStudy(tester, 'F = mg', size: const Size(900, 900));
    expect(
      tester.getSize(section('formula-graph-plot')).height,
      greaterThan(220),
    );
    expect(
      tester.getSize(section('formula-graph-plot')).height,
      lessThanOrEqualTo(300),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'explicit graph keeps undefined breaks and fits narrow large text',
    (tester) async {
      await openStudy(
        tester,
        'y = 1/x',
        size: const Size(320, 720),
        textScale: 2,
      );
      expectOrder(tester, [
        'formula-graph-section',
        'formula-equation-section',
        'formula-explanation-section',
        'formula-tools-section',
      ]);
      expect(
        find.textContaining(
          'Undefined, out-of-window, or discontinuous samples',
        ),
        findsOneWidget,
      );
      final input = section('formula-input-x');
      await tester.ensureVisible(input);
      await tester.enterText(input, '0');
      await tester.pumpAndSettle();
      expect(section('formula-readout'), findsNothing);
      expect(
        find.text('No valid result for the current input'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'implicit sine displays graph before original equation and explanation',
    (tester) async {
      await openStudy(tester, 'y=sin(xy)', size: const Size(360, 760));
      expectOrder(tester, [
        'implicit-graph-section',
        'implicit-equation-section',
        'implicit-explanation-section',
        'implicit-controls-section',
      ]);
      expect(section('implicit-equation-plot').hitTestable(), findsOneWidget);
      expect(find.text('y = sin(xy)'), findsOneWidget);
      expect(find.textContaining('more than one y value'), findsOneWidget);
      expect(find.textContaining('Interpreted residual:'), findsNothing);
      final zoom = find.text('±2');
      await tester.ensureVisible(zoom);
      await tester.tap(zoom);
      await tester.pumpAndSettle();
      expect(find.text('x and y · −2 to +2'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'written quadratic opens graph, original equation, then checked roots',
    (tester) async {
      await openStudy(tester, 'solve x²=4', submitKey: 'open-written-solver');
      expectOrder(tester, [
        'solve-graph-section',
        'solve-equation-section',
        'solve-explanation-section',
        'solve-probe-section',
      ]);
      expect(section('solve-graph-paint').hitTestable(), findsOneWidget);
      expect(section('solve-original-question'), findsOneWidget);
      expect(section('solve-root-0'), findsOneWidget);
      expect(section('solve-root-1'), findsOneWidget);
      expect(section('solve-coefficients'), findsNothing);
      final details = section('solve-coefficient-details');
      await tester.ensureVisible(details);
      await tester.pumpAndSettle();
      await tester.tap(details);
      await tester.pumpAndSettle();
      expect(section('solve-coefficients'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
