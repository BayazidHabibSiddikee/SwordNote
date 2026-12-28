import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/canvas/presentation/smart_visual_card.dart';
import 'package:swordnote/features/science_lab/formula_engine.dart';
import 'package:swordnote/features/science_lab/formula_snapshot.dart';
import 'package:swordnote/features/science_lab/formula_visualization_screen.dart';
import 'package:swordnote/features/science_lab/text_visualization_screen.dart';

void main() {
  testWidgets('narrow large-text preview keeps graph first and domain breaks', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    FormulaSnapshot? saved;
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(2)),
          child: child!,
        ),
        home: Scaffold(
          body: Column(
            children: [
              const Expanded(child: Text('Writing area')),
              SizedBox(
                height: 270,
                child: SmartVisualCard(
                  source: 'y=1/x',
                  model: FormulaParser().parse('y=1/x').model!,
                  onClose: () {},
                  onExplore: (value) => saved = value,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    final graph = find.byKey(const ValueKey('smart-visual-graph'));
    final equation = find.byKey(const ValueKey('smart-visual-equation'));
    final explanation = find.byKey(const ValueKey('smart-visual-explanation'));
    expect(graph.hitTestable(), findsOneWidget);
    expect(
      tester.getTopLeft(equation).dy,
      greaterThan(tester.getTopLeft(graph).dy),
    );
    expect(
      tester.getTopLeft(explanation).dy,
      greaterThan(tester.getTopLeft(equation).dy),
    );
    final painter =
        tester.widget<CustomPaint>(graph).painter! as FormulaGraphPainter;
    expect(painter.plot.hasGaps, isTrue);
    expect(
      painter.plot.segments.every((s) => s.last.x < 0 || s.first.x > 0),
      isTrue,
    );
    final bounds = tester.getRect(graph);
    final plotRect = FormulaGraphPainter.plotRect(bounds.size);
    await tester.tapAt(
      bounds.topLeft +
          Offset(plotRect.left + .75 * plotRect.width, plotRect.center.dy),
    );
    await tester.pumpAndSettle();
    expect(
      (tester.widget<CustomPaint>(graph).painter! as FormulaGraphPainter).x,
      closeTo(5, 1e-8),
    );
    final slider = find.byKey(const ValueKey('smart-visual-input-x'));
    await tester.ensureVisible(slider);
    tester.widget<Slider>(slider).onChanged!(0);
    await tester.pumpAndSettle();
    expect(find.text('Undefined at these inputs'), findsOneWidget);
    final explore = find.text('Explore and save');
    await tester.ensureVisible(explore);
    await tester.tap(explore);
    await tester.pumpAndSettle();
    expect(saved?.values['x'], 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'unsupported and implicit equations cannot create wrong preview',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: TextVisualizationScreen(
            initialText: 'y=sin(xy)',
            onPreviewFormula: (_, _) =>
                fail('Implicit input must not create explicit preview'),
          ),
        ),
      );
      expect(find.byKey(const ValueKey('smart-visual-preview')), findsNothing);
      final field = find.byKey(const ValueKey('visualization-input'));
      await tester.enterText(field, 'y=x^2');
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('smart-visual-preview')),
        findsOneWidget,
      );
      await tester.enterText(field, 'some words');
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('smart-visual-preview')), findsNothing);
    },
  );
}
