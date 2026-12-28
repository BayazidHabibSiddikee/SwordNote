import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/text_visualization_screen.dart';

void main() {
  testWidgets('reported sine relation opens an implicit graph without stars', (tester) async {
    tester.view.physicalSize = const Size(360, 760);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MaterialApp(home: TextVisualizationScreen(initialText: 'y = sin(xy)')));
    final submit = find.byKey(const ValueKey('visualize-submit'));
    expect(tester.widget<FilledButton>(submit).onPressed, isNotNull);
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(find.text('Implicit equation'), findsOneWidget);
    expect(find.byKey(const ValueKey('implicit-equation-plot')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('typed values produce a computed visual, not a preset', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 760);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MaterialApp(home: TextVisualizationScreen()));
    final field = find.byKey(const ValueKey('visualization-input'));
    await tester.enterText(field, 'Projectile at 20 m/s at 30°');
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Visualize'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Visualize'));
    await tester.pumpAndSettle();
    expect(find.text('From your text'), findsOneWidget);
    expect(find.text('Projectile motion'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('35.32 m'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('35.32 m'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'recognition text is editable and invalid equations do not animate',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: TextVisualizationScreen(initialText: 'N2 + H2 -> NH3'),
        ),
      );
      final field = find.byKey(const ValueKey('visualization-input'));
      expect(find.text('N2 + H2 -> NH3'), findsWidgets);
      expect(
        tester
            .widget<FilledButton>(
              find.byKey(const ValueKey('visualize-submit')),
            )
            .onPressed,
        isNull,
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Equation is not balanced'), findsOneWidget);
      expect(find.text('From your text'), findsNothing);
      await tester.enterText(field, 'N2 + 3H2 -> 2NH3');
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Visualize'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Visualize'));
      await tester.pumpAndSettle();
      expect(find.text('Conservation of atoms'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('N₂ + 3H₂ → 2NH₃'),
        160,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('N₂ + 3H₂ → 2NH₃'), findsOneWidget);
      expect(find.text('2 → 2'), findsOneWidget);
      expect(find.text('6 → 6'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('multiline recognition lets student choose the exact equation', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: TextVisualizationScreen(
          initialText: 'Notes\nF = mg\nN2 + 3H2 -> 2NH3',
        ),
      ),
    );
    expect(find.byKey(const ValueKey('recognized-line-2')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('recognized-line-3')));
    await tester.pumpAndSettle();
    final field = tester.widget<TextField>(
      find.byKey(const ValueKey('visualization-input')),
    );
    expect(field.controller!.text, 'N2 + 3H2 -> 2NH3');
    expect(
      tester
          .widget<FilledButton>(find.byKey(const ValueKey('visualize-submit')))
          .onPressed,
      isNotNull,
    );
  });

  testWidgets(
    'oversize alternative retains full text, offers exact bounded lines and restores original',
    (tester) async {
      final alternate = 'Physics notes\nx = ${'x' * 600}\nF = mg';
      const original = 'Physics notes\nF = ma';
      await tester.pumpWidget(
        MaterialApp(
          home: TextVisualizationScreen(
            initialText: original,
            recognitionAlternatives: [alternate],
          ),
        ),
      );
      final alternatives = find.byKey(
        const ValueKey('recognition-alternatives'),
      );
      await tester.tap(alternatives);
      await tester.pumpAndSettle();
      final option = find.byKey(const ValueKey('recognition-alternative-0'));
      await tester.ensureVisible(option);
      await tester.tap(option);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Use alternative'));
      await tester.pumpAndSettle();
      final field = find.byKey(const ValueKey('visualization-input'));
      expect(tester.widget<TextField>(field).controller!.text, alternate);
      expect(
        tester
            .widget<FilledButton>(
              find.byKey(const ValueKey('visualize-submit')),
            )
            .onPressed,
        isNull,
      );
      final line = find.byKey(const ValueKey('recognized-line-3'));
      expect((tester.widget<ListTile>(line).title as Text).data, 'F = mg');
      expect(find.byKey(const ValueKey('recognized-line-2')), findsNothing);
      final first = find.byKey(const ValueKey('recognition-original'));
      await tester.ensureVisible(first);
      await tester.tap(first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Use original'));
      await tester.pumpAndSettle();
      expect(
        (tester
                    .widget<ListTile>(
                      find.byKey(const ValueKey('recognized-line-2')),
                    )
                    .title
                as Text)
            .data,
        'F = ma',
      );
      expect(find.byKey(const ValueKey('recognized-line-3')), findsNothing);
      expect(tester.widget<TextField>(field).controller!.text, original);
      expect(tester.takeException(), isNull);
    },
  );
}
