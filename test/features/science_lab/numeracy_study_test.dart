import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/numeracy_study.dart';
import 'package:swordnote/features/science_lab/numeracy_study_screen.dart';
import 'package:swordnote/features/science_lab/recognized_candidates.dart';
import 'package:swordnote/features/science_lab/experiment_snapshot.dart';
import 'package:swordnote/features/science_lab/text_visualization_screen.dart';
import 'package:swordnote/features/study/examples/curriculum_examples.dart';

import 'chemical_composition_screen_test.dart' show reveal;

void main() {
  test('recognized lines retain the original decimal and ratio spelling', () {
    final candidates = recognizedCandidates(
      'Notes here\n15% of 80\n2.5 × 3.2\nRatio: 2:3, first=8\nOther words',
    );
    expect(candidates.map((c) => c.text), [
      '15% of 80',
      '2.5 × 3.2',
      'Ratio: 2:3, first=8',
    ]);
  });

  test('decimal exact comparison and preserved place values', () {
    final a = NumeracyStudy.parse(NumeracyStudy.compareExample);
    expect(a.equation, '0.6 > 0.58');
    expect(a.explanation, contains('0.60 > 0.58'));
    final b = NumeracyStudy.parse('Decimal: compare 0.5 and 0.50');
    expect(b.equation, '0.5 = 0.50');
    expect(b.explanation, contains('0.50 = 0.50'));
    expect(NumeracyStudy.parse('Decimal: compare 0.05 and 0.5').relation, '<');
    expect(NumeracyStudy.parse('0.1 × 0.2').result!.text, '0.02');
    expect(NumeracyStudy.parse('2.5 × 3.2').result!.text, '8');
    expect(
      NumeracyStudy.parse('999999.999999 × 999999.999999').result!.text,
      '999999999998.000000000001',
    );
  });
  test('percent whole, growth and decrease use distinct baselines', () {
    expect(NumeracyStudy.parse('Find 15% of 80.').result!.text, '12');
    expect(
      NumeracyStudy.parse(NumeracyStudy.changeExample).equation,
      '80 → 100: +25%',
    );
    expect(
      NumeracyStudy.parse('Percentage change: 100 to 80').result!.text,
      '-20',
    );
    expect(NumeracyStudy.parse('Percentage: 50% of 0').result!.text, '0');
    expect(
      NumeracyStudy.parse('Percentage change: 3 to 4').result!.percentText,
      '(100/3)%',
    );
  });
  test('ratio shares, split total and equivalent scaling are distinct', () {
    final a = NumeracyStudy.parse(NumeracyStudy.ratioExample);
    expect(a.result!.text, '60');
    expect(a.secondResult!.text, '40');
    expect((a.firstShare + a.secondShare).text, '1');
    final b = NumeracyStudy.parse(NumeracyStudy.splitExample);
    expect(b.result!.text, '21');
    expect(b.secondResult!.text, '14');
    expect(NumeracyStudy.parse('Ratio: 1:2, total=1').result!.text, '1/3');
    expect(NumeracyStudy.parse(NumeracyStudy.scaleExample).result!.text, '12');
    expect(NumeracyStudy.parse('Ratio: 3:2, first=0').result!.text, '0');
  });
  test('reject invalid, ambiguous, unbounded or unsafe inputs', () {
    for (final input in [
      'Decimal: compare -0.5 and 0.50',
      'Decimal: 1e2 × 3',
      'Decimal: compare 0.0000001 and 0.5',
      'Percentage: 101% of 50',
      'Percentage change: 0 to 10',
      'Ratio: 0:2',
      'Ratio: 2:0',
      'Ratio: 2:3, unknown=8',
      'Ratio: 2:3, first=8, total=20',
      'Decimal: 2.5 × 3.2 kg',
      'Ratio: 1234567:2',
    ]) {
      expect(
        () => NumeracyStudy.parse(input),
        throwsFormatException,
        reason: input,
      );
    }
    expect(NumeracyStudy.looksLikeRequest('F = mg'), false);
    expect(NumeracyStudy.looksLikeRequest('3 * 4'), false);
  });
  test(
    'saved exact spelling survives and invalid fields cannot be restored',
    () {
      final a = NumeracyStudy.parse('Decimal: compare 0.5 and 0.50');
      final pin = ExperimentSnapshot.numeracy(
        source: NumeracyStudy.compareExample,
        study: a,
      );
      final d = ExperimentSnapshot.decode(pin.encode());
      expect(d.numeracy!.equation, '0.5 = 0.50');
      expect(d.encode(), pin.encode());
      for (final change in [
        {'operation': 'split'},
        {'a': 0.5},
        {'b': 'NaN'},
        {'c': '1'},
        {'answer': '1'},
      ]) {
        final map = jsonDecode(pin.encode()) as Map<String, dynamic>;
        map.addAll(change);
        expect(
          () => ExperimentSnapshot.decode(jsonEncode(map)),
          throwsFormatException,
        );
      }
    },
  );
  for (final entry in {
    'g4-decimal': '0.6 > 0.58',
    'g5-decimal': '2.5 × 3.2 = 8',
    'g5-percent': '15% of 80 = 12',
    'g6-ratio': '2 : 3 = 8 : 12',
    'g11-econ': '80 → 100: +25%',
  }.entries) {
    testWidgets(
      'curriculum ${entry.key} opens worksheet and computes the actual answer',
      (t) async {
        final e = CurriculumExamples.entries.singleWhere(
          (e) => e.id == entry.key,
        );
        expect(e.hasModel, true);
        await t.pumpWidget(
          MaterialApp(
            home: TextVisualizationScreen(initialText: e.modelInput!),
          ),
        );
        await t.pumpAndSettle();
        final submit = find.byKey(const ValueKey('visualize-submit'));
        await reveal(t, submit);
        await t.tap(submit);
        await t.pumpAndSettle();
        expect(find.byType(NumeracyStudyScreen), findsOneWidget);
        final result = find.byKey(const ValueKey('numeracy-result'));
        await reveal(t, result);
        expect(t.widget<SelectableText>(result).data, entry.value);
        expect(t.takeException(), isNull);
      },
    );
  }
  testWidgets('edited exact input survives save, invalid input disables save', (
    t,
  ) async {
    final saved = <ExperimentSnapshot>[];
    t.view.physicalSize = const Size(360, 760);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(
      MaterialApp(
        home: NumeracyStudyScreen(
          initial: NumeracyStudy.parse(NumeracyStudy.compareExample),
          source: NumeracyStudy.compareExample,
          onSave: (s) async {
            saved.add(s);
          },
        ),
      ),
    );
    await t.pumpAndSettle();
    final a = find.byKey(const ValueKey('numeracy-a')),
        b = find.byKey(const ValueKey('numeracy-b'));
    await t.enterText(a, '0.5');
    await t.enterText(b, '0.50');
    t.testTextInput.hide();
    await t.pumpAndSettle();
    final result = find.byKey(const ValueKey('numeracy-result'));
    await reveal(t, result);
    expect(t.widget<SelectableText>(result).data, '0.5 = 0.50');
    final save = find.byKey(const ValueKey('save-experiment-study'));
    await t.tap(save);
    await t.pumpAndSettle();
    expect(saved.single.numeracy!.b, '0.50');
    await reveal(t, b);
    await t.enterText(b, 'invalid');
    await t.pumpAndSettle();
    expect(t.widget<FilledButton>(save).onPressed, isNull);
    expect(find.byKey(const ValueKey('numeracy-result')), findsNothing);
  });
}
