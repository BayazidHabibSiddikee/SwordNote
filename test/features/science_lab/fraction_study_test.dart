import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/fraction_study.dart';
import 'package:swordnote/features/science_lab/fraction_study_screen.dart';
import 'package:swordnote/features/science_lab/experiment_snapshot.dart';
import 'package:swordnote/features/science_lab/text_visualization_screen.dart';

import 'chemical_composition_screen_test.dart' show reveal;

void main() {
  test('common denominator, exact rational result, comparison, improper sum and zero', () {
    final add = FractionStudy.parse('1/3 + 1/4');
    expect(add.commonDenominator, 12);
    expect(add.commonA, 4);
    expect(add.commonB, 3);
    expect(add.equation, '1/3 + 1/4 = 7/12');
    expect(
      FractionStudy.parse('Fraction: 5/6 − 1/3').result!.reduced.text,
      '1/2',
    );
    expect(FractionStudy.parse('Fraction: compare 1/2 and 2/4').comparison, 0);
    expect(FractionStudy.parse('Fraction: compare 2/3 and 3/4').comparison, -1);
    expect(FractionStudy.parse('3/4 + 3/4').result!.reduced.text, '3/2');
    expect(FractionStudy.parse('Fraction: 0/6').a.reduced.text, '0/1');
    expect(FractionStudy.parse('11/12 + 10/11').result!.text, '241/132');
  });
  test('fraction restrictions are explicit, not a general math evaluator', () {
    expect(FractionStudy.looksLikeRequest('F = mg'), false);
    for (final bad in [
      'Fraction: 3/0',
      'Fraction: 3/2',
      'Fraction: 1/13',
      'Fraction: -1/2',
      'Fraction: 1/3 − 1/2',
      'Fraction: 1/3 + 1/4 = 7/12',
      'Fraction: 1/2 + 1/3 + 1/4',
    ]) {
      expect(
        () => FractionStudy.parse(bad),
        throwsFormatException,
        reason: bad,
      );
    }
  });
  test('strict archive snapshot preserves edited fractions and rejects unknown or inconsistent fields', () {
    final p = ExperimentSnapshot.fractions(
      source: 'Fraction: 3/8',
      study: FractionStudy.parse('Fraction: compare 2/3 and 3/4'),
    );
    final d = ExperimentSnapshot.decode(p.encode());
    expect(d.source, 'Fraction: 3/8');
    expect(d.fractions!.equation, '2/3 < 3/4');
    for (final change in [
      {'ad': 0},
      {'ad': 3.0},
      {'result': 'wrong'},
      {'bn': null},
      {'operation': 'show'},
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
    'real editable worksheet saves exact changed fraction and invalid hides result',
    (t) async {
      final pins = <ExperimentSnapshot>[];
      t.view.physicalSize = const Size(360, 760);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(
        MaterialApp(
          home: TextVisualizationScreen(
            initialText: 'Fraction: 1/3 + 1/4',
            onSaveExperiment: (s) async {
              pins.add(s);
            },
          ),
        ),
      );
      await t.pumpAndSettle();
      final submit = find.byKey(const ValueKey('visualize-submit'));
      await reveal(t, submit);
      await t.tap(submit);
      await t.pumpAndSettle();
      expect(find.byType(FractionStudyScreen), findsOneWidget);
      expect(find.text('1/3 + 1/4 = 7/12'), findsOneWidget);
      final field = find.byKey(const ValueKey('fraction-b-d'));
      await reveal(t, field);
      await t.enterText(field, '6');
      await t.pumpAndSettle();
      expect(find.text('1/3 + 1/6 = 1/2'), findsOneWidget);
      final save = find.byKey(const ValueKey('save-experiment-study'));
      await t.tap(save);
      await t.pumpAndSettle();
      expect(pins.single.fractions!.b!.denominator, 6);
      await t.enterText(field, '0');
      await t.pumpAndSettle();
      expect(t.widget<FilledButton>(save).onPressed, isNull);
      expect(find.byKey(const ValueKey('fraction-result')), findsNothing);
      expect(t.takeException(), isNull);
    },
  );
}
