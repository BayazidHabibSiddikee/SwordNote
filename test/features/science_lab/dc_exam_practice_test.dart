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
    await press('Practise again');
    expect(find.text('Question 1 of 6'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
