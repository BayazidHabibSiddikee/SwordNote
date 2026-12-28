import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/arithmetic_study_screen.dart';
import 'package:swordnote/features/science_lab/experiment_snapshot.dart';
import 'package:swordnote/features/science_lab/fraction_study_screen.dart';
import 'package:swordnote/features/science_lab/numeracy_study_screen.dart';
import 'package:swordnote/features/science_lab/recognized_candidates.dart';
import 'package:swordnote/features/science_lab/text_visualization_screen.dart';
import 'package:swordnote/features/science_lab/written_math_problem.dart';
import 'package:swordnote/features/science_lab/formula_snapshot.dart';
import 'package:swordnote/features/science_lab/saved_study_index.dart';
import 'package:swordnote/features/science_lab/study_report.dart';
import 'package:swordnote/features/science_lab/visual_study_library_screen.dart';

import 'chemical_composition_screen_test.dart' show reveal;

typedef Gold = ({String question, String request, String answer, String kind});

const cases = <Gold>[
  (
    question: 'Add 19 and 6?',
    request: 'Arithmetic: 19 + 6',
    answer: '19 + 6 = 25',
    kind: 'arithmetic',
  ),
  (
    question: 'Subtract ৪ from ১৩.',
    request: 'Arithmetic: 13 − 4',
    answer: '13 − 4 = 9',
    kind: 'arithmetic',
  ),
  (
    question: 'Multiply 7 by 8',
    request: 'Arithmetic: 7 × 8',
    answer: '7 × 8 = 56',
    kind: 'arithmetic',
  ),
  (
    question: 'Divide 36 by 4',
    request: 'Arithmetic: 36 ÷ 4',
    answer: '36 ÷ 4 = 9',
    kind: 'arithmetic',
  ),
  (
    question: 'Add ১/৩ and ১/৬',
    request: 'Fraction: 1/3 + 1/6',
    answer: '1/3 + 1/6 = 1/2',
    kind: 'fraction',
  ),
  (
    question: 'Subtract 1/4 from 3/4',
    request: 'Fraction: 3/4 − 1/4',
    answer: '3/4 − 1/4 = 1/2',
    kind: 'fraction',
  ),
  (
    question: 'There are 9 pencils. 7 more pencils are added. How many pencils are there now?',
    request: 'Arithmetic: 9 + 7',
    answer: '9 + 7 = 16',
    kind: 'arithmetic',
  ),
  (
    question: 'There are 15 books. 6 books are removed. How many books remain?',
    request: 'Arithmetic: 15 − 6',
    answer: '15 − 6 = 9',
    kind: 'arithmetic',
  ),
  (
    question: 'What is ১২.৫% of ৮০?',
    request: 'Percentage: 12.5% of 80',
    answer: '12.5% of 80 = 10',
    kind: 'numeracy',
  ),
  (
    question: 'What is the percentage change from 40 to 60?',
    request: 'Percentage change: 40 to 60',
    answer: '40 → 60: +50%',
    kind: 'numeracy',
  ),
  (
    question: 'Price rises from ৮০ to ১০০. Find the percentage increase.',
    request: 'Percentage change: 80 to 100',
    answer: '80 → 100: +25%',
    kind: 'numeracy',
  ),
  (
    question:
        'A price falls from 100 to 80. Calculate the percentage decrease.',
    request: 'Percentage change: 100 to 80',
    answer: '100 → 80: -20%',
    kind: 'numeracy',
  ),
  (
    question: 'Divide ৩৫ in the ratio ৩:২',
    request: 'Ratio: 3:2, total=35',
    answer: '35 in 3 : 2 = 21 and 14',
    kind: 'numeracy',
  ),
  (
    question: 'Share 12 in the ratio 3:2',
    request: 'Ratio: 3:2, total=12',
    answer: '12 in 3 : 2 = 7.2 and 4.8',
    kind: 'numeracy',
  ),
];

