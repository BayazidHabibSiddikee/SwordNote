import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/formula_snapshot.dart';
import 'package:swordnote/features/science_lab/category_counts.dart';
import 'package:swordnote/features/science_lab/category_counts_screen.dart';
import 'package:swordnote/features/science_lab/experiment_snapshot.dart';
import 'package:swordnote/features/science_lab/recognized_candidates.dart';
import 'package:swordnote/features/science_lab/saved_study_index.dart';
import 'package:swordnote/features/science_lab/saved_study_comparison.dart';
import 'package:swordnote/features/science_lab/study_report.dart';
import 'package:swordnote/features/science_lab/text_visualization_screen.dart';
import 'package:swordnote/features/study/examples/curriculum_examples.dart';

import 'chemical_composition_screen_test.dart' show reveal;

void main() {
  test(
    'all labels and exact counts are retained; total and largest gap are exact',
    () {
      final a = CategoryCounts.parse(CategoryCounts.fruitExample);
      expect(a.total, 8);
      expect(a.leaders.single.label, 'Bananas');
      expect(a.gap, 2);
      expect(a.rows.map((r) => r.label), ['Apples', 'Bananas']);
      final b = CategoryCounts.parse(CategoryCounts.sportsExample);
      expect(b.total, 25);
      expect(b.rows.map((r) => r.count), [12, 8, 5]);
      expect(b.gap, 7);
      expect(b.request, CategoryCounts.sportsExample);
      expect(
        CategoryCounts.parse('Counts: আপেল=3, কলা=5').rows.first.label,
        'আপেল',
      );
    },
  );
  test('ties, all zero, singleton and large counts avoid false winners or division', () {
    final t = CategoryCounts.parse('Counts: A=4, B=4, C=0');
    expect(t.leaders.map((r) => r.label), ['A', 'B']);
    expect(t.leaderDescription, 'Tie for largest: A, B (4 each)');
    final z = CategoryCounts.parse('Counts: A=0, B=0');
    expect(z.total, 0);
    expect(z.leaders, isEmpty);
    expect(z.gap, 0);
    expect(CategoryCounts.parse('Counts: A=5').gap, 0);
    expect(CategoryCounts.parse('Counts: A=1000000, B=1000000').total, 2000000);
  });
  test(
    'reject malformed, negative, fractional, duplicate and oversized data',
    () {
      for (final text in [
        'Counts:',
        'Counts: =2',
        'Counts: A=-1',
        'Counts: A=2.5',
        'Counts: A=1, a=2',
        'Counts: A B=1, a  b=2',
        'Counts: A=1000001',
        'Counts: A=2,',
        'Counts: A=B=2',
        'Counts: A=2; B=3',
        'Counts: A=2 kg',
        'Counts: bad\nlabel=2',
        'Counts: x=NaN',
        'Counts: ${'x' * 41}=2',
        'Counts: ${List.generate(13, (i) => 'A$i=1').join(', ')}',
      ]) {
        expect(
          () => CategoryCounts.parse(text),
          throwsFormatException,
          reason: text,
        );
      }
      expect(CategoryCounts.looksLikeRequest('Data: (1,2), (2,4)'), false);
    },
  );
  test('saved edited counts and source roundtrip reject unknown and invalid fields', () {
    final pin = ExperimentSnapshot.categoryCounts(
      source: CategoryCounts.fruitExample,
      study: CategoryCounts.parse(CategoryCounts.sportsExample),
    );
    final restored = ExperimentSnapshot.decode(pin.encode());
    expect(restored.source, CategoryCounts.fruitExample);
    expect(restored.categoryCounts!.total, 25);
    expect(restored.encode(), pin.encode());
    for (final patch in [
      {'counts': 'Counts: A=-1'},
      {'counts': 'Counts: A=1, A=2'},
      {'counts': 'Counts: A=0001'},
      {'counts': 3},
      {'source': 'F = mg'},
      {'total': 25},
    ]) {
      final data = jsonDecode(pin.encode()) as Map<String, dynamic>;
      data.addAll(patch);
      expect(
        () => ExperimentSnapshot.decode(jsonEncode(data)),
        throwsFormatException,
        reason: patch.toString(),
      );
    }
  });
  test('saved report and comparison retain labels; never align incompatible categories', () {
    SavedStudyEntry entry(String id, String input) => SavedStudyEntry.fromPin(
      SavedFormulaPin(
        id: id,
        payload: ExperimentSnapshot.categoryCounts(
          source: input,
          study: CategoryCounts.parse(input),
        ).encode(),
        createdAt: DateTime.utc(2026, 12, 25),
      ),
    );
    final a = entry('a', CategoryCounts.fruitExample),
        b = entry('b', 'Counts: Bananas=6, Apples=4'),
        c = entry('c', 'Counts: Apples=4, Pears=6');
    expect(a.subject, SavedStudySubject.data);
    final report = StudyReport.fromEntry(a)!;
    expect(report.evidence, contains('Apples: 3'));
    expect(report.evidence, contains('Total responses: 8'));
    final comparison = SavedStudyComparison.compare(a, b);
    expect(comparison.comparable, true);
    expect(
      comparison.rows.singleWhere((row) => row.a.key == 'count:Apples').delta,
      1,
    );
    expect(SavedStudyComparison.compare(a, c).comparable, false);
  });
  test('known category exercise matches the same labels and counts in another order', () {
    expect(
      CurriculumExamples.find(
        'Category counts: Bananas=5, Apples=3',
        modelOnly: true,
      ).first.id,
      'g1-data',
    );
    expect(
      CurriculumExamples.find(
        CategoryCounts.sportsExample,
        modelOnly: true,
      ).first.id,
      'g4-chart',
    );
  });
  test('recognized chart retains labels and actual source line', () {
    final lines = recognizedCandidates(
      'Notes\n${CategoryCounts.fruitExample}\nOther words',
    );
    expect(lines.single.text, CategoryCounts.fruitExample);
  });
  for (final item in {
    'g1-data': (
      'Total responses: 8',
      'Largest: Bananas (5)',
      'Largest − smallest: 2',
      ['Apples', 'Bananas'],
    ),
    'g4-chart': (
      'Total responses: 25',
      'Largest: Swimmers (12)',
      'Largest − smallest: 7',
      ['Swimmers', 'Runners', 'Cyclists'],
    ),
  }.entries) {
    testWidgets(
      'curriculum ${item.key} opens actual labeled chart and computes its answer',
      (t) async {
        final card = CurriculumExamples.entries.singleWhere(
          (e) => e.id == item.key,
        );
        await t.pumpWidget(
          MaterialApp(
            home: TextVisualizationScreen(initialText: card.modelInput!),
          ),
        );
        await t.pumpAndSettle();
        final submit = find.byKey(const ValueKey('visualize-submit'));
        await reveal(t, submit);
        await t.tap(submit);
        await t.pumpAndSettle();
        expect(find.byType(CategoryCountsScreen), findsOneWidget);
        for (final expected in [item.value.$1, item.value.$2, item.value.$3]) {
          final f = find.text(expected);
          await reveal(t, f);
          expect(f, findsOneWidget);
        }
        for (final name in item.value.$4) {
          final f = find.text(name);
          await reveal(t, f.first);
          expect(f, findsWidgets);
        }
        await reveal(t, find.byKey(const ValueKey('counts-picture-chart')));
        expect(
          find.byKey(const ValueKey('counts-picture-chart')),
          findsOneWidget,
        );
        expect(t.takeException(), isNull);
      },
    );
  }
  testWidgets(
    'compact chart edits, ties, zero and validation never show stale results',
    (t) async {
      final saved = <ExperimentSnapshot>[];
      t.view.physicalSize = const Size(360, 760);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(
        MaterialApp(
          home: CategoryCountsScreen(
            initial: CategoryCounts.parse(CategoryCounts.fruitExample),
            source: CategoryCounts.fruitExample,
            onSave: (s) async {
              saved.add(s);
            },
          ),
        ),
      );
      await t.pumpAndSettle();
      final editor = find.byKey(const ValueKey('counts-editor'));
      final save = find.byKey(const ValueKey('save-experiment-study'));
      final applesBar = find.byKey(const ValueKey('counts-bar-Apples'));
      await reveal(t, applesBar);
      expect(t.widget<FractionallySizedBox>(applesBar).widthFactor, 0.6);
      final dots = find.byKey(const ValueKey('counts-dots-Apples'));
      await reveal(t, dots);
      expect(t.widget<Wrap>(dots).children, hasLength(3));
      await reveal(t, editor);
      await t.enterText(editor, 'Apples=5, Bananas=5');
      t.testTextInput.hide();
      await t.pumpAndSettle();
      final tie = find.text('Tie for largest: Apples, Bananas (5 each)');
      await reveal(t, tie);
      expect(tie, findsOneWidget);
      await t.tap(save);
      await t.pumpAndSettle();
      expect(saved.single.categoryCounts!.total, 10);
      await reveal(t, editor);
      await t.enterText(editor, 'A=0, B=0');
      t.testTextInput.hide();
      await t.pumpAndSettle();
      await reveal(t, find.text('No positive counts'));
      expect(find.text('No positive counts'), findsOneWidget);
      final zeroBar = find.byKey(const ValueKey('counts-bar-A'));
      await reveal(t, zeroBar);
      expect(t.widget<FractionallySizedBox>(zeroBar).widthFactor, 0);
      await reveal(t, editor);
      await t.enterText(editor, 'A=-1');
      t.testTextInput.hide();
      await t.pumpAndSettle();
      expect(t.widget<FilledButton>(save).onPressed, isNull);
      expect(find.byKey(const ValueKey('counts-total')), findsNothing);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'large counts and long labels remain readable at compact text scaling',
    (t) async {
      t.view.physicalSize = const Size(320, 640);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(1.3)),
            child: child!,
          ),
          home: CategoryCountsScreen(
            initial: CategoryCounts.parse(
              'Counts: Very long classroom category name=1000000, Second=0',
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      await reveal(
        t,
        find.byKey(
          const ValueKey('counts-bar-Very long classroom category name'),
        ),
      );
      expect(find.text('Very long classroom category name'), findsWidgets);
      expect(find.byKey(const ValueKey('counts-picture-chart')), findsNothing);
      expect(t.takeException(), isNull);
    },
  );
}
