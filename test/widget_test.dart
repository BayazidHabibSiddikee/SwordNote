import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:swordnote/app.dart';
import 'package:swordnote/ui/screens/canvas_screen.dart';

void main() {
  testWidgets('App loads HomeScreen', (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: SwordNoteApp()));
    expect(find.text('SwordNote'), findsOneWidget);
  });

  testWidgets('HomeScreen shows quick actions', (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: SwordNoteApp()));
    expect(find.text('New Note'), findsOneWidget);
    expect(find.text('Math Solver'), findsOneWidget);
    expect(find.text('Chemistry'), findsOneWidget);
    expect(find.text('CAD Sketch'), findsOneWidget);
  });

  testWidgets('Canvas exposes six brush choices and updates selection', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: CanvasScreen())),
    );
    await tester.pump();

    for (final brush in [
      'Pen',
      'Pencil',
      'Marker',
      'Watercolor',
      'Airbrush',
      'Eraser',
    ]) {
      expect(find.text(brush), findsOneWidget);
    }
    expect(find.byIcon(Icons.edit), findsOneWidget);
    expect(find.byIcon(Icons.create), findsOneWidget);
    expect(find.byIcon(Icons.border_color), findsOneWidget);
    expect(find.byIcon(Icons.brush), findsOneWidget);
    expect(find.byIcon(Icons.blur_on), findsOneWidget);
    expect(find.byIcon(Icons.auto_fix_normal), findsOneWidget);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Marker'));
    await tester.pump();
    expect(
      tester
          .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Marker'))
          .selected,
      isTrue,
    );
  });
}
