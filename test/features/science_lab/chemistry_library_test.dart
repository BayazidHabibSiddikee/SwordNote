import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/formula_snapshot.dart';
import 'package:swordnote/features/science_lab/concentration_study.dart';
import 'package:swordnote/features/science_lab/visual_study_library_screen.dart';

import 'chemical_composition_screen_test.dart' show reveal;

void main() {
  testWidgets(
    'saved library creates, retries, reopens both chemistry studies and removes only the selected pin',
    (t) async {
      t.view.physicalSize = const Size(390, 844);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final pins = <SavedFormulaPin>[];
      var attempt = 0;
      await t.pumpWidget(
        MaterialApp(
          home: VisualStudyLibraryScreen(
            noteTitle: 'Chemistry',
            load: () async => List.of(pins),
            save: (_) async => throw StateError('not used'),
            saveChemistry: (snapshot) async {
              attempt++;
              if (attempt == 1) throw StateError('simulated failure');
              pins.add(
                SavedFormulaPin(
                  id: 'pin-$attempt',
                  payload: snapshot.encode(),
                  createdAt: DateTime(2026),
                ),
              );
            },
            remove: (id) async => pins.removeWhere((p) => p.id == id),
          ),
        ),
      );
      Future<void> open(String source) async {
        await t.tap(find.text('New visualization'));
        await t.pumpAndSettle();
        final text = find.byKey(const ValueKey('visualization-input'));
        await reveal(t, text);
        await t.enterText(text, source);
        final submit = find.byKey(const ValueKey('visualize-submit'));
        await reveal(t, submit);
        await t.tap(submit);
        await t.pumpAndSettle();
      }

      Future<void> back() async {
        await t.pageBack();
        await t.pumpAndSettle();
      }

      final save = find.byKey(const ValueKey('save-chemistry-study'));
      await t.pumpAndSettle();
      await open('Dilution of NaCl');
      final before = find.byKey(const ValueKey('concentration-before'));
      await reveal(t, before);
      await t.enterText(before, '0.5');
      await t.testTextInput.receiveAction(TextInputAction.done);
      await t.pumpAndSettle();
      await reveal(t, save);
      await t.tap(save);
      await t.pumpAndSettle();
      expect(pins, isEmpty);
      expect(
        find.text('Could not save chemistry study. Try again.'),
        findsOneWidget,
      );
      await t.tap(save);
      await t.pumpAndSettle();
      expect(pins.single.chemistrySnapshot!.concentration!.initialMolarity, 2);
      expect(
        find.text('Chemistry study saved to notebook on this device.'),
        findsOneWidget,
      );
      await back();
      await back();
      await t.tap(find.text('Dilution · NaCl'));
      await t.pumpAndSettle();
      await reveal(t, before);
      expect(t.widget<TextField>(before).controller!.text, '0.5');
      await back();
      await open('Composition of H2O');
      final quantity = find.byKey(const ValueKey('composition-quantity'));
      await reveal(t, quantity);
      await t.enterText(quantity, '36.03');
      await t.testTextInput.receiveAction(TextInputAction.done);
      await t.pumpAndSettle();
      await reveal(t, save);
      await t.tap(save);
      await t.pumpAndSettle();
      expect(pins.length, 2);
      expect(pins.last.chemistrySnapshot!.amountUnit, AmountUnit.grams);
      expect(pins.last.chemistrySnapshot!.convertedAmount, closeTo(2, .001));
      await back();
      await back();
      await t.tap(find.text('Composition · H2O'));
      await t.pumpAndSettle();
      await reveal(t, quantity);
      expect(t.widget<TextField>(quantity).controller!.text, '36.03');
      await back();
      final remove = find.descendant(
        of: find.ancestor(
          of: find.text('Composition · H2O'),
          matching: find.byType(ListTile),
        ),
        matching: find.byTooltip('Remove saved visualization'),
      );
      await t.tap(remove);
      await t.pumpAndSettle();
      await t.tap(find.text('Remove'));
      await t.pumpAndSettle();
      expect(pins.single.chemistrySnapshot!.isDilution, true);
      expect(t.takeException(), isNull);
    },
  );
}
