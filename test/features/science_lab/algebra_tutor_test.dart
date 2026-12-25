import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/algebra_tutor.dart';
import 'package:swordnote/features/science_lab/written_solve_problem.dart';
import 'package:swordnote/features/science_lab/text_visualization_screen.dart';

import 'chemical_composition_screen_test.dart' show reveal;

AlgebraTutor tutor(String source) =>
    AlgebraTutor.fromProblem(WrittenSolveProblem.tryParse(source))!;
Finder key(String value) => find.byKey(ValueKey(value));
Future<void> tap(WidgetTester t, Finder f) async {
  await reveal(t, f);
  await t.tap(f);
  await t.pumpAndSettle();
}

Future<void> enter(WidgetTester t, int i, String answer) async {
  await reveal(t, key('tutor-input-$i'));
  await t.enterText(key('tutor-input-$i'), answer);
  FocusManager.instance.primaryFocus?.unfocus();
  t.testTextInput.hide();
  await t.pumpAndSettle();
}

void main() {
  test(
    'exact learner fractions accept equivalent values without decimal rounding',
    () {
      for (final (a, b) in [
        ('০.৫', '1/2'),
        ('−২/৪', '-0.5'),
        ('2/-4', '-.5'),
        ('+2/4', '.5'),
        (' 3 / 6 ', '0.5'),
        ('0', '-0.000'),
      ]) {
        expect(TutorFraction.tryParse(a), isNotNull, reason: a);
        expect(TutorFraction.tryParse(a), TutorFraction.tryParse(b), reason: a);
      }
      expect(
        TutorFraction.tryParse('0.333333333333'),
        isNot(TutorFraction.tryParse('1/3')),
      );
      for (final bad in [
        '1/0',
        'NaN',
        '1e0',
        'x=2',
        '1 2',
        '1/2/3',
        '1+2',
        '1/2.0',
        '1234567890123',
        '0.1234567890123',
        '9' * 65,
      ]) {
        expect(TutorFraction.tryParse(bad), isNull, reason: bad);
      }
    },
  );

  test('dynamic rational coefficient practice checks fields and progressive hints adapt to actual error', () {
    final t = tutor('solve x/2=(x+1)/3');
    expect(t.steps.map((s) => s.kind), [
      TutorKind.collect,
      TutorKind.denominator,
      TutorKind.clear,
      TutorKind.roots,
    ]);
    final collect = t.steps[0];
    expect(collect.expected, ['0', '1/6', '-1/3']);
    expect(
      collect.check(['0', '1/6', '1/3']).message,
      contains('Check the sign of Constant'),
    );
    expect(collect.check(['0', '1/0', '-1/3']).status, TutorCheck.invalid);
    expect(collect.check(['0', '2/12', '−২/৬']).status, TutorCheck.correct);
    expect(
      collect.hint(1, ['0', '1/6', '1/3']),
      contains('subtract corresponding terms'),
    );
    expect(
      collect.hint(2, ['0', '1/6', '1/3']),
      contains('right coefficient (1/3) from the left coefficient (0)'),
    );
    expect(
      collect.hint(2, ['0', 'wrong', '-1/3']),
      contains('right coefficient (1/3) from the left coefficient (1/2)'),
    );
    expect(t.steps[1].expected, ['6']);
    expect(t.steps[1].check(['12']).status, TutorCheck.incorrect);
    expect(t.steps[2].expected, ['0', '1', '-2']);
    expect(t.steps[3].check(['4/2']).status, TutorCheck.correct);
    final third = tutor('solve 3x=2x+1/3').steps.last;
    expect(third.check(['0.333333333333']).status, TutorCheck.incorrect);
    expect(third.check(['2/6']).status, TutorCheck.correct);
  });

  test('quadratic root set ordering, repeated roots, irrational count and exact classifications', () {
    final q = tutor('solve x²=2x+3');
    expect(q.steps.map((s) => s.kind), [
      TutorKind.collect,
      TutorKind.discriminate,
      TutorKind.count,
      TutorKind.roots,
    ]);
    expect(q.steps[1].expected, ['16']);
    expect(q.steps[2].check(['2']).status, TutorCheck.correct);
    expect(q.steps.last.check(['3', '-1']).status, TutorCheck.correct);
    expect(q.steps.last.check(['-1', '3']).status, TutorCheck.correct);
    expect(q.steps.last.check(['3', '3']).status, TutorCheck.incorrect);
    expect(q.steps.last.check(['3']).status, TutorCheck.invalid);
    expect(tutor('solve .1x²=.2x-.1').steps.last.expected, ['1']);
    final radical = tutor('solve x²+x=x+2');
    expect(radical.hasRadicalRoots, isTrue);
    expect(radical.steps.last.kind, TutorKind.count);
    final noRoot = tutor('solve x²+x=x-1');
    expect(noRoot.steps.last.expected, ['0']);
    expect(noRoot.hasRadicalRoots, isFalse);
    final id = tutor('solve .1x+.2x=.3x');
    expect(id.steps.last.check(['Identity']).status, TutorCheck.correct);
    expect(
      id.steps.last.check(['No real solution']).status,
      TutorCheck.incorrect,
    );
    expect(tutor('solve .1x+.2x=.3x+.000001').steps.last.expected, [
      'No real solution',
    ]);
    expect(
      AlgebraTutor.fromProblem(WrittenSolveProblem.tryParse('solve x²=4')),
      isNull,
    );
    expect(
      AlgebraTutor.fromProblem(WrittenSolveProblem.tryParse('solve x/x=x')),
      isNull,
    );
  });

  test('algebra practice uses global exact roots, not the default bounded graph result', () {
    final t = tutor('solve 2x=x+11');
    expect(t.steps.last.expected, ['11']);
    expect(t.steps.last.check(['11']).status, TutorCheck.correct);
    expect(
      t.steps.last.prompt,
      contains('not restricted to the graph interval'),
    );
  });

  testWidgets(
    'actual composer starts private practice before answers, checks wrong steps and gives targeted progressive hints',
    (t) async {
      t.view.physicalSize = const Size(360, 760);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      const source = 'solve x/2=(x+1)/3';
      await t.pumpWidget(
        MaterialApp(
          builder: (c, child) => MediaQuery(
            data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(1.2)),
            child: child!,
          ),
          home: const TextVisualizationScreen(initialText: source),
        ),
      );
      await t.pumpAndSettle();
      await tap(t, key('open-written-practice'));
      expect(key('tutor-source'), findsOneWidget);
      expect(key('tutor-progress'), findsOneWidget);
      expect(key('solve-root-0'), findsNothing);
      expect(key('tutor-revealed-answer'), findsNothing);
      await enter(t, 0, '0');
      await enter(t, 1, '1/6');
      await enter(t, 2, '1/3');
      await tap(t, key('tutor-check'));
      expect(
        t.widget<Text>(key('tutor-feedback')).data,
        contains('Check the sign'),
      );
      expect(key('tutor-next'), findsNothing);
      await tap(t, key('tutor-hint'));
      expect(
        t.widget<Text>(key('tutor-hint-text')).data,
        contains('subtract corresponding terms'),
      );
      await tap(t, key('tutor-hint'));
      expect(
        t.widget<Text>(key('tutor-hint-text')).data,
        contains('right coefficient (1/3) from the left coefficient (0)'),
      );
      expect(key('tutor-revealed-answer'), findsNothing);
      await enter(t, 2, '−১/৩');
      expect(key('tutor-feedback'), findsNothing);
      await tap(t, key('tutor-check'));
      expect(t.widget<Text>(key('tutor-feedback')).data, contains('Correct'));
      await tap(t, key('tutor-next'));
      expect(
        t.widget<Text>(key('tutor-step-title')).data,
        'Find a common multiplier',
      );
      expect(
        t.widget<TextField>(key('tutor-input-0')).controller!.text,
        isEmpty,
      );
      await enter(t, 0, '6');
      await tap(t, key('tutor-check'));
      await tap(t, key('tutor-next'));
      await tap(t, key('tutor-reveal'));
      expect(
        t.widget<SelectableText>(key('tutor-revealed-answer')).data,
        contains('Constant (c₀): -2'),
      );
      expect(
        t.widget<TextField>(key('tutor-input-0')).controller!.text,
        isEmpty,
      );
      await tap(t, key('tutor-next'));
      expect(
        t.widget<Text>(key('tutor-step-title')).data,
        'Isolate the unknown',
      );
      await enter(t, 0, '4/2');
      await tap(t, key('tutor-check'));
      await tap(t, key('tutor-next'));
      expect(key('tutor-complete'), findsOneWidget);
      expect(
        t.widget<Text>(key('tutor-summary')).data,
        '2 step(s) completed without hints or reveal; 2 with help.',
      );
      await tap(t, key('tutor-restart'));
      expect(t.widget<Text>(key('tutor-progress')).data, 'Step 1 of 4');
      expect(key('tutor-revealed-answer'), findsNothing);
      await t.pageBack();
      await t.pumpAndSettle();
      expect(
        t.widget<TextField>(key('visualization-input')).controller!.text,
        source,
      );
      await tap(t, key('open-written-solver'));
      await reveal(t, key('solve-root-0'));
      expect(t.widget<SelectableText>(key('solve-root-0')).data, 'x ≈ 2.0');
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'choice feedback and tutor launch from solver maintain original equation',
    (t) async {
      const source = 'solve x+1=x+1';
      await t.pumpWidget(
        const MaterialApp(home: TextVisualizationScreen(initialText: source)),
      );
      await t.pumpAndSettle();
      await tap(t, key('open-written-solver'));
      await tap(t, key('solve-open-practice'));
      for (var i = 0; i < 3; i++) {
        await enter(t, i, '0');
      }
      await tap(t, key('tutor-check'));
      await tap(t, key('tutor-next'));
      await tap(t, key('tutor-choice-No real solution'));
      await tap(t, key('tutor-check'));
      expect(key('tutor-next'), findsNothing);
      await tap(t, key('tutor-hint'));
      expect(
        t.widget<Text>(key('tutor-hint-text')).data,
        contains('compare the remaining constant'),
      );
      await tap(t, key('tutor-choice-Identity'));
      await tap(t, key('tutor-check'));
      await tap(t, key('tutor-next'));
      expect(key('tutor-complete'), findsOneWidget);
      await t.pageBack();
      await t.pumpAndSettle();
      await reveal(t, key('solve-status'));
      expect(t.widget<Text>(key('solve-status')).data, contains('identity'));
      expect(t.takeException(), isNull);
    },
  );
}
