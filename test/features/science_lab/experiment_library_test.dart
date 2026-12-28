import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/biology/diffusion_study.dart';
import 'package:swordnote/features/science_lab/formula_snapshot.dart';
import 'package:swordnote/features/science_lab/visual_study_library_screen.dart';
import 'package:swordnote/features/study/data_analysis/data_study.dart';

import 'chemical_composition_screen_test.dart' show reveal;

void main() {
  testWidgets(
    'Save retry, reopen diffusion and edited data in compact visual library',
    (t) async {
      t.view.physicalSize = const Size(390, 844);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final pins = <SavedFormulaPin>[];
      var attempts = 0;
      await t.pumpWidget(
        MaterialApp(
          home: VisualStudyLibraryScreen(
            noteTitle: 'Lab',
            load: () async => List.of(pins),
            save: (_) async => throw StateError('not a formula'),
            saveExperiment: (snapshot) async {
              attempts++;
              if (attempts == 1) throw StateError('simulated write failure');
              pins.add(
                SavedFormulaPin(
                  id: 'pin-$attempts',
                  payload: snapshot.encode(),
                  createdAt: DateTime(2026),
                ),
              );
            },
            remove: (id) async => pins.removeWhere((p) => p.id == id),
          ),
        ),
      );
      await t.pumpAndSettle();
      Future<void> open(String source) async {
        await reveal(t, find.text('New visualization'));
        await t.tap(find.text('New visualization'));
        await t.pumpAndSettle();
        await t.enterText(
          find.byKey(const ValueKey('visualization-input')),
          source,
        );
        t.testTextInput.hide();
        await t.pumpAndSettle();
        final submit = find.byKey(const ValueKey('visualize-submit'));
        await reveal(t, submit);
        await t.tap(submit);
        await t.pumpAndSettle();
      }

      Future<void> back() async {
        await t.pageBack();
        await t.pumpAndSettle();
      }

      final save = find.byKey(const ValueKey('save-experiment-study'));
      await open(DiffusionStudy.example);
      final step = find.byKey(const ValueKey('diffusion-step-slider'));
      await reveal(t, step);
      await t.tapAt(t.getTopRight(step) + const Offset(-24, 24));
      await t.pumpAndSettle();
      expect(find.text('Step 20 of 20'), findsOneWidget);
      await reveal(t, save);
      await t.tap(save);
      await t.pumpAndSettle();
      expect(pins, isEmpty);
      expect(
        find.text('Could not save experiment. Try again.'),
        findsOneWidget,
      );
      await t.tap(save);
      await t.pumpAndSettle();
      expect(pins.single.experimentSnapshot!.step, 20);
      await back();
      await back();
      await reveal(t, find.text('Diffusion experiment'));
      await t.tap(find.text('Diffusion experiment'));
      await t.pumpAndSettle();
      expect(find.text('Step 20 of 20'), findsOneWidget);
      await back();
      await open(DataStudy.example);
      final pairs = find.byKey(const ValueKey('data-pairs'));
      final label = find.byKey(const ValueKey('data-x-label'));
      await reveal(t, pairs);
      await t.enterText(pairs, 'Data: (1, 2), (2, 8)');
      await reveal(t, label);
      await t.enterText(label, 'Time (s)');
      t.testTextInput.hide();
      await t.pumpAndSettle();
      await reveal(t, save);
      await t.tap(save);
      await t.pumpAndSettle();
      expect(pins.length, 2);
      expect(pins.last.experimentSnapshot!.xLabel, 'Time (s)');
      await back();
      await back();
      await reveal(t, find.text('Data analysis experiment'));
      await t.tap(find.text('Data analysis experiment'));
      await t.pumpAndSettle();
      expect(
        t.widget<TextField>(pairs).controller!.text,
        'Data: (1, 2), (2, 8)',
      );
      expect(t.widget<TextField>(label).controller!.text, 'Time (s)');
      await reveal(t, find.byKey(const ValueKey('data-slope')));
      expect(find.text('Slope: 6'), findsOneWidget);
      await back();
      expect(t.takeException(), isNull);
    },
  );
}
