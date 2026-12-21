import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:swordnote/app.dart';
import 'package:swordnote/providers/model_providers.dart';
import 'package:swordnote/services/model/model_service.dart';
import 'package:swordnote/services/model/models.dart';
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

  testWidgets('Canvas reruns local recognition after writing pauses', (
    tester,
  ) async {
    final model = _FakeModelService();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [modelServiceProvider.overrideWithValue(model)],
        child: const MaterialApp(home: CanvasScreen()),
      ),
    );
    await tester.pump();

    await tester.drag(
      find
          .descendant(
            of: find.byType(InteractiveViewer),
            matching: find.byType(GestureDetector),
          )
          .first,
      const Offset(80, 40),
    );
    await tester.pump(const Duration(milliseconds: 899));
    expect(model.calls, 0);
    await tester.pump(const Duration(milliseconds: 2));
    await tester.pump();

    expect(model.calls, 1);
    expect(find.text('Graph: y = x^2'), findsOneWidget);
  });
}

class _FakeModelService implements ModelService {
  int calls = 0;

  @override
  Future<RecognitionResult> recognizeContent(
    List<List<InkSample>> strokes, {
    required double writingWidth,
    required double writingHeight,
    String preContext = '',
  }) async {
    calls++;
    return const RecognitionResult(text: 'y = x^2');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
