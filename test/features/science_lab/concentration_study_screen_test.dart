import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/text_visualization_screen.dart';

import 'chemical_composition_screen_test.dart' show reveal;

void main() {
  testWidgets(
    'real compact text entry changes units, concentration and curve; invalid volume suppresses result',
    (t) async {
      t.view.physicalSize = const Size(360, 760);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(
        const MaterialApp(
          home: TextVisualizationScreen(initialText: 'Concentration of NaCl'),
        ),
      );
      final submit = find.byKey(const ValueKey('visualize-submit'));
      await reveal(t, submit);
      await t.tap(submit);
      await t.pumpAndSettle();
      expect(find.text('Concentration & dilution'), findsOneWidget);
      final before = find.byKey(const ValueKey('concentration-before'));
      await reveal(t, before);
      await t.enterText(before, '500');
      await t.testTextInput.receiveAction(TextInputAction.done);
      await t.pumpAndSettle();
      final unit = find.byKey(const ValueKey('concentration-before-unit'));
      await reveal(t, unit);
      await t.tap(unit);
      await t.pumpAndSettle();
      await t.tap(find.text('mL').last);
      await t.pumpAndSettle();
      final initial = find.byKey(const ValueKey('concentration-initial'));
      await reveal(t, initial);
      expect(t.widget<Text>(initial).data, 'Initial ≈ 2 mol/L');
      final finalValue = find.byKey(const ValueKey('concentration-final'));
      await reveal(t, finalValue);
      expect(t.widget<Text>(finalValue).data, 'Final ≈ 0.5 mol/L');
      await reveal(t, find.byKey(const ValueKey('concentration-curve')));
      final after = find.byKey(const ValueKey('concentration-after'));
      await reveal(t, after);
      await t.enterText(after, '0.1');
      await t.testTextInput.receiveAction(TextInputAction.done);
      await t.pumpAndSettle();
      final invalid = find.byKey(const ValueKey('concentration-invalid'));
      await reveal(t, invalid);
      expect(t.widget<Text>(invalid).data, contains('Final solution volume'));
      expect(finalValue, findsNothing);
      await t.pageBack();
      await t.pumpAndSettle();
      final input = find.byKey(const ValueKey('visualization-input'));
      await reveal(t, input);
      expect(
        t.widget<TextField>(input).controller!.text,
        'Concentration of NaCl',
      );
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'large text supports amount unit and zero solute without bogus relative bars',
    (t) async {
      t.view.physicalSize = const Size(800, 1000);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(1.4)),
            child: child!,
          ),
          home: const TextVisualizationScreen(
            initialText: 'dilution of C6H12O6',
          ),
        ),
      );
      final submit = find.byKey(const ValueKey('visualize-submit'));
      await reveal(t, submit);
      await t.tap(submit);
      await t.pumpAndSettle();
      final unit = find.byKey(const ValueKey('concentration-amount-unit'));
      await reveal(t, unit);
      await t.tap(unit);
      await t.pumpAndSettle();
      await t.tap(find.text('g').last);
      await t.pumpAndSettle();
      final solute = find.byKey(const ValueKey('concentration-solute'));
      await reveal(t, solute);
      expect(t.widget<Text>(solute).data, contains('1 g'));
      final amount = find.byKey(const ValueKey('concentration-amount'));
      await reveal(t, amount);
      await t.enterText(amount, '0');
      await t.testTextInput.receiveAction(TextInputAction.done);
      await t.pumpAndSettle();
      final zero = find.text(
        'Both concentrations are zero; relative bars are undefined.',
      );
      await reveal(t, zero);
      expect(zero, findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
}