const blocked = [
  'Add 8 and 4 and then multiply by 2',
  'Add 8 and 4 except 1',
  'Add 8 and 4 kg',
  'Add 8 and 4 বাংলা',
  'Add 8 and 4\nSubtract 1',
  'Add 98 and 7',
  'Subtract 13 from 4',
  'Divide 7 by 2',
  'Divide 10 by 0',
  'Add 1/0 and 1/4',
  'Subtract 3/4 from 1/4',
  'There are 9 pencils. 7 more books are added. How many pencils are there now?',
  'There are 15 books. 6 books are removed. How many pencils remain?',
  'Share 12 litres in the ratio 3:2',
  'Share 12 whole pencils in the ratio 3:2',
  'Share 35 whole pencils in the ratio 3:2',
  'Share 12 in the ratio 0:2',
  'What is 150% of 80?',
  'After a 20% reduction the price is 80; find the original',
  'From 20% to 30%, how many percentage points?',
  'What is the percentage change from 0 to 80?',
  'Price rises from 100 to 80. Find the percentage increase.',
  'Price falls from 100 to 80. Find the percentage increase.',
  'Price rises from 80 to 100. Find the percentage change after another increase.',
];

String answer(WrittenMathProblem p) =>
    p.arithmetic?.equation ?? p.fractions?.equation ?? p.numeracy!.equation;

Finder key(String k) => find.byKey(ValueKey(k));
Future<void> tap(WidgetTester t, Finder f) async {
  await reveal(t, f);
  await t.tap(f);
  await t.pumpAndSettle();
}

void compact(WidgetTester t) {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
}

