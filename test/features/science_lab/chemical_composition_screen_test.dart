import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/text_visualization_screen.dart';

Future<void> reveal(WidgetTester t, Finder f) async {
  if (f.evaluate().isEmpty) {
    t.state<ScrollableState>(find.byType(Scrollable).first).position.jumpTo(0);
    await t.pumpAndSettle();
    await t.scrollUntilVisible(
      f,
      150,
      scrollable: find.byType(Scrollable).first,
    );
  } else {
    await t.ensureVisible(f);
  }
  await t.pumpAndSettle();
}

void main() {
  testWidgets(
    'compact real formula request opens composition and converts grams to moles and back',
    (t) async {
      t.view.physicalSize = const Size(360, 760);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(
        const MaterialApp(
          home: TextVisualizationScreen(initialText: 'molar mass of Ca(OH)2'),
        ),
      );
      expect(find.text('Validated input'), findsOneWidget);
      final submit = find.byKey(const ValueKey('visualize-submit'));
      await reveal(t, submit);
      await t.tap(submit);
      await t.pumpAndSettle();
      expect(find.text('Chemical composition'), findsOneWidget);
      expect(
        t
            .widget<Text>(find.byKey(const ValueKey('composition-molar-mass')))
            .data,
        '≈ 74.092 g/mol',
      );
      final O = find.byKey(const ValueKey('composition-element-O'));
      await reveal(t, O);
      expect(find.text('O · 2 atoms'), findsOneWidget);
      final quantity = find.byKey(const ValueKey('composition-quantity'));
      await reveal(t, quantity);
      await t.enterText(quantity, '148.184');
      await t.testTextInput.receiveAction(TextInputAction.done);
      await t.pumpAndSettle();
      final result = find.byKey(const ValueKey('composition-result'));
      await reveal(t, result);
      expect(t.widget<Text>(result).data, '≈ 2.0 mol');
      final conversion = find.byKey(const ValueKey('composition-conversion'));
      await reveal(t, conversion);
      await t.tap(conversion);
      await t.pumpAndSettle();
      await t.tap(find.text('Moles → grams').last);
      await t.pumpAndSettle();
      await reveal(t, quantity);
      await t.enterText(quantity, '2');
      await t.testTextInput.receiveAction(TextInputAction.done);
      await t.pumpAndSettle();
      await reveal(t, result);
      expect(t.widget<Text>(result).data, '≈ 148.18 g');
      await reveal(t, quantity);
      await t.enterText(quantity, '-1');
      await t.testTextInput.receiveAction(TextInputAction.done);
      await t.pumpAndSettle();
      await reveal(t, result);
      expect(t.widget<Text>(result).data, 'No valid result');
      await t.pageBack();
      await t.pumpAndSettle();
      expect(find.text('Text to visualize'), findsOneWidget);
      expect(
        t
            .widget<TextField>(
              find.byKey(const ValueKey('visualization-input')),
            )
            .controller!
            .text,
        'molar mass of Ca(OH)2',
      );
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'large-text tablet rejects invalid explicit chemistry request and valid source remains visible',
    (t) async {
      t.view.physicalSize = const Size(800, 1000);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(1.3)),
            child: child!,
          ),
          home: const TextVisualizationScreen(initialText: 'composition of Tc'),
        ),
      );
      final submit = find.byKey(const ValueKey('visualize-submit'));
      await reveal(t, submit);
      expect(t.widget<FilledButton>(submit).onPressed, isNull);
      final input = find.byKey(const ValueKey('visualization-input'));
      await reveal(t, input);
      await t.enterText(input, 'composition of NaCl');
      await t.pumpAndSettle();
      await reveal(t, submit);
      await t.tap(submit);
      await t.pumpAndSettle();
      final mass = find.byKey(const ValueKey('composition-molar-mass'));
      expect(t.widget<Text>(mass).data, '≈ 58.44 g/mol');
      final source = find.text(
        'https://www.ciaaw.org/abridged-atomic-weights.htm',
      );
      await reveal(t, source);
      expect(source, findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
}
