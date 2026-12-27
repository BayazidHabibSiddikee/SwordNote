import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/dc_circuit_screen.dart';
import 'package:swordnote/features/science_lab/dc_circuit_study.dart';
import 'package:swordnote/features/science_lab/dc_exam_practice.dart';

void main() {
  test('independent hand-calculated fixtures match all six questions', () {
    final questions = DcExamQuestion.bank;
    final expected = <double>[6, 2, 2 / 3, 3, 1.5, 18];
    for (var i = 0; i < expected.length; i++) {
      expect(questions[i].answer, closeTo(expected[i], 1e-10));
      expect(questions[i].accepts(expected[i]), isTrue);
      expect(questions[i].accepts(expected[i] * 1.02), isFalse);
      expect(questions[i].solution.last, contains(questions[i].unit));
    }
    expect(questions[2].parseAnswer('2/3'), closeTo(2 / 3, 1e-10));
    for (final text in [
      '',
      'NaN',
      'Infinity',
      '2/0',
      '-1',
      '1/2/3',
      '3 A',
      '2/-3',
      '9' * 65,
    ]) {
      expect(questions[0].parseAnswer(text), isNull, reason: text);
    }
  });

  test('session cannot skip, score twice or mark revealed answers correct', () {
    final s = DcExamSession();
    s.next();
    expect(s.index, 0);
    expect(s.check(6), isTrue);
    expect(s.check(6), isFalse);
    s.reveal();
    expect(s.count(DcExamOutcome.independent), 1);
    s.next();
    s.hint();
    expect(s.check(1), isFalse);
    expect(s.check(2), isTrue);
    s.next();
    s.reveal();
    expect(s.check(2 / 3), isFalse);
    s.next();
    for (var i = 3; i < 6; i++) {
      s.reveal();
      s.next();
    }
    expect(s.finished, isTrue);
    s.next();
    s.hint();
    s.reveal();
    expect(s.check(0), isFalse);
    expect(s.count(DcExamOutcome.independent), 1);
    expect(s.count(DcExamOutcome.withHelp), 1);
    expect(s.count(DcExamOutcome.revealed), 4);
  });

  test('fresh sets preserve concepts, reject old answers and agree with independent arithmetic', () {
    var previous = DcExamSession();
    final rng = Random(158);
    for (var run = 0; run < 50; run++) {
      final fresh = previous.fresh(random: rng);
      expect(fresh.questions.length, 6);
      expect(fresh.index, 0);
      expect(fresh.outcomes, isEmpty);
      for (var i = 0; i < fresh.questions.length; i++) {
        final q = fresh.questions[i], old = previous.questions[i];
        expect(q.target, old.target);
        expect(q.circuit.topology, old.circuit.topology);
        expect(q.prompt, isNot(old.prompt));
        expect(q.accepts(old.answer), isFalse);
        expect(old.accepts(q.answer), isFalse);
        final c = q.circuit;
        final a = c.r1, b = c.r2, v = c.voltage;
        final series = c.topology == DcTopology.series;
        final current = series ? v / (a + b) : v / a + v / b;
        final expected = switch (q.target) {
          DcExamTarget.resistance => v / current,
          DcExamTarget.current => current,
          DcExamTarget.firstVoltage => series ? v * a / (a + b) : v,
          DcExamTarget.secondCurrent => series ? current : v / b,
          DcExamTarget.power => v * current,
          DcExamTarget.missingResistance => b,
          DcExamTarget.supplyVoltage => v,
          DcExamTarget.resistanceFromGraph => v / current,
        };
        expect(q.answer, closeTo(expected, 1e-10));
        expect(q.accepts(expected), isTrue);
        expect(q.solution.last, contains(q.unit));
      }
      previous = fresh;
    }
    final first = DcExamSession().fresh(random: Random(7));
    final second = DcExamSession().fresh(random: Random(7));
    expect(
      first.questions.map((q) => q.prompt),
      second.questions.map((q) => q.prompt),
    );
    expect(() => first.questions.clear(), throwsUnsupportedError);
  });

  test(
    'challenge answers can be reconstructed from displayed rounded givens',
    () {
      var session = DcExamSession(questions: DcExamQuestion.challengeBank);
      expect(
        session.questions.map((q) => q.answer),
        orderedEquals([9, 6, 8, 9, 6, 2]),
      );
      final rng = Random(159);
      for (var run = 0; run < 51; run++) {
        for (final q in session.questions) {
          final c = q.circuit;
          final v = c.voltage, a = c.r1, b = c.r2;
          final i = double.parse(q.currentGiven);
          final r = c.isSeries ? a + b : a * b / (a + b);
          final inferred = switch (q.target) {
            DcExamTarget.missingResistance =>
              c.isSeries ? v / i - a : v / (i - v / a),
            DcExamTarget.supplyVoltage => i * r,
            DcExamTarget.resistanceFromGraph =>
              12 / double.parse(DcExamQuestion.number(q.graphCurrent)),
            _ => throw StateError('Unexpected challenge target'),
          };
          expect(q.accepts(inferred), isTrue, reason: q.prompt);
          expect(q.solution.last, contains(q.unit));
          if (q.hasGraph) {
            expect(q.circuit.plot.segments.single.last.x, 12);
            expect(
              q.circuit.plot.segments.single.last.y,
              closeTo(q.graphCurrent, 1e-12),
            );
            expect(q.prompt, isNot(contains('R₁ =')));
          }
          if (q.target == DcExamTarget.missingResistance) {
            expect(q.prompt, isNot(contains('R₂ =')));
          }
        }
        final next = session.fresh(random: rng);
        for (var i = 0; i < next.questions.length; i++) {
          expect(
            next.questions[i].accepts(session.questions[i].answer),
            isFalse,
          );
          expect(next.questions[i].prompt, isNot(session.questions[i].prompt));
        }
        session = next;
      }
      expect(
        () => DcExamQuestion(
          DcCircuitStudy(voltage: 0, r1: 2, r2: 4, topology: DcTopology.series),
          DcExamTarget.missingResistance,
        ),
        throwsArgumentError,
      );
    },
  );

  testWidgets('challenge entry, hidden answer and graph review in landscape', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(720, 360);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(1.5)),
          child: child!,
        ),
        home: DcCircuitScreen(
          initial: DcCircuitStudy.parse(DcCircuitStudy.example),
        ),
      ),
    );
    await tester.tap(find.byTooltip('Circuit exam practice'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Choose circuit practice type'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Inverse and graph challenge'));
    await tester.pumpAndSettle();
    expect(find.textContaining('unknown R₂'), findsOneWidget);
    expect(find.text('Worked solution'), findsNothing);
    Future<void> press(String label) async {
      final f = find.text(label);
      if (f.evaluate().isEmpty) {
        await tester.scrollUntilVisible(
          f,
          160,
          scrollable: find.byType(Scrollable).first,
        );
      }
      await tester.ensureVisible(f);
      await tester.pumpAndSettle();
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    for (var i = 0; i < 4; i++) {
      await press('Reveal solution');
      await press('Next question');
    }
    final graph = find.byKey(const ValueKey('dc-exam-graph'));
    expect(graph, findsOneWidget);
    expect(find.text('Worked solution'), findsNothing);
    final answer = find.byKey(const ValueKey('dc-exam-answer'));
    await tester.scrollUntilVisible(
      answer,
      160,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(answer);
    await tester.enterText(answer, '6');
    await press('Check answer');
    expect(find.text('Correct!'), findsOneWidget);
    await press('Explore this circuit');
    expect(find.byKey(const ValueKey('dc-graph')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('real explorer entry, hints, checks, review and score at 320dp', (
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
        home: DcCircuitScreen(
          initial: DcCircuitStudy.parse(DcCircuitStudy.example),
        ),
      ),
    );
    await tester.tap(find.byTooltip('Circuit exam practice'));
    await tester.pumpAndSettle();
    Future<void> press(String label) async {
      final f = find.text(label);
      if (f.evaluate().isEmpty) {
        await tester.scrollUntilVisible(
          f,
          200,
          scrollable: find.byType(Scrollable).first,
        );
      }
      await tester.ensureVisible(f);
      await tester.pumpAndSettle();
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    expect(find.text('Worked solution'), findsNothing);
    final answer = find.byKey(const ValueKey('dc-exam-answer'));
    await tester.enterText(answer, '6');
    await press('Check answer');
    expect(find.text('Correct!'), findsOneWidget);
    await press('Explore this circuit');
    expect(find.byKey(const ValueKey('dc-graph')), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await press('Next question');
    await press('Show next hint');
    expect(find.textContaining('Hint 1:'), findsOneWidget);
    await tester.ensureVisible(answer);
    await tester.pumpAndSettle();
    await tester.enterText(answer, '1');
    await press('Check answer');
    expect(find.textContaining('Not quite'), findsOneWidget);
    await tester.ensureVisible(answer);
    await tester.pumpAndSettle();
    await tester.enterText(answer, '2');
    await press('Check answer');
    await press('Next question');
    for (var i = 2; i < 6; i++) {
      await press('Reveal solution');
      await press(i == 5 ? 'Finish practice' : 'Next question');
    }
    expect(find.text('First try, no hints: 1 / 6'), findsOneWidget);
    expect(find.text('Correct with help or retry: 1'), findsOneWidget);
    expect(find.text('Solution revealed: 4'), findsOneWidget);
    await press('New questions');
    expect(find.text('Question 1 of 6'), findsOneWidget);
    final prompt = tester
        .widget<Text>(find.byKey(const ValueKey('dc-exam-question')))
        .data;
    expect(prompt, isNot(DcExamQuestion.bank.first.prompt));
    await tester.enterText(answer, '6');
    await press('Check answer');
    expect(find.textContaining('Not quite'), findsOneWidget);
    for (var i = 0; i < 6; i++) {
      await press('Reveal solution');
      await press(i == 5 ? 'Finish practice' : 'Next question');
    }
    expect(find.text('First try, no hints: 0 / 6'), findsOneWidget);
    await press('Repeat these questions');
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('dc-exam-question'))).data,
      prompt,
    );
    expect(find.text('Worked solution'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
