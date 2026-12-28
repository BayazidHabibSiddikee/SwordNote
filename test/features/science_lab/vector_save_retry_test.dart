import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/vector_study.dart';
import 'package:swordnote/features/science_lab/vector_study_screen.dart';
import 'package:swordnote/features/science_lab/vector_snapshot.dart';

import 'chemical_composition_screen_test.dart' show reveal;

void main() {
  testWidgets(
    'save failure preserves edited components, retry succeeds and overlapping save is disabled',
    (t) async {
      final source = 'Vectors (3, 4) + (-1, 2)';
      final saved = <VectorSnapshot>[];
      Completer<void>? pending;
      var attempts = 0;
      await t.pumpWidget(
        MaterialApp(
          home: VectorStudyScreen(
            initial: VectorStudy.parse(source),
            source: source,
            onSave: (snapshot) async {
              attempts++;
              if (attempts == 1) throw StateError('simulated failed write');
              pending = Completer<void>();
              await pending!.future;
              saved.add(snapshot);
            },
          ),
        ),
      );
      final bx = find.byKey(const ValueKey('vector-component-2'));
      await reveal(t, bx);
      await t.enterText(bx, '5');
      final save = find.byKey(const ValueKey('save-vector-study'));
      await reveal(t, save);
      await t.tap(save);
      await t.pumpAndSettle();
      expect(
        find.text('Could not save vector study. Try again.'),
        findsOneWidget,
      );
      expect(t.widget<FilledButton>(save).onPressed, isNotNull);
      await t.tap(save);
      await t.pump();
      expect(t.widget<FilledButton>(save).onPressed, isNull);
      expect(attempts, 2);
      pending!.complete();
      await t.pumpAndSettle();
      expect(saved.single.model.sumX, 8);
      expect(saved.single.source, source);
      expect(
        find.text('Vector study saved to notebook on this device.'),
        findsOneWidget,
      );
    },
  );
}
