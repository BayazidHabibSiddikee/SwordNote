import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/biology/diffusion_study.dart';
import 'package:swordnote/features/biology/diffusion_study_screen.dart';
import 'package:swordnote/features/science_lab/recognized_candidates.dart';
import 'package:swordnote/features/science_lab/text_visualization_screen.dart';

void main() {
  test('Diffusion reference values conserve solute over all steps', () {
    final model = DiffusionStudy.parse(DiffusionStudy.example);
    expect(model.at(0), (left: 80.0, right: 20.0));
    expect(model.at(1).left, closeTo(71, 1e-9));
    expect(model.at(2).left, closeTo(64.7, 1e-9));
    expect(model.equilibrium, 50);
    for (var i = 0; i <= DiffusionStudy.maxStep; i++) {
      final state = model.at(i);
      expect(state.left + state.right, closeTo(100, 1e-9));
      expect(state.left, inInclusiveRange(50, 80));
      expect(state.right, inInclusiveRange(20, 50));
    }
  });

  test('Reverse gradient, no exchange, instantaneous equilibrium and zero', () {
    final reverse = DiffusionStudy(left: 0, right: 100, exchange: .15);
    expect(reverse.at(1).left, closeTo(15, 1e-9));
    final stopped = DiffusionStudy(left: 100, right: 0, exchange: 0);
    expect(stopped.at(20), (left: 100.0, right: 0.0));
    final full = DiffusionStudy(left: 100, right: 0, exchange: .5);
    expect(full.at(1), (left: 50.0, right: 50.0));
    final zero = DiffusionStudy(left: 0, right: 0, exchange: .5);
    expect(zero.at(20), (left: 0.0, right: 0.0));
    expect(() => full.at(21), throwsRangeError);
    expect(() => full.at(-1), throwsRangeError);
  });

  test(
    'Reject unsupported units, extra conditions and out-of-range inputs',
    () {
      for (final text in [
        'Diffusion: left 80, right 20 mol/L',
        'Diffusion: left 80, right 20 Mmol/L',
        'Diffusion: left 80, right 20 mmol/L with temperature 37',
        'Diffusion: left -1, right 20 mmol/L',
        'Diffusion: left 1001, right 20 mmol/L',
        'Diffusion: left 80, right 20 mmol/L\nF = mg',
        'Diffusion: left 80',
      ]) {
        expect(() => DiffusionStudy.parse(text), throwsFormatException);
      }
      expect(
        () => DiffusionStudy(left: double.nan, right: 20, exchange: .1),
        throwsFormatException,
      );
      expect(
        () => DiffusionStudy(left: 1, right: 20, exchange: .51),
        throwsFormatException,
      );
      expect(
        recognizedCandidates('Cell study\n${DiffusionStudy.example}')
            .single
            .text,
        DiffusionStudy.example,
      );
    },
  );

  testWidgets(
    'Recognized text opens real diffusion animation on compact phone',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        const MaterialApp(
          home: TextVisualizationScreen(
            initialText: 'Biology notes\n${DiffusionStudy.example}',
          ),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('recognized-line-2')));
      await tester.pumpAndSettle();
      expect(find.text('Two-compartment diffusion'), findsOneWidget);
      final submit = find.byKey(const ValueKey('visualize-submit'));
      await tester.ensureVisible(submit);
      await tester.pumpAndSettle();
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(find.text('Left: 80.00 mmol/L'), findsOneWidget);
      expect(find.text('Right: 20.00 mmol/L'), findsOneWidget);
      expect(find.text('Total solute: 100.00 mmol'), findsOneWidget);
      final play = find.byKey(const ValueKey('diffusion-play'));
      await tester.ensureVisible(play);
      await tester.pumpAndSettle();
      await tester.tap(play);
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Step 1 of 20'), findsOneWidget);
      expect(find.text('Left: 71.00 mmol/L'), findsOneWidget);
      await tester.tap(play);
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Step 1 of 20'), findsOneWidget);
      await tester.tap(find.text('Reset step'));
      await tester.pumpAndSettle();
      expect(find.text('Step 0 of 20'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(play);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 2));
      expect(find.byKey(const ValueKey('visualization-input')), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Scrubbing and changing exchange update the same graph and values',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: DiffusionStudyScreen(
            initial: DiffusionStudy.parse(DiffusionStudy.example),
          ),
        ),
      );
      final step = find.byKey(const ValueKey('diffusion-step-slider'));
      await tester.ensureVisible(step);
      await tester.pumpAndSettle();
      await tester.tapAt(tester.getTopRight(step) + const Offset(-24, 24));
      await tester.pumpAndSettle();
      expect(find.text('Step 20 of 20'), findsOneWidget);
      final graph = find.byKey(const ValueKey('diffusion-plot'));
      await tester.scrollUntilVisible(
        graph,
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(tester.widget<CustomPaint>(graph).painter, isNotNull);
      final exchange = find.byKey(const ValueKey('diffusion-exchange'));
      await tester.scrollUntilVisible(
        exchange,
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tapAt(tester.getTopLeft(exchange) + const Offset(24, 24));
      await tester.pumpAndSettle();
      expect(tester.widget<Slider>(exchange).value, 0);
      await tester.scrollUntilVisible(
        step,
        -200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(tester.widget<Slider>(step).value, 0);
      await tester.tapAt(tester.getTopRight(step) + const Offset(-24, 24));
      await tester.pumpAndSettle();
      expect(find.text('No net exchange in the current step.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Invalid text disables visualizing; valid text re-enables', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: TextVisualizationScreen(
          initialText: 'Diffusion: left -2, right 20 mmol/L',
        ),
      ),
    );
    final submit = find.byKey(const ValueKey('visualize-submit'));
    expect(tester.widget<FilledButton>(submit).onPressed, isNull);
    await tester.enterText(
      find.byKey(const ValueKey('visualization-input')),
      DiffusionStudy.example,
    );
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(submit).onPressed, isNotNull);
  });
}
