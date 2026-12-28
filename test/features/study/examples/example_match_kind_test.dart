import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/text_visualization_screen.dart';
import 'package:swordnote/features/study/examples/curriculum_examples.dart';
import 'package:swordnote/features/study/examples/curriculum_examples_screen.dart';

import '../../science_lab/chemical_composition_screen_test.dart' show reveal;

Iterable<CurriculumExampleMatch> direct(String text) =>
    CurriculumExamples.search(text).where((m) => m.kind.direct);

void main() {
  test(
    'all 140 original questions are exact question matches, first in search',
    () {
      for (final example in CurriculumExamples.entries) {
        final results = CurriculumExamples.search(
          example.problem,
          level: example.level,
          subject: example.subject,
        );
        expect(results.first.example.id, example.id);
        expect(
          results.first.kind,
          ExampleMatchKind.question,
          reason: example.id,
        );
        expect(
          CurriculumExamples.search(
            example.problem,
            level: example.level,
            subject: example.subject,
            modelOnly: true,
          ).any(
            (m) =>
                m.example.id == example.id &&
                m.kind == ExampleMatchKind.question,
          ),
          example.hasModel,
        );
      }
    },
  );

  test(
    'every literal model link is a direct model match, not the same question',
    () {
      for (final e in CurriculumExamples.entries.where((e) => e.hasModel)) {
        final match = CurriculumExamples.search(e.modelInput!)
            .singleWhere((m) => m.example.id == e.id);
        expect(match.kind, ExampleMatchKind.model, reason: e.id);
      }
      final quadratic = direct('y = x^2').toList();
      expect(quadratic.length, greaterThanOrEqualTo(3));
      expect(quadratic.every((m) => m.kind == ExampleMatchKind.model), true);
    },
  );

  test('validated equation and number keys preserve operator, operands and meaning', () {
    final known = <String, String>{
      '১/৩ + ১/৪': 'g5-fractions',
      '3/8 + 2/8': 'g4-fraction',
      '৮ + ৪ = ১২': 'g1-add',
      '০.৬ > ০.৫৮': 'g4-decimal',
      '১৫% of ৮০': 'g5-percent',
      'Percentage change: ৮০ to ১০০': 'g11-econ',
      'Ratio: 2:3, first=8': 'g6-ratio',
      'F = m*g': 'g9-weight',
      'Category counts: Bananas=5, Apples=3': 'g1-data',
    };
    for (final entry in known.entries) {
      final matches = direct(entry.key);
      expect(
        matches.any(
          (m) =>
              m.example.id == entry.value && m.kind == ExampleMatchKind.model,
        ),
        true,
        reason: entry.key,
      );
    }
    for (final text in [
      '১/৩ − ১/৪',
      '১/২ − ১/৪',
      '১/৮ + ১/৮',
      '৮ + ৪ = ১৩',
      '০.৬ < ০.৫৮',
      '১/০',
      'Ratio: 2:3, total=8',
      'Ratio: 2:3',
      'F = 0 × m × g',
      'f = mg',
      'y = x₂',
      'y = x2',
      'y = x ^ 2 বাংলা',
      'Counts: Apples=5, Bananas=3',
      'Counts: apples=3, Bananas=5',
    ]) {
      expect(direct(text), isEmpty, reason: text);
    }
  });

  test(
    'related text never claims to be direct and browse has no match claim',
    () {
      final related = CurriculumExamples.search(
        'What is the weight of a mass under gravity?',
      );
      expect(related.any((m) => m.example.id == 'g9-weight'), true);
      expect(related.every((m) => m.kind == ExampleMatchKind.related), true);
      final changed = CurriculumExamples.search(
        'A 50 kg mass is in a region where gravitational acceleration is 9.8 m/s². Calculate its weight.',
      );
      expect(
        changed.any(
          (m) =>
              m.example.id == 'g9-weight' && m.kind == ExampleMatchKind.related,
        ),
        true,
      );
      expect(
        CurriculumExamples.search('  ')
            .every((m) => m.kind == ExampleMatchKind.browse),
        true,
      );
      expect(CurriculumExamples.search('x' * 513), isEmpty);
      expect(
        CurriculumExamples.search('1/3 + 1/4', level: ExampleLevel.grade4),
        isEmpty,
      );
    },
  );

  testWidgets(
    'model result badge and detail distinguish matching formula from worked question',
    (t) async {
      t.view.physicalSize = const Size(360, 760);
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
          home: const CurriculumExamplesScreen(initialQuery: 'F = mg'),
        ),
      );
      await t.pumpAndSettle();
      final tile = find.byKey(const ValueKey('example-g9-weight'));
      await reveal(t, tile);
      expect(
        t
            .widget<Text>(find.byKey(const ValueKey('example-match-g9-weight')))
            .data,
        'Matching model',
      );
      await t.tap(tile);
      await t.pumpAndSettle();
      final detail = find.byKey(const ValueKey('example-detail-match'));
      await reveal(t, detail);
      expect(t.widget<Text>(detail).data, contains('own question and values'));
      expect(find.byKey(const ValueKey('example-solution')), findsNothing);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'related result detail and cancel keep exact original composer draft',
    (t) async {
      const original = 'What is the weight of a mass under gravity?';
      t.view.physicalSize = const Size(390, 844);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(
        const MaterialApp(home: TextVisualizationScreen(initialText: original)),
      );
      await t.pumpAndSettle();
      Future<void> tap(Finder f) async {
        await reveal(t, f);
        await t.tap(f);
        await t.pumpAndSettle();
      }

      Finder key(String k) => find.byKey(ValueKey(k));
      await tap(key('open-curriculum-examples'));
      await reveal(t, key('example-match-summary'));
      expect(
        t.widget<Text>(key('example-match-summary')).data,
        contains('No direct match'),
      );
      await reveal(t, key('example-g9-weight'));
      expect(
        t.widget<Text>(key('example-match-g9-weight')).data,
        'Related practice',
      );
      await tap(key('example-g9-weight'));
      await reveal(t, key('example-detail-match'));
      expect(
        t.widget<Text>(key('example-detail-match')).data,
        contains('not a solution'),
      );
      await tap(key('load-example-model'));
      await t.tap(find.text('Keep input'));
      await t.pumpAndSettle();
      expect(
        t.widget<TextField>(key('visualization-input')).controller!.text,
        original,
      );
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'editing search replaces old direct status; clearing returns to browse',
    (t) async {
      await t.pumpWidget(
        const MaterialApp(
          home: CurriculumExamplesScreen(initialQuery: 'Find 1/3 + 1/4.'),
        ),
      );
      await t.pumpAndSettle();
      Finder key(String k) => find.byKey(ValueKey(k));
      await reveal(t, key('example-g5-fractions'));
      expect(
        t.widget<Text>(key('example-match-g5-fractions')).data,
        'Matching question',
      );
      await reveal(t, key('example-search'));
      await t.enterText(
        key('example-search'),
        'What is the weight of a mass under gravity?',
      );
      t.testTextInput.hide();
      await t.pumpAndSettle();
      await reveal(t, key('example-match-summary'));
      expect(
        t.widget<Text>(key('example-match-summary')).data,
        contains('No direct match'),
      );
      await reveal(t, key('example-search'));
      await t.tap(find.byTooltip('Clear example search'));
      await t.pumpAndSettle();
      expect(key('example-match-summary'), findsNothing);
      expect(t.takeException(), isNull);
    },
  );
}
