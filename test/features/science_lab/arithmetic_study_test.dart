import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/arithmetic_study.dart';
import 'package:swordnote/features/science_lab/arithmetic_study_screen.dart';
import 'package:swordnote/features/science_lab/experiment_snapshot.dart';
import 'package:swordnote/features/science_lab/text_visualization_screen.dart';

import 'chemical_composition_screen_test.dart' show reveal;

void main() {
  test('whole-number arithmetic gives exact result and leftover', () {
    expect(ArithmeticStudy.parse('8+4=12').result, 12);
    expect(ArithmeticStudy.parse('47 + 28').result, 75);
    expect(ArithmeticStudy.parse('62 − 28').result, 34);
    expect(ArithmeticStudy.parse('6 × 4').result, 24);
    final d = ArithmeticStudy.parse('Arithmetic: 29 / 3');
    expect(d.result, 9);
    expect(d.remainder, 2);
    expect(d.equation, '29 ÷ 3 = 9 remainder 2');
    expect(ArithmeticStudy.parse('0 × 9').result, 0);
    expect(ArithmeticStudy.parse('0 ÷ 2').result, 0);
  });
  test(
    'invalid, ambiguous or incorrect arithmetic must not produce a model',
    () {
      expect(ArithmeticStudy.looksLikeRequest('3/8'), false);
      expect(ArithmeticStudy.looksLikeRequest('F = mg'), false);
      for (final bad in [
        '8+4=13',
        'Arithmetic: 8.5 + 4',
        'Arithmetic: -2 + 5',
        '99 + 2',
        '2 − 3',
        '11 × 4',
        '4 ÷ 0',
        '12 ÷ 11',
        'Arithmetic: 3+4+5',
        '29 ÷ 3 = 9',
      ]) {
        expect(
          () => ArithmeticStudy.parse(bad),
          throwsFormatException,
          reason: bad,
        );
      }
    },
  );
  test('snapshot restores exact values and excludes injected outputs', () {
    final p = ExperimentSnapshot.arithmetic(
      source: '8+4',
      study: ArithmeticStudy.parse('29 ÷ 3'),
    );
    final r = ExperimentSnapshot.decode(p.encode());
    expect(r.source, '8+4');
    expect(r.arithmetic!.equation, '29 ÷ 3 = 9 remainder 2');
    for (final change in [
      {'result': 999},
      {'a': 29.0},
      {'b': 0},
      {'operation': 'unknown'},
      {'source': 'F=mg'},
    ]) {
      final m = jsonDecode(p.encode()) as Map<String, dynamic>;
      m.addAll(change);
      expect(
        () => ExperimentSnapshot.decode(jsonEncode(m)),
        throwsFormatException,
        reason: change.toString(),
      );
    }
  });
  testWidgets(
    'editable composer and arithmetic screen save exact edited inputs and reject invalid division',
    (t) async {
      final captured = <ExperimentSnapshot>[];
      t.view.physicalSize = const Size(360, 760);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(
        MaterialApp(
          home: TextVisualizationScreen(
            initialText: '29 ÷ 3',
            onSaveExperiment: (s) async {
              captured.add(s);
            },
          ),
        ),
      );
      await t.pumpAndSettle();
      final submit = find.byKey(const ValueKey('visualize-submit'));
      await reveal(t, submit);
      await t.tap(submit);
      await t.pumpAndSettle();
      expect(find.byType(ArithmeticStudyScreen), findsOneWidget);
      expect(find.text('29 ÷ 3 = 9 remainder 2'), findsOneWidget);
      final field = find.byKey(const ValueKey('arithmetic-b'));
      await reveal(t, field);
      await t.enterText(field, '4');
      await t.pumpAndSettle();
      expect(find.text('29 ÷ 4 = 7 remainder 1'), findsOneWidget);
      final save = find.byKey(const ValueKey('save-experiment-study'));
      await t.tap(save);
      await t.pumpAndSettle();
      expect(captured.single.arithmetic!.b, 4);
      await t.enterText(field, '0');
      await t.pumpAndSettle();
      expect(t.widget<FilledButton>(save).onPressed, isNull);
      expect(find.byKey(const ValueKey('arithmetic-result')), findsNothing);
      expect(t.takeException(), isNull);
    },
  );
}
