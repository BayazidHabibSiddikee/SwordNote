import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/dc_circuit_study.dart';
import 'package:swordnote/features/science_lab/formula_visualization_screen.dart';
import 'package:swordnote/features/science_lab/text_visualization_screen.dart';

void main() {
  testWidgets('review to circuit, graph probe, comparison and exact values', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(2)),
          child: child!,
        ),
        home: const TextVisualizationScreen(
          initialText: DcCircuitStudy.example,
        ),
      ),
    );
    final submit = find.byKey(const ValueKey('visualize-submit'));
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    final graph = find.byKey(const ValueKey('dc-graph'));
    expect(graph.hitTestable(), findsOneWidget);
    FormulaGraphPainter painter() =>
        tester.widget<CustomPaint>(graph).painter! as FormulaGraphPainter;
    final ymax = painter().plot.maxY;
    final g = tester.getRect(graph);
    final rect = FormulaGraphPainter.plotRect(g.size);
    await tester.tapAt(
      g.topLeft + Offset(rect.left + rect.width * .75, rect.center.dy),
    );
    await tester.pumpAndSettle();
    expect(painter().x, closeTo(9, 1e-8));
    expect(painter().result, closeTo(1, 1e-8));
    final parallel = find.byKey(const ValueKey('dc-parallel'));
    await tester.ensureVisible(parallel);
    await tester.pumpAndSettle();
    await tester.tap(parallel);
    await tester.pumpAndSettle();
    expect(painter().x, closeTo(9, 1e-8));
    expect(painter().result, closeTo(4.5, 1e-8));
    expect(painter().plot.maxY, ymax);
    final input = find.byKey(const ValueKey('dc-input-r1'));
    await tester.scrollUntilVisible(
      input,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.enterText(input, '0');
    final apply = find.text('Apply values');
    await tester.ensureVisible(apply);
    await tester.pumpAndSettle();
    await tester.tap(apply);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('dc-error')), findsOneWidget);
    await tester.ensureVisible(input);
    await tester.pumpAndSettle();
    await tester.enterText(input, '6');
    await tester.ensureVisible(apply);
    await tester.pumpAndSettle();
    await tester.tap(apply);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('dc-error')), findsNothing);
    final resistance = find.byKey(const ValueKey('dc-resistance'));
    await tester.scrollUntilVisible(
      resistance,
      -220,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      tester.widget<Text>(resistance).data,
      'Equivalent resistance: 3.0000 Ω',
    );
    expect(tester.takeException(), isNull);
  });
}