void main() {
  test(
    'independent examples preserve operand roles and use actual numbers',
    () {
      for (final c in cases) {
        final p = WrittenMathProblem.tryParse(c.question)!;
        expect(p.source, c.question);
        expect(p.request, c.request);
        expect(answer(p), c.answer);
        expect(
          [p.arithmetic, p.fractions, p.numeracy].whereType<Object>(),
          hasLength(1),
        );
      }
    },
  );

  test('declines wrong base, percentage points, units, whole-object division and unmatched clauses', () {
    for (final text in blocked) {
      expect(WrittenMathProblem.tryParse(text), isNull, reason: text);
    }
    expect(WrittenMathProblem.tryParse('Add 8 and 4${' ' * 260}'), isNull);
    expect(WrittenMathProblem.tryParse('Add 8 and 4\u0000'), isNull);
    expect(WrittenMathProblem.tryParse('Add 8 and 4??'), isNull);
  });

  test('recognized lines preserve complete written prompts and no inferred correction', () {
    final raw =
        'Heading\n${cases[1].question}\nShare 12 whole pencils in the ratio 3:2\n${cases[8].question}';
    final candidates = recognizedCandidates(raw);
    expect(candidates.map((c) => c.lineNumber), [2, 4]);
    expect(candidates.map((c) => c.text), [
      cases[1].question,
      cases[8].question,
    ]);
  });

  test('original written source validates through exact snapshot, index and report; cross-kind or unsupported forged source rejected', () {
    for (final c in cases) {
      final p = WrittenMathProblem.tryParse(c.question)!;
      final snapshot = p.arithmetic != null
          ? ExperimentSnapshot.arithmetic(
              source: p.source,
              study: p.arithmetic!,
            )
          : p.fractions != null
          ? ExperimentSnapshot.fractions(source: p.source, study: p.fractions!)
          : ExperimentSnapshot.numeracy(source: p.source, study: p.numeracy!);
      final restored = ExperimentSnapshot.decode(snapshot.encode());
      expect(restored.source, c.question);
      expect(restored.encode(), snapshot.encode());
      final entry = SavedStudyEntry.fromPin(
        SavedFormulaPin(
          id: 'p',
          payload: snapshot.encode(),
          createdAt: DateTime.utc(2026),
        ),
      );
      expect(entry.available, true);
      expect(StudyReport.fromEntry(entry)!.evidence, contains(c.question));
      final map = jsonDecode(snapshot.encode()) as Map<String, dynamic>;
      map['source'] = 'Share 12 whole pencils in the ratio 3:2';
      expect(
        () => ExperimentSnapshot.decode(jsonEncode(map)),
        throwsFormatException,
      );
      map['source'] = c.kind == 'arithmetic'
          ? cases[4].question
          : cases[0].question;
      expect(
        () => ExperimentSnapshot.decode(jsonEncode(map)),
        throwsFormatException,
      );
    }
  });

  for (final c in [
    cases[1],
    cases[4],
    cases[6],
    cases[8],
    cases[11],
    cases[12],
  ]) {
    testWidgets('review before opening real worksheet: ${c.request}', (
      t,
    ) async {
      compact(t);
      final pins = <ExperimentSnapshot>[];
      await t.pumpWidget(
        MaterialApp(
          home: TextVisualizationScreen(
            initialText: c.question,
            onSaveExperiment: (s) async {
              pins.add(s);
            },
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(
        t.widget<TextField>(key('visualization-input')).controller!.text,
        c.question,
      );
      expect(t.widget<FilledButton>(key('visualize-submit')).onPressed, isNull);
      await reveal(t, key('written-math-request'));
      expect(
        t.widget<SelectableText>(key('written-math-request')).data,
        c.request,
      );
      expect(pins, isEmpty);
      await tap(t, key('open-written-math-worksheet'));
      final type = switch (c.kind) {
        'arithmetic' => ArithmeticStudyScreen,
        'fraction' => FractionStudyScreen,
        _ => NumeracyStudyScreen,
      };
      expect(find.byType(type), findsOneWidget);
      expect(t.widget<SelectableText>(key('${c.kind}-result')).data, c.answer);
      await tap(t, key('save-experiment-study'));
      final saved = ExperimentSnapshot.decode(pins.single.encode());
      expect(saved.source, c.question);
      expect(
        saved.arithmetic?.equation ??
            saved.fractions?.equation ??
            saved.numeracy!.equation,
        c.answer,
      );
      await t.pageBack();
      await t.pumpAndSettle();
      expect(
        t.widget<TextField>(key('visualization-input')).controller!.text,
        c.question,
      );
      expect(t.takeException(), isNull);
    });
  }

  testWidgets(
    'editing prompt clears stale interpretation; unsupported cases do not launch',
    (t) async {
      compact(t);
      await t.pumpWidget(
        MaterialApp(
          home: TextVisualizationScreen(initialText: cases[0].question),
        ),
      );
      await t.pumpAndSettle();
      expect(key('written-math-preview'), findsOneWidget);
      final field = key('visualization-input');
      for (final text in blocked) {
        await reveal(t, field);
        await t.enterText(field, text);
        t.testTextInput.hide();
        await t.pumpAndSettle();
        expect(key('written-math-preview'), findsNothing, reason: text);
        expect(
          t.widget<FilledButton>(key('visualize-submit')).onPressed,
          isNull,
          reason: text,
        );
      }
      await t.enterText(field, cases[12].question);
      t.testTextInput.hide();
      await t.pumpAndSettle();
      await reveal(t, key('written-math-request'));
      expect(
        t.widget<SelectableText>(key('written-math-request')).data,
        cases[12].request,
      );
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'actual notebook library stores and reopens original written source, independent edited values',
    (t) async {
      compact(t);
      final pins = <SavedFormulaPin>[];
      const question = 'Subtract 4 from 13';
      await t.pumpWidget(
        MaterialApp(
          home: VisualStudyLibraryScreen(
            noteTitle: 'Notebook',
            initialText: question,
            load: () async => List.of(pins),
            save: (_) async {},
            saveVector: (_) async {},
            saveChemistry: (_) async {},
            saveExperiment: (s) async {
              pins.add(
                SavedFormulaPin(
                  id: 'p${pins.length}',
                  payload: s.encode(),
                  createdAt: DateTime.utc(2026),
                ),
              );
            },
            remove: (_) async {},
          ),
        ),
      );
      await t.pumpAndSettle();
      await tap(t, find.text('New visualization'));
      await tap(t, key('open-written-math-worksheet'));
      await reveal(t, key('arithmetic-a'));
      await t.enterText(key('arithmetic-a'), '20');
      t.testTextInput.hide();
      await t.pumpAndSettle();
      expect(
        t.widget<SelectableText>(key('arithmetic-result')).data,
        '20 − 4 = 16',
      );
      await tap(t, key('save-experiment-study'));
      final first = ExperimentSnapshot.decode(pins.single.payload);
      expect(first.source, question);
      expect(first.arithmetic!.equation, '20 − 4 = 16');
      await t.pageBack();
      await t.pumpAndSettle();
      await t.pageBack();
      await t.pumpAndSettle();
      await tap(
        t,
        find.descendant(
          of: key('saved-study-p0'),
          matching: find.byType(ListTile),
        ),
      );
      expect(
        t.widget<SelectableText>(key('arithmetic-result')).data,
        '20 − 4 = 16',
      );
      expect(t.takeException(), isNull);
    },
  );
}
