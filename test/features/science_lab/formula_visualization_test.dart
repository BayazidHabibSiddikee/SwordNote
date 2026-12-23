import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/text_visualization_screen.dart';

void main() {
  testWidgets(
    'recognized weight formula opens real computed result and edits variables',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        const MaterialApp(home: TextVisualizationScreen(initialText: 'F = mg')),
      );
      expect(find.text('Validated input'), findsOneWidget);
      await tester.ensureVisible(
        find.byKey(const ValueKey('visualize-submit')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('visualize-submit')));
      await tester.pumpAndSettle();
      expect(find.text('Weight & gravity'), findsOneWidget);
      expect(find.text('49.05 N'), findsOneWidget);
      final mass = find.byKey(const ValueKey('formula-input-m'));
      await tester.scrollUntilVisible(
        mass,
        180,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.enterText(mass, '10');
      await tester.pumpAndSettle();
      expect(find.text('98.1 N'), findsOneWidget);
      await tester.enterText(mass, '-1');
      await tester.pumpAndSettle();
      expect(
        find.text('No valid result for the current input'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'math expression leads to relationship chart instead of projectile',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: TextVisualizationScreen(initialText: 'y = 1/x'),
        ),
      );
      await tester.ensureVisible(
        find.byKey(const ValueKey('visualize-submit')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('visualize-submit')));
      await tester.pumpAndSettle();
      expect(find.text('Function relationship'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Relationship graph'),
        160,
        scrollable: find.byType(Scrollable).first,
      );
      expect(
        find.textContaining(
          'Undefined, out-of-window, or discontinuous samples',
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );
}
