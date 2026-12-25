import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/algebra_tutor.dart';
import 'package:swordnote/features/science_lab/hint_model.dart';
import 'package:swordnote/features/science_lab/physics_tutor.dart';
import 'package:swordnote/features/science_lab/text_visualization_screen.dart';
import 'package:swordnote/features/science_lab/written_solve_problem.dart';

import 'chemical_composition_screen_test.dart' show reveal;

TutorStep algebra(String s, TutorKind k) =>
    AlgebraTutor.fromProblem(WrittenSolveProblem.tryParse(s))!.steps
        .singleWhere((v) => v.kind == k);
TutorStep physics(String s, TutorKind k) =>
    PhysicsTutor.fromProblem(WrittenSolveProblem.tryParse(s))!.steps
        .singleWhere((v) => v.kind == k);
Finder key(String s) => find.byKey(ValueKey(s));
Future<void> tap(WidgetTester t, Finder f) async {
  await reveal(t, f);
  await t.tap(f);
  await t.pumpAndSettle();
}

Future<void> type(WidgetTester t, int i, String answer) async {
  await reveal(t, key('tutor-input-$i'));
  await t.enterText(key('tutor-input-$i'), answer);
  FocusManager.instance.primaryFocus?.unfocus();
  t.testTextInput.hide();
  await t.pumpAndSettle();
}

void main() {
  test(
    'trained quantized Dart forward pass matches independent Python logits',
    () {
      expect(HintModel.parameterCount, 310);
      for (final (a, b, i, logits) in [
        (
          [0.0, -1.0, -4.0],
          [0.0, 1.0, -4.0],
          1,
          [7.610802, -6.646052, 2.095506, -11.63957, -2.461966, -3.593851],
        ),
        (
          [60.0, 120.0],
          [120.0, 60.0],
          0,
          [-10.842642, 10.254459, -8.32311, -.793755, -9.138963, 1.149847],
        ),
        (
          [.2],
          [5.0],
          0,
          [-7.43742, -5.584936, 11.172507, -13.183336, -.939668, 3.866467],
        ),
        (
          [24.0, 3.0],
          [48.0, 3.0],
          0,
          [-19.77297, -5.705922, -7.532571, 10.926759, -13.696198, 8.085604],
        ),
        (
          [1.731],
          [1.732],
          0,
          [2.562297, -4.038111, -.648566, -27.780789, 12.230779, 3.354277],
        ),
        (
          [0.0, 3.0],
          [12.0, 3.0],
          0,
          [-14.227796, -2.222557, -6.037074, -5.041903, -9.815942, 15.523058],
        ),
      ]) {
        final out = HintModel.scores(HintModel.features(a, b, i));
        expect(out.length, 6);
        for (final (k, v) in logits.indexed) expect(out[k], closeTo(v, 1e-5));
      }
      expect(HintModel.scores([double.nan]), isEmpty);
    },
  );

  test('learned model selects six distinct useful hints on real supported math and physics', () {
    for (final (step, wrong, intent, phrase) in [
      (
        algebra('solve 2x+3=x+7', TutorKind.collect),
        ['0', '-1', '-4'],
        HintIntent.sign,
        'sign',
      ),
      (
        physics(
          'Find the contact area of a surface under a normal force of 120 N at a pressure of 60 Pa',
          TutorKind.substitute,
        ),
        ['60', '120'],
        HintIntent.reorder,
        'order',
      ),
      (
        physics(
          'Find the resistance of a resistor with voltage 10 V and current 2 A',
          TutorKind.calculateQuantity,
        ),
        ['1/5'],
        HintIntent.reciprocal,
        'fraction orientation',
      ),
      (
        physics(
          'Find the speed of a 3 kg mass with kinetic energy 24 J',
          TutorKind.substitute,
        ),
        ['24', '3'],
        HintIntent.scale,
        'multiplier',
      ),
      (
        physics(
          'Find the speed of a 2 kg mass with kinetic energy 3 J',
          TutorKind.calculateQuantity,
        ),
        ['1.731'],
        HintIntent.precision,
        'precision',
      ),
      (
        physics(
          'Find the acceleration of a 3 kg mass under a net force of 12 N',
          TutorKind.substitute,
        ),
        ['0', '3'],
        HintIntent.recalculate,
        'one operation',
      ),
    ]) {
      expect(step.check(wrong).status, TutorCheck.incorrect);
      final advice = HintModel.advise(step, wrong);
      expect(advice?.intent, intent, reason: wrong.join(','));
      expect(advice!.text, contains(phrase));
      expect(step.check(wrong).status, TutorCheck.incorrect);
    }
  });

  test('invalid, correct, choice, ambiguous and unordered answer fallback; exact grading unchanged', () {
    final root = algebra('solve 3x=2x+1/3', TutorKind.roots);
    for (final a in [
      <String>[],
      ['private text'],
      ['1/0'],
      ['1/3'],
      ['১/৩'],
    ]) {
      expect(HintModel.advise(root, a), isNull);
    }
    expect(root.check(['0.333']).status, TutorCheck.incorrect);
    expect(HintModel.advise(root, ['0.333'])?.intent, HintIntent.precision);
    final p = physics(
      'Find the acceleration of a 3 kg mass under a net force of 1 N',
      TutorKind.calculateQuantity,
    );
    expect(p.check(['0.333']).status, TutorCheck.correct);
    expect(HintModel.advise(p, ['0.333']), isNull);
    final q = algebra('solve x²=2x+3', TutorKind.roots);
    expect(q.check(['3', '3']).status, TutorCheck.incorrect);
    expect(HintModel.advise(q, ['3', '3']), isNull);
    final c = algebra('solve x²=2x+3', TutorKind.count);
    expect(HintModel.advise(c, ['1']), isNull);
    final one = algebra('solve 2x=x+1', TutorKind.roots);
    expect(one.check(['1.1']).status, TutorCheck.incorrect);
    expect(
      HintModel.advise(one, ['1.1']),
      isNull,
      reason: 'low ranking margin',
    );
    expect(
      HintModel.advise(one, ['1.04']),
      isNull,
      reason: 'precision guard rejects farther error',
    );
  });

  testWidgets(
    'checked error produces a real adaptive hint only on request; edits clear stale advice',
    (t) async {
      t.view.physicalSize = const Size(360, 760);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(
        const MaterialApp(
          home: TextVisualizationScreen(initialText: 'solve 2x+3=x+7'),
        ),
      );
      await t.pumpAndSettle();
      await tap(t, key('open-written-practice'));
      await tap(t, key('tutor-hint'));
      expect(key('tutor-model-hint'), findsNothing);
      await type(t, 0, '0');
      await type(t, 1, '-1');
      await type(t, 2, '-4');
      await tap(t, key('tutor-check'));
      await reveal(t, key('tutor-model-hint'));
      expect(
        t.widget<Text>(key('tutor-model-hint')).data,
        contains('Recheck the sign of Linear coefficient'),
      );
      expect(key('tutor-revealed-answer'), findsNothing);
      await type(t, 1, '1');
      expect(key('tutor-model-hint'), findsNothing);
      await tap(t, key('tutor-check'));
      await tap(t, key('tutor-next'));
      expect(key('tutor-model-hint'), findsNothing);
      await type(t, 0, '4');
      await tap(t, key('tutor-check'));
      await tap(t, key('tutor-next'));
      expect(key('tutor-complete'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
}
