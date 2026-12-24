import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/text_visualization_screen.dart';
import 'package:swordnote/features/science_lab/formula_visualization_screen.dart';
import 'package:swordnote/features/study/examples/curriculum_examples.dart';
import 'package:swordnote/features/study/examples/curriculum_examples_screen.dart';

import '../../science_lab/chemical_composition_screen_test.dart' show reveal;

void main() {
  test('every school grade and college has original examples, stable IDs and honest model flags', () {
    final entries = CurriculumExamples.entries;
    expect(entries.length, 140);
    expect(entries.map((e) => e.id).toSet().length, entries.length);
    expect(entries.map((e) => e.level).toSet(), ExampleLevel.values.toSet());
    expect(
      entries.map((e) => e.subject).toSet(),
      ExampleSubject.values.toSet(),
    );
    for (final level in ExampleLevel.values) {
      expect(
        CurriculumExamples.find('', level: level).length,
        greaterThanOrEqualTo(10),
      );
    }
    expect(entries.where((e) => e.hasModel).length, 64);
    for (final e in entries) {
      expect(e.problem.trim(), isNotEmpty);
      expect(e.worked.trim(), isNotEmpty);
      expect(e.title.trim(), isNotEmpty);
      expect(e.keywords.trim(), isNotEmpty);
      expect(e.hasModel, e.modelInstruction != null);
      if (e.hasModel) {
        expect(e.modelInput!.length, lessThanOrEqualTo(512));
        expect(e.modelInstruction!.trim(), isNotEmpty);
      }
    }
  });
  test('related example retrieval handles exact equation and known arithmetic, topic words, level/subject, unmatched text', () {
    expect(CurriculumExamples.find('F = mg').first.id, 'g9-weight');
    expect(CurriculumExamples.find('8+4').first.id, 'g1-add');
    expect(
      CurriculumExamples.find(
        'A certain mass weighs what under gravity?',
        level: ExampleLevel.grade9,
      ).map((e) => e.id),
      contains('g9-weight'),
    );
    expect(
      CurriculumExamples.find(
        'temperature difference',
        subject: ExampleSubject.mathematics,
      ).map((e) => e.id),
      contains('g6-integers'),
    );
    expect(
      CurriculumExamples.find(
        'reactant concentration half life',
        level: ExampleLevel.college,
      ).map((e) => e.id),
      contains('college-kinetics'),
    );
    expect(
      CurriculumExamples.find(
        'enzyme saturation',
        modelOnly: true,
      ).every((e) => e.hasModel),
      true,
    );
    expect(
      CurriculumExamples.find('alien quantum teleportation xyzzy'),
      isEmpty,
    );
    expect(CurriculumExamples.find('what is the answer'), isEmpty);
    expect(CurriculumExamples.find('x' * 513), isEmpty);
    expect(
      CurriculumExamples.find(' ', level: ExampleLevel.grade1, modelOnly: true),
      isEmpty,
    );
  });
  testWidgets('every model link is accepted by the actual composer', (t) async {
    for (final e in CurriculumExamples.entries.where((e) => e.hasModel)) {
      await t.pumpWidget(
        MaterialApp(
          home: TextVisualizationScreen(
            key: ValueKey(e.id),
            initialText: e.modelInput!,
          ),
        ),
      );
      await t.pumpAndSettle();
      final submit = find.byKey(const ValueKey('visualize-submit'));
      await reveal(t, submit);
      expect(
        t.widget<FilledButton>(submit).onPressed,
        isNotNull,
        reason: '${e.id}: ${e.modelInput}',
      );
      expect(find.text('Validated input'), findsOneWidget, reason: e.id);
      expect(t.takeException(), isNull, reason: e.id);
    }
  });
  testWidgets(
    'compact Grade 1 filter shows worked-only example and hides the answer until requested',
    (t) async {
      t.view.physicalSize = const Size(360, 760);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(const MaterialApp(home: CurriculumExamplesScreen()));
      await t.pumpAndSettle();
      Finder key(String s) => find.byKey(ValueKey(s));
      Future<void> tap(Finder f) async {
        await reveal(t, f);
        await t.tap(f);
        await t.pumpAndSettle();
      }

      await tap(key('example-level'));
      await t.tap(find.text('Grade 1').last);
      await t.pumpAndSettle();
      expect(find.text('10 examples · 0 with model links'), findsOneWidget);
      await tap(key('examples-model-only'));
      await reveal(t, key('examples-empty'));
      expect(key('examples-empty'), findsOneWidget);
      await tap(key('examples-model-only'));
      await tap(key('example-g1-add'));
      expect(key('example-no-model'), findsOneWidget);
      expect(key('example-solution'), findsNothing);
      expect(key('load-example-model'), findsNothing);
      await tap(key('reveal-example-solution'));
      expect(find.textContaining('8 + 4 = 12'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'unfamiliar written question suggests related example, explicit draft replacement then opens real model',
    (t) async {
      t.view.physicalSize = const Size(360, 760);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      const original = 'What is the weight of a mass under gravity?';
      await t.pumpWidget(
        const MaterialApp(home: TextVisualizationScreen(initialText: original)),
      );
      await t.pumpAndSettle();
      Finder key(String k) => find.byKey(ValueKey(k));
      Future<void> tap(Finder f) async {
        await reveal(t, f);
        await t.tap(f);
        await t.pumpAndSettle();
      }

      expect(t.widget<FilledButton>(key('visualize-submit')).onPressed, isNull);
      Future<void> choose() async {
        await tap(key('open-curriculum-examples'));
        expect(
          t.widget<TextField>(key('example-search')).controller!.text,
          original,
        );
        await tap(key('example-g9-weight'));
        expect(key('example-solution'), findsNothing);
        await tap(key('reveal-example-solution'));
        expect(find.textContaining('49 N'), findsOneWidget);
        await tap(key('load-example-model'));
        expect(
          find.text('Replace current visualization input?'),
          findsOneWidget,
        );
      }

      await choose();
      await t.tap(find.text('Keep input'));
      await t.pumpAndSettle();
      expect(
        t.widget<TextField>(key('visualization-input')).controller!.text,
        original,
      );
      await choose();
      await t.tap(find.text('Use example'));
      await t.pumpAndSettle();
      expect(
        t.widget<TextField>(key('visualization-input')).controller!.text,
        'F=mg',
      );
      await tap(key('visualize-submit'));
      expect(find.byType(FormulaVisualizationScreen), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'empty and filters remain accessible at larger text on narrow screen',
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
          home: const CurriculumExamplesScreen(
            initialQuery: 'xyzzy teleportation',
          ),
        ),
      );
      await t.pumpAndSettle();
      final clear = find.text('Clear filters');
      await reveal(t, clear);
      await t.tap(clear);
      await t.pumpAndSettle();
      expect(find.text('140 examples · 64 with model links'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
}
