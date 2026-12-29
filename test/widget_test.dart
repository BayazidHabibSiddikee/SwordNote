import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' show SemanticsAction, SemanticsFlag;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:swordnote/app.dart';
import 'package:swordnote/features/science_lab/text_visualization_screen.dart';
import 'package:swordnote/features/science_lab/formula_snapshot.dart';
import 'package:swordnote/features/science_lab/formula_engine.dart';
import 'package:swordnote/features/science_lab/vector_snapshot.dart';
import 'package:swordnote/features/science_lab/chemistry_snapshot.dart';
import 'package:swordnote/features/science_lab/experiment_snapshot.dart';
import 'package:swordnote/providers/model_providers.dart';
import 'package:swordnote/providers/canvas_providers.dart';
import 'package:swordnote/providers/chemistry_providers.dart';
import 'package:swordnote/features/chemistry/pubchem_service.dart';
import 'package:swordnote/features/auth/presentation/account_screen.dart';
import 'package:swordnote/services/model/model_service.dart';
import 'package:swordnote/services/model/models.dart';
import 'package:swordnote/services/model/math_symbol_ocr.dart';
import 'services/model/math_symbol_ocr_test.dart' as math_ocr_fixtures;
import 'package:swordnote/features/subscription/models/subscription_status.dart';
import 'package:swordnote/features/subscription/providers/subscription_providers.dart';
import 'package:swordnote/features/onboarding/data/onboarding_repository.dart';
import 'package:swordnote/features/onboarding/providers/onboarding_providers.dart';
import 'package:swordnote/features/canvas/data/canvas_repository.dart';
import 'package:swordnote/features/canvas/models/canvas_note.dart';
import 'package:swordnote/features/canvas/models/study_content.dart';
import 'package:swordnote/features/study/domain/revision_planner.dart';
import 'package:swordnote/features/projects/domain/study_projects.dart';
import 'package:swordnote/features/sources/domain/study_source.dart';
import 'package:swordnote/features/sources/domain/saved_source_question.dart';
import 'package:swordnote/features/canvas/domain/note_library.dart';
import 'package:swordnote/features/canvas/presentation/selected_ink_preview.dart';
import 'package:swordnote/features/auth/providers/auth_providers.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show User;
import 'package:swordnote/services/api/mathpix_service.dart';
import 'package:swordnote/services/api/math_solver_service.dart';
import 'package:swordnote/services/api/ai_tutor_service.dart';
import 'package:swordnote/ui/screens/canvas_screen.dart';

Future<void> _openStudyTray(WidgetTester tester) async {
  if (find.byKey(const ValueKey('open-study-content')).evaluate().isEmpty) {
    final toggle = find.byKey(const ValueKey('study-tray-toggle'));
    if (toggle.hitTestable().evaluate().isEmpty) {
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
    }
    await tester.tap(toggle);
    await tester.pumpAndSettle();
  }
}

Future<void> _openWritingOptions(WidgetTester tester) async {
  if (find.byTooltip('More writing options').evaluate().isNotEmpty) {
    await tester.tap(find.byKey(const ValueKey('writing-options-toggle')));
    await tester.pumpAndSettle();
  }
}

void main() {
  testWidgets('Landscape notebook preserves ink and reachable controls at 720x360', (tester) async {
    final repository = _FakeCanvasRepository();
    tester.view.physicalSize = const Size(360, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ProviderScope(overrides: [
      modelServiceProvider.overrideWithValue(_FakeModelService(text: 'F = mg')),
      canvasRepositoryProvider.overrideWithValue(repository),
    ], child: const MaterialApp(home: CanvasScreen())));
    await tester.pumpAndSettle();
    final layer = find.byKey(const ValueKey('committed-ink-layer'));
    await tester.dragFrom(tester.getCenter(layer), const Offset(45, 10));
    await tester.pump(const Duration(milliseconds: 901));
    await tester.pumpAndSettle();
    tester.view.physicalSize = const Size(720, 360);
    await tester.pumpAndSettle();
    await _openWritingOptions(tester);
    await _openStudyTray(tester);
    expect(tester.takeException(), isNull);
    expect(tester.getSize(layer).height, greaterThan(70));
    expect(find.byTooltip('Save note').hitTestable(), findsOneWidget);
    await tester.tap(find.byTooltip('Save note'));
    await tester.pumpAndSettle();
    expect(repository.savedNote?.strokes, hasLength(1));
  });

  testWidgets('A distant saved notebook reopens at its writing and can refocus in landscape', (tester) async {
    final repository = _FakeCanvasRepository();
    const distant = CanvasStroke(
      points: [
        CanvasPoint(x: 81000, y: 22000, timestamp: 1),
        CanvasPoint(x: 81042, y: 22020, timestamp: 2),
      ],
      pressures: [1, 1], colorValue: 0xff38bdf8, width: 2,
    );
    repository.savedNote = CanvasNote(
      id: 'distant', title: 'Distant note', strokes: [distant],
      recognizedText: 'F = mg', createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026),
    );
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ProviderScope(overrides: [
      modelServiceProvider.overrideWithValue(_FakeModelService(text: 'F = mg')),
      canvasRepositoryProvider.overrideWithValue(repository),
    ], child: const MaterialApp(home: CanvasScreen(noteId: 'distant'))));
    await tester.pumpAndSettle();
    final viewer = find.byType(InteractiveViewer);
    final controller = tester.widget<InteractiveViewer>(viewer).transformationController!;
    final layer = find.byKey(const ValueKey('committed-ink-layer'));
    Offset sceneCenter() {
      final size = tester.getSize(layer);
      return controller.toScene(Offset(size.width / 2, size.height / 2));
    }
    expect((sceneCenter() - const Offset(81042, 22020)).distance, lessThan(0.01));
    expect(find.text('Saved'), findsOneWidget);
    tester.view.physicalSize = const Size(720, 360);
    await tester.pumpAndSettle();
    controller.value = Matrix4.identity()..scale(2.0, 2.0)..translate(-50000.0, -50000.0);
    await tester.pump();
    expect((sceneCenter() - const Offset(81042, 22020)).distance, greaterThan(1000));
    final locate = find.byKey(const ValueKey('find-notebook-writing'));
    await tester.ensureVisible(locate);
    await tester.pumpAndSettle();
    await tester.tap(locate);
    await tester.pumpAndSettle();
    expect((sceneCenter() - const Offset(81042, 22020)).distance, lessThan(0.01));
    expect(controller.value.getMaxScaleOnAxis(), 1.0);
    expect(find.text('Saved'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('recognize-selected-ink')));
    await tester.pumpAndSettle();
    expect(locate, findsNothing);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Save note'));
    await tester.pumpAndSettle();
    expect(repository.savedNote!.strokes.single.toJson(), distant.toJson());
    expect(tester.takeException(), isNull);
  });

  testWidgets('Idle autosave persists recognized text with ink', (tester) async {
    final repository = _FakeCanvasRepository();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        modelServiceProvider.overrideWithValue(_FakeModelService(text: 'F = mg')),
        canvasRepositoryProvider.overrideWithValue(repository),
      ],
      child: const MaterialApp(home: CanvasScreen()),
    ));
    await tester.pump();
    await tester.dragFrom(const Offset(160, 300), const Offset(80, 30));
    await tester.pump(const Duration(milliseconds: 901));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1900));
    await tester.pumpAndSettle();
    expect(repository.savedNote?.strokes, hasLength(1));
    expect(repository.savedNote?.recognizedText, 'F = mg');
  });

  testWidgets('Slow note write drains newer revision before leaving', (tester) async {
    final repository = _SlowCanvasRepository();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        modelServiceProvider.overrideWithValue(_FakeModelService(text: 'F = mg')),
        canvasRepositoryProvider.overrideWithValue(repository),
      ],
      child: MaterialApp(home: Builder(builder: (context) => Scaffold(
        body: TextButton(onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const CanvasScreen()),
        ), child: const Text('Open note')),
      ))),
    ));
    await tester.tap(find.text('Open note'));
    await tester.pumpAndSettle();
    await tester.dragFrom(const Offset(160, 300), const Offset(80, 30));
    await tester.tap(find.byTooltip('Save note'));
    await tester.pump();
    expect(repository.writes, hasLength(1));
    await tester.dragFrom(const Offset(160, 340), const Offset(80, 30));
    await tester.pump(const Duration(milliseconds: 901));
    await tester.pump();
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.byType(CanvasScreen), findsOneWidget);
    expect(repository.writes, hasLength(1));
    repository.first.complete();
    await tester.pumpAndSettle();
    expect(repository.writes.length, greaterThanOrEqualTo(2));
    expect(repository.savedNote?.strokes, hasLength(2));
    expect(repository.savedNote?.recognizedText, 'F = mg');
    expect(find.text('Open note'), findsOneWidget);
  });

  testWidgets('Background flush saves before idle deadline', (tester) async {
    final repository = _FakeCanvasRepository();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        modelServiceProvider.overrideWithValue(_FakeModelService()),
        canvasRepositoryProvider.overrideWithValue(repository),
      ],
      child: const MaterialApp(home: CanvasScreen()),
    ));
    await tester.pump();
    await tester.dragFrom(const Offset(150, 300), const Offset(70, 20));
    expect(repository.savedNote, isNull);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();
    expect(repository.savedNote?.strokes, hasLength(1));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  });

  testWidgets('Failed save remains dirty and retry preserves all ink', (tester) async {
    final repository = _FailOnceCanvasRepository();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        modelServiceProvider.overrideWithValue(_FakeModelService(text: 'F = mg')),
        canvasRepositoryProvider.overrideWithValue(repository),
      ],
      child: const MaterialApp(home: CanvasScreen()),
    ));
    await tester.pump();
    await tester.dragFrom(const Offset(150, 300), const Offset(70, 20));
    await tester.tap(find.byTooltip('Save note'));
    await tester.pump();
    expect(find.textContaining('Save failed'), findsOneWidget);
    expect(repository.savedNote, isNull);
    await tester.dragFrom(const Offset(150, 340), const Offset(70, 20));
    await tester.pump(const Duration(milliseconds: 901));
    await tester.pump();
    await tester.tap(find.byTooltip('Save note'));
    await tester.pumpAndSettle();
    expect(repository.savedNote?.strokes, hasLength(2));
    expect(repository.savedNote?.recognizedText, 'F = mg');
    expect(find.textContaining('Save failed'), findsNothing);
  });

  testWidgets('Student makes and reopens a saved offline card with original ink', (tester) async {
    final repository = _FakeCanvasRepository();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    Future<void> open([String? id]) async {
      await tester.pumpWidget(ProviderScope(
        key: ValueKey(id ?? 'new'),
        overrides: [
          modelServiceProvider.overrideWithValue(_FakeModelService(text: 'F = mg')),
          canvasRepositoryProvider.overrideWithValue(repository),
        ],
        child: MaterialApp(home: CanvasScreen(noteId: id)),
      ));
      await tester.pumpAndSettle();
    }
    await open();
    await tester.dragFrom(const Offset(150, 300), const Offset(80, 30));
    await tester.pump(const Duration(milliseconds: 901));
    await tester.pump();
    await tester.tap(find.byTooltip('Study cards'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('New study card'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('study-card-question')), 'Weight of 5 kg?');
    await tester.enterText(find.byKey(const ValueKey('study-card-answer')), '49.05 N at 9.81 m/s²');
    await tester.tap(find.text('Save card'));
    await tester.pumpAndSettle();
    final saved=repository.savedNote!;
    expect(saved.strokes, hasLength(1));
    expect(saved.flashcards.single.back, '49.05 N at 9.81 m/s²');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await open(saved.id);
    await tester.tap(find.byTooltip('Study cards'));
    await tester.pumpAndSettle();
    expect(find.text('Weight of 5 kg?'), findsOneWidget);
    await tester.tap(find.text('Start recall practice'));
    await tester.pumpAndSettle();
    expect(find.text('49.05 N at 9.81 m/s²'), findsNothing);
    await tester.tap(find.text('Reveal answer'));
    await tester.pumpAndSettle();
    expect(find.text('49.05 N at 9.81 m/s²'), findsOneWidget);
    await tester.tap(find.text('I recalled it'));
    await tester.pumpAndSettle();
    expect(repository.savedReviews.values.single.progress!.attempts, 1);
    expect(repository.savedReviews.values.single.noteId, saved.id);
    expect(repository.savedNote?.strokes, hasLength(1));
  });

  testWidgets('Notebook pins exact formula state, reopens it and retains ink', (tester) async {
    final repository = _FakeCanvasRepository();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    Future<void> open([String? id]) async {
      await tester.pumpWidget(ProviderScope(
        key: ValueKey(id ?? 'new-note'),
        overrides: [
          modelServiceProvider.overrideWithValue(_FakeModelService(text: 'F = mg')),
          canvasRepositoryProvider.overrideWithValue(repository),
        ],
        child: MaterialApp(home: CanvasScreen(noteId: id)),
      ));
      await tester.pumpAndSettle();
    }
    await open();
    await tester.dragFrom(const Offset(150, 300), const Offset(80, 30));
    await tester.pump(const Duration(milliseconds: 901));
    await tester.pump();
    await tester.tap(find.byTooltip('Visualize recognized text'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('visualize-submit')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('visualize-submit')));
    await tester.pumpAndSettle();
    final mass = find.byKey(const ValueKey('formula-input-m'));
    final gravity = find.byKey(const ValueKey('formula-input-g'));
    await tester.scrollUntilVisible(mass, 180, scrollable: find.byType(Scrollable).first);
    await tester.enterText(mass, '7.125');
    await tester.scrollUntilVisible(gravity, 140, scrollable: find.byType(Scrollable).first);
    await tester.enterText(gravity, '8');
    tester.testTextInput.hide();
    await tester.pumpAndSettle();
    expect(find.text('57 N'), findsOneWidget);
    final dropdown = find.byType(DropdownButtonFormField<String>);
    await tester.scrollUntilVisible(dropdown, 180, scrollable: find.byType(Scrollable).first);
    await tester.tap(dropdown);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gravity (m/s²)').last);
    await tester.pumpAndSettle();
    final range = find.byKey(const ValueKey('formula-domain'));
    await tester.scrollUntilVisible(range, 150, scrollable: find.byType(Scrollable).first);
    tester.widget<RangeSlider>(range).onChanged!(const RangeValues(5, 10));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Save visualization to notebook'));
    await tester.pumpAndSettle();
    expect(repository.savedPins, hasLength(1));
    final saved = repository.savedPins.single.snapshot!;
    expect(saved.values, {'m': 7.125, 'g': 8.0});
    expect(saved.axis, 'g');
    expect(saved.domainMin, 5);
    expect(saved.domainMax, 10);
    final stored = repository.savedNote!;
    expect(stored.strokes, hasLength(1));
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    await open(stored.id);
    await tester.tap(find.byTooltip('Saved visualizations'));
    await tester.pumpAndSettle();
    expect(find.text('F = mg'), findsOneWidget);
    await tester.tap(find.text('F = mg'));
    await tester.pumpAndSettle();
    expect(find.text('57 N'), findsOneWidget);
    await tester.scrollUntilVisible(range, 180, scrollable: find.byType(Scrollable).first);
    expect(tester.widget<RangeSlider>(range).values, const RangeValues(5, 10));
    expect(tester.widget<RangeSlider>(range).min, 1.62);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Remove saved visualization'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    expect(repository.savedPins, isEmpty);
    expect(repository.savedNote?.strokes, hasLength(1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Notebook saves and reopens edited vector components without changing ink', (tester) async {
    final repository = _FakeCanvasRepository();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    Future<void> open([String? id]) async {
      await tester.pumpWidget(ProviderScope(
        key: ValueKey(id ?? 'new-vector-note'),
        overrides: [
          modelServiceProvider.overrideWithValue(_FakeModelService(text: 'Vectors (3, 4) + (-1, 2)')),
          canvasRepositoryProvider.overrideWithValue(repository),
        ],
        child: MaterialApp(home: CanvasScreen(noteId: id)),
      ));
      await tester.pumpAndSettle();
    }
    Future<void> reveal(Finder target) async {
      if (target.evaluate().isEmpty) {
        tester.state<ScrollableState>(find.byType(Scrollable).first).position.jumpTo(0);
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(target, 150, scrollable: find.byType(Scrollable).first);
      } else {
        await tester.ensureVisible(target);
      }
      await tester.pumpAndSettle();
    }
    await open();
    await tester.dragFrom(const Offset(150, 300), const Offset(80, 30));
    await tester.pump(const Duration(milliseconds: 901));
    await tester.pump();
    await tester.tap(find.byTooltip('Visualize recognized text'));
    await tester.pumpAndSettle();
    final submit = find.byKey(const ValueKey('visualize-submit'));
    await reveal(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    final bx = find.byKey(const ValueKey('vector-component-2'));
    await reveal(bx);
    await tester.enterText(bx, '5');
    tester.testTextInput.hide();
    await tester.pumpAndSettle();
    final save = find.byKey(const ValueKey('save-vector-study'));
    await reveal(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(repository.savedPins.single.vectorSnapshot!.model.sumX, 8);
    expect(repository.savedPins.single.vectorSnapshot!.source, 'Vectors (3, 4) + (-1, 2)');
    final note = repository.savedNote!;
    expect(note.strokes.length, 1);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    await open(note.id);
    await tester.tap(find.byTooltip('Saved visualizations'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cartesian vector study'));
    await tester.pumpAndSettle();
    await reveal(bx);
    expect(tester.widget<TextField>(bx).controller!.text, '5.0');
    final sum = find.byKey(const ValueKey('vector-sum'));
    await reveal(sum);
    expect(tester.widget<SelectableText>(sum).data, '(8, 6)');
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Remove saved visualization'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    expect(repository.savedPins, isEmpty);
    expect(repository.savedNote!.strokes.length, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Recognized chemistry note saves worksheet alongside unchanged ink', (tester) async {
    final repository = _FakeCanvasRepository();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        modelServiceProvider.overrideWithValue(_FakeModelService(text: 'Dilution of NaCl')),
        canvasRepositoryProvider.overrideWithValue(repository),
      ],
      child: const MaterialApp(home: CanvasScreen()),
    ));
    await tester.pumpAndSettle();
    await tester.dragFrom(const Offset(150, 300), const Offset(80, 30));
    await tester.pump(const Duration(milliseconds: 901));
    await tester.pump();
    await tester.tap(find.byTooltip('Visualize recognized text'));
    await tester.pumpAndSettle();
    final submit = find.byKey(const ValueKey('visualize-submit'));
    await tester.ensureVisible(submit);
    await tester.pumpAndSettle();
    await tester.tap(submit);
    await tester.pumpAndSettle();
    final save = find.byKey(const ValueKey('save-chemistry-study'));
    await tester.scrollUntilVisible(save, 150, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(repository.savedPins.single.chemistrySnapshot!.source, 'Dilution of NaCl');
    expect(repository.savedPins.single.chemistrySnapshot!.concentration!.finalMolarity, 0.5);
    expect(repository.savedNote!.strokes.length, 1);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Saved visualizations'));
    await tester.pumpAndSettle();
    expect(find.text('Dilution · NaCl'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Recognized diffusion saves experiment alongside unchanged ink', (tester) async {
    final repository = _FakeCanvasRepository();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        modelServiceProvider.overrideWithValue(_FakeModelService(text: 'Diffusion: left 80, right 20 mmol/L')),
        canvasRepositoryProvider.overrideWithValue(repository),
      ],
      child: const MaterialApp(home: CanvasScreen()),
    ));
    await tester.pumpAndSettle();
    await tester.dragFrom(const Offset(150, 300), const Offset(80, 30));
    await tester.pump(const Duration(milliseconds: 901));
    await tester.pump();
    await tester.tap(find.byTooltip('Visualize recognized text'));
    await tester.pumpAndSettle();
    final submit = find.byKey(const ValueKey('visualize-submit'));
    await tester.ensureVisible(submit);
    await tester.pumpAndSettle();
    await tester.tap(submit);
    await tester.pumpAndSettle();
    final save = find.byKey(const ValueKey('save-experiment-study'));
    await tester.ensureVisible(save);
    await tester.pumpAndSettle();
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(repository.savedPins.single.experimentSnapshot!.diffusion!.left, 80);
    expect(repository.savedNote!.strokes.length, 1);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Saved visualizations'));
    await tester.pumpAndSettle();
    expect(find.text('Diffusion experiment'), findsOneWidget);
    await tester.tap(find.text('Create study report'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('report-reflection')), 'Concentration gradient decreases.');
    tester.testTextInput.hide();
    await tester.pumpAndSettle();
    final addReport = find.byKey(const ValueKey('save-study-report'));
    await tester.ensureVisible(addReport);
    await tester.tap(addReport);
    await tester.pumpAndSettle();
    final section = repository.savedStudy.values.single.sections.single;
    expect(section.title, 'Diffusion study');
    expect(section.text, contains('Conserved total solute: 100.0 mmol'));
    expect(section.text, endsWith('Concentration gradient decreases.'));
    expect(repository.savedNote!.strokes.length, 1);
    expect(repository.savedPins.length, 1);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await _openStudyTray(tester);
    final typed = find.byKey(const ValueKey('open-study-content'));
    await tester.ensureVisible(typed);
    await tester.tap(typed);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Export selected study text'));
    await tester.pumpAndSettle();
    final check = find.byKey(const ValueKey('export-section-0'));
    await tester.ensureVisible(check);
    await tester.tap(check);
    await tester.pumpAndSettle();
    final preview = find.text('Preview selected text');
    await tester.ensureVisible(preview);
    await tester.tap(preview);
    await tester.pumpAndSettle();
    final rendered = find.byKey(const ValueKey('export-preview-text'));
    await tester.ensureVisible(rendered);
    expect(tester.widget<SelectableText>(rendered).data, contains('Concentration gradient decreases.'));
    await tester.pageBack();
    await tester.pumpAndSettle();
    final field = find.byKey(const ValueKey('study-section-text-0'));
    await tester.scrollUntilVisible(field, 150, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    final controller = tester.widget<TextField>(field).controller!;
    const selected = 'Conserved total solute: 100.0 mmol';
    final start = controller.text.indexOf(selected);
    controller.selection = TextSelection(baseOffset: start, extentOffset: start + selected.length);
    final recall = find.byKey(const ValueKey('recall-typed-section-0'));
    await tester.scrollUntilVisible(recall, 150, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    await tester.ensureVisible(recall);
    await tester.pumpAndSettle();
    await tester.tap(recall);
    await tester.pumpAndSettle();
    final answer = find.byKey(const ValueKey('excerpt-answer'));
    await tester.ensureVisible(answer);
    expect(tester.widget<SelectableText>(answer).data, selected);
    final question = find.byKey(const ValueKey('excerpt-question'));
    await tester.ensureVisible(question);
    await tester.enterText(question, 'How much total solute is conserved?');
    tester.testTextInput.hide();
    await tester.pumpAndSettle();
    final saveCard = find.byKey(const ValueKey('save-excerpt-card'));
    await tester.ensureVisible(saveCard);
    await tester.tap(saveCard);
    await tester.pumpAndSettle();
    expect(repository.savedNote!.flashcards.single.back, selected);
    expect(repository.savedStudy.values.single.sections.single.text, section.text);
    expect(repository.savedNote!.strokes.length, 1);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Study cards'));
    await tester.pumpAndSettle();
    expect(find.text('How much total solute is conserved?'), findsOneWidget);
    await tester.tap(find.text('Start recall practice'));
    await tester.pumpAndSettle();
    expect(find.text(selected), findsNothing);
    await tester.tap(find.text('Reveal answer'));
    await tester.pumpAndSettle();
    expect(find.text(selected), findsOneWidget);
    await tester.tap(find.text('I recalled it'));
    await tester.pumpAndSettle();
    expect(repository.savedReviews.values.single.progress!.attempts, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Mixed note saves typed sections and explicit subjects without overwriting ink', (tester) async {
    final repository = _FakeCanvasRepository();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    Future<void> open([String? id]) async {
      await tester.pumpWidget(ProviderScope(
        key: ValueKey(id ?? 'new-study-note'),
        overrides: [
          modelServiceProvider.overrideWithValue(_FakeModelService(text: 'F = mg')),
          canvasRepositoryProvider.overrideWithValue(repository),
        ],
        child: MaterialApp(home: CanvasScreen(noteId: id)),
      ));
      await tester.pumpAndSettle();
    }
    await open();
    await tester.dragFrom(const Offset(150, 300), const Offset(80, 30));
    await tester.pump(const Duration(milliseconds: 901));
    await tester.pump();
    await _openStudyTray(tester);
    await tester.ensureVisible(find.byKey(const ValueKey('open-study-content')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('open-study-content')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Physics'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('History'));
    await tester.pumpAndSettle();
    final add=find.byKey(const ValueKey('add-study-section'));
    await tester.scrollUntilVisible(add,180,scrollable:find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    await tester.tap(add);
    await tester.pumpAndSettle();
    final title=find.byKey(const ValueKey('study-section-title-0'));
    final text=find.byKey(const ValueKey('study-section-text-0'));
    await tester.scrollUntilVisible(title,160,scrollable:find.byType(Scrollable).first);
    await tester.enterText(title,'History of measurement');
    await tester.scrollUntilVisible(text,140,scrollable:find.byType(Scrollable).first);
    await tester.enterText(text,'F=mg');
    tester.testTextInput.hide();
    await tester.pump(const Duration(milliseconds:1900));
    await tester.pumpAndSettle();
    final base=repository.savedNote!;
    final saved=(await repository.getById(base.id))!;
    expect(saved.strokes,hasLength(1));
    expect(saved.recognizedText,'F = mg');
    expect(saved.studyContent.sections.single.title,'History of measurement');
    expect(saved.studyContent.sections.single.text,'F=mg');
    expect(saved.studyContent.subjects,['Physics','History']);
    expect(filterNotes([saved],query:'measurement',subjectLabel:'History'),[saved]);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await open(base.id);
    await _openStudyTray(tester);
    await tester.ensureVisible(find.byKey(const ValueKey('open-study-content')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('open-study-content')));
    await tester.pumpAndSettle();
    expect(find.text('Physics'),findsOneWidget);
    expect(find.text('History'),findsOneWidget);
    await tester.scrollUntilVisible(text,180,scrollable:find.byType(Scrollable).first);
    expect(tester.widget<TextField>(text).controller!.text,'F=mg');
    await tester.scrollUntilVisible(find.text('Visualize typed text'),160,scrollable:find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Visualize typed text'));
    await tester.pumpAndSettle();
    expect(find.text('Validated input'),findsOneWidget);
    expect(tester.takeException(),isNull);
  });

  testWidgets('Notebook connects to another note and opens its backlink', (tester) async {
    final now = DateTime(2026);
    final repository = _ListCanvasRepository([
      CanvasNote(id:'a',title:'Vectors',strokes:const [],createdAt:now,updatedAt:now),
      CanvasNote(id:'b',title:'Forces',strokes:const [],createdAt:now,updatedAt:now),
    ]);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ProviderScope(overrides:[
      modelServiceProvider.overrideWithValue(_FakeModelService()),
      canvasRepositoryProvider.overrideWithValue(repository),
    ],child:const MaterialApp(home:CanvasScreen(noteId:'a'))));
    await tester.pumpAndSettle();
    await _openStudyTray(tester);
    final button=find.byKey(const ValueKey('open-connected-notes'));
    await _openStudyTray(tester);
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    await tester.tap(button);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Connect a notebook'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Forces'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Applies to'));
    await tester.pumpAndSettle();
    expect(find.text('Outgoing links'),findsOneWidget);
    await tester.tap(find.text('Forces'));
    await tester.pumpAndSettle();
    expect(repository.lastOpened,'b');
    expect(find.text('Forces'),findsOneWidget);
    await _openStudyTray(tester);
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.text('Backlinks'),findsOneWidget);
    expect(find.text('Application of'),findsOneWidget);
    expect(repository.notes.map((n)=>n.id).toSet(),{'a','b'});
    expect(tester.takeException(),isNull);
  });

  testWidgets('Notebook saves real source and exact citation into typed sections', (tester) async {
    final repository=_FakeCanvasRepository();
    tester.view.physicalSize=const Size(390,844);
    tester.view.devicePixelRatio=1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ProviderScope(overrides:[
      modelServiceProvider.overrideWithValue(_FakeModelService(text:'F = mg')),
      canvasRepositoryProvider.overrideWithValue(repository),
    ],child:const MaterialApp(home:CanvasScreen())));
    await tester.pumpAndSettle();
    await tester.dragFrom(const Offset(150,300),const Offset(80,30));
    await tester.pump(const Duration(milliseconds:901));
    await tester.pump();
    await _openStudyTray(tester);
    await tester.ensureVisible(find.byKey(const ValueKey('open-reading-sources')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('open-reading-sources')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Paste source text'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('source-title')),'Physics lecture');
    await tester.enterText(find.byKey(const ValueKey('source-body')),'Chapter 1\nF = mg\nEnd');
    tester.testTextInput.hide();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save source'));
    await tester.pumpAndSettle();
    final source=repository.savedSources.single;
    await tester.tap(find.text('Physics lecture'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('source-line-2')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('annotation-comment')),'Study the weight formula');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save annotation'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Annotations (1)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add citation to typed notes'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add citation to typed notes'));
    await tester.pumpAndSettle();
    final saved=repository.savedStudy[source.noteId]!;
    expect(saved.sections,hasLength(1));
    expect(saved.sections.single.text,contains('Line 2'));
    expect(saved.sections.single.text,contains(source.draft.digest));
    expect(saved.sections.single.text,contains('F = mg'));
    expect(repository.savedNote?.strokes,hasLength(1));
    expect(repository.savedNote?.recognizedText,'F = mg');
    expect(tester.takeException(),isNull);
  });

  for (final switchProfile in [false, true]) {
    testWidgets('PDF question notebook flow ${switchProfile ? 'rejects changed profile' : 'saves and reopens'}', (tester) async {
      final users = StreamController<User?>();
      final repository = _FakeCanvasRepository();
      addTearDown(users.close);
      tester.view.physicalSize = const Size(390,844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(ProviderScope(overrides: [
        authUserProvider.overrideWith((_) => users.stream),
        modelServiceProvider.overrideWithValue(_FakeModelService(text: 'F=mg')),
        canvasRepositoryProvider.overrideWithValue(repository),
      ], child: const MaterialApp(home: CanvasScreen())));
      users.add(null); await tester.pump();
      await tester.dragFrom(const Offset(100,310), const Offset(60,25));
      await tester.pump(const Duration(milliseconds:901));
      await tester.pump();
      await tester.tap(find.byTooltip('Save note'));
      await tester.pumpAndSettle();
      final noteId = repository.savedNote!.id;
      final source = await repository.addReadingSource(noteId, null,
        StudySourceDraft.fromPdfPage(filename: 'exam.pdf', page: 1, pageCount: 1,
          pdfDigest: 'a' * 64, extractedText: 'solve 2x+3=x+7'));
      await _openStudyTray(tester);
      final reading = find.byKey(const ValueKey('open-reading-sources'));
      await tester.ensureVisible(reading); await tester.tap(reading); await tester.pumpAndSettle();
      await tester.tap(find.text(source.draft.title)); await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('source-study-question'))); await tester.pumpAndSettle();
      await tester.tap(find.text('Review question')); await tester.pumpAndSettle();
      final save = find.byKey(const ValueKey('save-source-question'));
      await tester.ensureVisible(save);
      if (switchProfile) {
        users.add(const User(id:'different-profile',appMetadata:{},userMetadata:{},aud:'authenticated',createdAt:'2026-12-25'));
        await tester.pumpAndSettle();
      }
      await tester.tap(save); await tester.pumpAndSettle();
      if (switchProfile) {
        expect(repository.savedQuestionWrites, 0);
        expect(find.textContaining('Question not saved'), findsOneWidget);
      } else {
        expect(repository.savedQuestionWrites, 1);
        expect(repository.savedStudy[noteId]!.sections.single.question!.quote, 'solve 2x+3=x+7');
        await tester.pageBack(); await tester.pumpAndSettle();
        await tester.pageBack(); await tester.pumpAndSettle();
        await tester.pageBack(); await tester.pumpAndSettle();
        await _openStudyTray(tester);
        final typed = find.byKey(const ValueKey('open-study-content'));
        await tester.ensureVisible(typed); await tester.tap(typed); await tester.pumpAndSettle();
        final reopen = find.byKey(const ValueKey('reopen-source-question-0'));
        if (reopen.evaluate().isEmpty) await tester.scrollUntilVisible(reopen, 130, scrollable: find.byType(Scrollable).first);
        await tester.ensureVisible(reopen); await tester.pumpAndSettle();
        await tester.tap(reopen); await tester.pumpAndSettle();
        expect(tester.widget<TextField>(find.byKey(const ValueKey('visualization-input'))).controller!.text, 'solve 2x+3=x+7');
        expect(find.byKey(const ValueKey('solve-root-0')), findsNothing);
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Dense visible committed ink is not repainted by active pen motion', (tester) async {
    final repository = _FakeCanvasRepository();
    final dense = CanvasStroke(
      points: List.generate(15000,(i)=>CanvasPoint(x:49940.0+(i%120),y:49940.0+((i~/120)%120),timestamp:i+1)),
      pressures: List.filled(15000,0.8), colorValue: 0xff38bdf8, width: 2,
    );
    repository.savedNote=CanvasNote(id:'dense',title:'Dense note',strokes:[dense],recognizedText:'F = mg',
      createdAt:DateTime.utc(2026),updatedAt:DateTime.utc(2026));
    tester.view.physicalSize=const Size(390,844);
    tester.view.devicePixelRatio=1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ProviderScope(overrides:[
      modelServiceProvider.overrideWithValue(_FakeModelService()),
      canvasRepositoryProvider.overrideWithValue(repository),
    ],child:const MaterialApp(home:CanvasScreen(noteId:'dense'))));
    await tester.pumpAndSettle();
    final committedKey=find.byKey(const ValueKey('committed-ink-layer'));
    final activeKey=find.byKey(const ValueKey('active-ink-layer'));
    final committed=tester.renderObject<RenderRepaintBoundary>(committedKey);
    final active=tester.renderObject<RenderRepaintBoundary>(activeKey);
    int paints(RenderRepaintBoundary b)=>b.debugSymmetricPaintCount+b.debugAsymmetricPaintCount;
    StrokePainter painter(Finder layer)=>tester.widget<CustomPaint>(
      find.descendant(of:layer,matching:find.byType(CustomPaint))).painter! as StrokePainter;
    expect(committed.size.width,lessThan(400));
    expect(committed.size.height,lessThan(844));
    expect(painter(committedKey).strokes.single.points.length,15000);
    expect(painter(activeKey).strokes,isEmpty);
    final beforeCommitted=paints(committed), beforeActive=paints(active);
    final center=tester.getCenter(find.byType(InteractiveViewer));
    final gesture=await tester.startGesture(center+const Offset(-60,-30));
    await gesture.moveBy(const Offset(25,0)); await tester.pump();
    for(var i=0;i<6;i++){
      await gesture.moveBy(const Offset(5,3)); await tester.pump();
      expect(paints(committed),beforeCommitted);
    }
    expect(paints(active),greaterThan(beforeActive));
    expect(painter(activeKey).currentPoints.length,greaterThan(2));
    await gesture.up(); await tester.pump();
    expect(paints(committed),greaterThan(beforeCommitted));
    expect(painter(committedKey).strokes,hasLength(2));
    expect(painter(activeKey).currentPoints,isEmpty);
    await tester.tap(find.byTooltip('Save note')); await tester.pumpAndSettle();
    expect(repository.savedNote!.strokes.first.toJson(),dense.toJson());
    final written=repository.savedNote!.strokes.last;
    expect(written.points.length,greaterThan(2));
    expect(written.pressures.length,written.points.length);
    expect(written.points.map((p)=>p.timestamp).toSet().length,written.points.length);
    final afterCommit=paints(committed);
    await tester.tap(find.byTooltip('Undo stroke edit')); await tester.pumpAndSettle();
    expect(paints(committed),greaterThan(afterCommit));
    expect(painter(committedKey).strokes,hasLength(1));
    await tester.tap(find.byTooltip('Redo stroke edit')); await tester.pumpAndSettle();
    expect(painter(committedKey).strokes,hasLength(2));
    // Transform changes must invalidate the committed viewport too.
    final viewport=tester.widget<InteractiveViewer>(find.byType(InteractiveViewer)).transformationController!;
    final beforePan=paints(committed);
    viewport.value=viewport.value.clone()..translate(30.0,10.0);
    await tester.pump();
    expect(paints(committed),greaterThan(beforePan));
    expect(tester.takeException(),isNull);
    await tester.pumpWidget(const SizedBox.shrink()); await tester.pump();
  });

  testWidgets('Ink palette has named selected semantic buttons', (tester) async {
    tester.view.physicalSize=const Size(390,844);
    tester.view.devicePixelRatio=1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final semantics=tester.ensureSemantics();
    try {
      await tester.pumpWidget(ProviderScope(overrides:[
        modelServiceProvider.overrideWithValue(_FakeModelService()),
        canvasRepositoryProvider.overrideWithValue(_FakeCanvasRepository()),
      ],child:const MaterialApp(home:CanvasScreen())));
      await tester.pumpAndSettle();
    await _openWritingOptions(tester);
      Finder color(String name)=>find.byWidgetPredicate((w)=>w is Semantics&&w.properties.label=='Ink color $name');
      final blue=color('Sky blue'), red=color('Red');
      await tester.ensureVisible(blue);await tester.pumpAndSettle();
      expect(tester.getSemantics(blue).getSemanticsData().hasFlag(SemanticsFlag.isSelected),isTrue);
      await tester.ensureVisible(red);await tester.pumpAndSettle();
      final node=tester.getSemantics(red);
      expect(node.getSemanticsData().hasAction(SemanticsAction.tap),isTrue);
      tester.binding.pipelineOwner.semanticsOwner!.performAction(node.id,SemanticsAction.tap);
      await tester.pumpAndSettle();
      expect(tester.getSemantics(red).getSemanticsData().hasFlag(SemanticsFlag.isSelected),isTrue);
      final active=tester.widget<CustomPaint>(find.descendant(of:find.byKey(const ValueKey('active-ink-layer')),matching:find.byType(CustomPaint))).painter! as StrokePainter;
      expect(active.currentColor,const Color(0xFFF87171));
      expect(tester.takeException(),isNull);
      await tester.pumpWidget(const SizedBox());await tester.pumpAndSettle();
    } finally {
      semantics.dispose();
    }
  });

  testWidgets('Canvas grid can be hidden and shown', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          modelServiceProvider.overrideWithValue(_FakeModelService()),
          canvasRepositoryProvider.overrideWithValue(_FakeCanvasRepository()),
        ],
        child: const MaterialApp(home: CanvasScreen()),
      ),
    );
    await tester.pump();

    StrokePainter painter() => tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((paint) => paint.painter)
        .whereType<StrokePainter>()
        .first;

    expect(painter().drawGrid, isTrue);
    await _openWritingOptions(tester);
    await tester.ensureVisible(find.byTooltip('Hide canvas grid'));
    await tester.tap(find.byTooltip('Hide canvas grid'));
    await tester.pump();
    expect(painter().drawGrid, isFalse);
    await tester.tap(find.byTooltip('Show canvas grid'));
    await tester.pump();
    expect(painter().drawGrid, isTrue);
  });

  testWidgets('App loads HomeScreen', (WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          onboardingRepositoryProvider.overrideWithValue(
            _FakeOnboardingRepository(completed: true),
          ),
        ],
        child: const SwordNoteApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('SwordNote'), findsOneWidget);
  });

  testWidgets('First launch shows intro and completes after three pages', (
    tester,
  ) async {
    final onboarding = _FakeOnboardingRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [onboardingRepositoryProvider.overrideWithValue(onboarding)],
        child: const SwordNoteApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Write it your way.'), findsOneWidget);
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Your notes can do more.'), findsOneWidget);
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Study with your notes.'), findsOneWidget);
    await tester.tap(find.text('Get started'));
    await tester.pumpAndSettle();

    expect(onboarding.completed, isTrue);
    expect(find.text('New Note'), findsOneWidget);
  });

  testWidgets('Skip intro also completes onboarding', (tester) async {
    final onboarding = _FakeOnboardingRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [onboardingRepositoryProvider.overrideWithValue(onboarding)],
        child: const SwordNoteApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Skip intro'));
    await tester.pumpAndSettle();

    expect(onboarding.completed, isTrue);
    expect(find.text('New Note'), findsOneWidget);
  });

  testWidgets('Account explains when Supabase config is missing', (
    tester,
  ) async {
    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: AccountScreen())),
    );
    expect(find.text('Account access is not configured'), findsOneWidget);
    expect(find.textContaining('continue to work offline'), findsOneWidget);
  });

  testWidgets('HomeScreen shows quick actions', (WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          onboardingRepositoryProvider.overrideWithValue(
            _FakeOnboardingRepository(completed: true),
          ),
        ],
        child: const SwordNoteApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('New Note'), findsOneWidget);
    expect(find.text('Practice examples'), findsOneWidget);
    expect(
      find.text('School to undergraduate · hints and worked solutions'),
      findsOneWidget,
    );
    expect(find.text('Math Solver'), findsNothing);
    await tester.tap(find.text('Practice examples'));
    await tester.pumpAndSettle();
    expect(find.text('Textbook-style examples'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    final moreTools = find.byKey(const ValueKey('home-more-study-tools'));
    await tester.ensureVisible(moreTools);
    await tester.pumpAndSettle();
    expect(moreTools.hitTestable(), findsOneWidget);
    await tester.tap(moreTools);
    await tester.pumpAndSettle();
    expect(find.text('Math Solver'), findsOneWidget);
    expect(find.text('Chemistry'), findsOneWidget);
    expect(find.text('CAD Sketch'), findsOneWidget);
    expect(find.text('Science Lab'), findsOneWidget);
    final scienceLab = find.text('Science Lab');
    await tester.ensureVisible(scienceLab);
    await tester.pumpAndSettle();
    expect(scienceLab.hitTestable(), findsOneWidget);
    await tester.tap(scienceLab);
    await tester.pumpAndSettle();
    expect(find.text('Projectile motion'), findsOneWidget);
  });

  testWidgets('Student shell tabs work on compact phone and preserve composer text', (tester) async {
    tester.view.physicalSize = const Size(360, 760);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        onboardingRepositoryProvider.overrideWithValue(_FakeOnboardingRepository(completed: true)),
        savedNotesProvider.overrideWith((ref) async => const <CanvasNote>[]),
      ],
      child: const SwordNoteApp(),
    ));
    await tester.pumpAndSettle();
    expect(find.byType(NavigationBar), findsOneWidget);
    await tester.tap(find.widgetWithText(NavigationDestination, 'Visualize'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('visualization-input')), 'Projectile at 20 m/s at 30°');
    tester.testTextInput.hide();
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(NavigationDestination, 'Notes'));
    await tester.pumpAndSettle();
    expect(find.text('Your saved notes will appear here.'), findsOneWidget);
    await tester.tap(find.widgetWithText(NavigationDestination, 'Visualize'));
    await tester.pumpAndSettle();
    expect(find.text('Projectile at 20 m/s at 30°'), findsWidgets);
    await tester.tap(find.widgetWithText(NavigationDestination, 'Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Your workspace'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('SwordNote'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Student shell uses rail on a wide tablet', (tester) async {
    tester.view.physicalSize = const Size(1024, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        onboardingRepositoryProvider.overrideWithValue(_FakeOnboardingRepository(completed: true)),
        savedNotesProvider.overrideWith((ref) async => const <CanvasNote>[]),
      ],
      child: const SwordNoteApp(),
    ));
    await tester.pumpAndSettle();
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    await tester.tap(find.text('Visualize').last);
    await tester.pumpAndSettle();
    final field = find.byKey(const ValueKey('visualization-input'));
    expect(field, findsOneWidget);
    await tester.enterText(field, 'N2 + 3H2 -> 2NH3');
    tester.testTextInput.hide();
    await tester.pumpAndSettle();
    tester.view.physicalSize = const Size(390, 844);
    await tester.pumpAndSettle();
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('N2 + 3H2 -> 2NH3'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Home and note library use actual records, search, and reopen the correct note', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio=1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final older=CanvasNote(id:'chem',title:'Molecular bonds',strokes:const [],
      recognizedText:'CO2',createdAt:DateTime.utc(2026,12,20),updatedAt:DateTime.utc(2026,12,21));
    final latest=CanvasNote(id:'weight',title:'Weight and force',strokes:const [],
      recognizedText:'F = mg',createdAt:DateTime.utc(2026,12,20),updatedAt:DateTime.utc(2026,12,23));
    final repository=_ListCanvasRepository([older,latest]);
    await tester.pumpWidget(ProviderScope(
      overrides:[
        onboardingRepositoryProvider.overrideWithValue(_FakeOnboardingRepository(completed:true)),
        canvasRepositoryProvider.overrideWithValue(repository),
      ],
      child:const SwordNoteApp(),
    ));
    await tester.pumpAndSettle();
    expect(find.text('CONTINUE NOTE'),findsOneWidget);
    expect(find.text('Weight and force'),findsWidgets);
    expect(find.text('Projectile motion'),findsNothing);
    await tester.tap(find.widgetWithText(NavigationDestination,'Notes'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('note-search')),'CO2');
    tester.testTextInput.hide();
    await tester.pumpAndSettle();
    expect(find.text('Molecular bonds'),findsOneWidget);
    expect(find.text('Weight and force'),findsNothing);
    await tester.tap(find.text('Molecular bonds'));
    await tester.pumpAndSettle();
    expect(repository.lastOpened,'chem');
    expect(find.text('Molecular bonds'),findsOneWidget);
    expect(find.text('CO2'),findsOneWidget);
    expect(tester.takeException(),isNull);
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

    await _openWritingOptions(tester);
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
    expect(find.byIcon(Icons.edit), findsWidgets);
    expect(find.byIcon(Icons.create), findsOneWidget);
    expect(find.byIcon(Icons.border_color), findsOneWidget);
    expect(find.byIcon(Icons.brush), findsOneWidget);
    expect(find.byIcon(Icons.blur_on), findsOneWidget);
    expect(find.byIcon(Icons.auto_fix_normal), findsWidgets);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Marker'));
    await tester.pump();
    expect(
      tester
          .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Marker'))
          .selected,
      isTrue,
    );
    final widthSlider = find.byKey(const ValueKey('strokeWidthSlider'));
    expect(tester.widget<Slider>(widthSlider).min, 0.5);
    expect(tester.widget<Slider>(widthSlider).max, 30);
    expect(tester.widget<Slider>(widthSlider).divisions, 59);

    await tester.ensureVisible(find.widgetWithText(ChoiceChip, 'Watercolor'));
    await tester.tap(find.widgetWithText(ChoiceChip, 'Watercolor'));
    await tester.pump();
    final opacitySlider = find.byKey(const ValueKey('brushOpacitySlider'));
    expect(opacitySlider, findsOneWidget);
    expect(tester.widget<Slider>(opacitySlider).value, 1);
    expect(tester.widget<Slider>(opacitySlider).min, 0.1);
    expect(tester.widget<Slider>(opacitySlider).max, 1);
    await tester.ensureVisible(opacitySlider);
    await tester.drag(opacitySlider, const Offset(-35, 0));
    await tester.pump();
    expect(tester.widget<Slider>(opacitySlider).value, lessThan(1));
    await tester.ensureVisible(find.widgetWithText(ChoiceChip, 'Pen'));
    await tester.tap(find.widgetWithText(ChoiceChip, 'Pen'));
    await tester.pump();
    expect(opacitySlider, findsNothing);
  });

  testWidgets('Stationary pen dot is recognized, saved and undoable', (tester) async {
    final model = _FakeModelService(text:'y = 0.5x');
    final repository = _FakeCanvasRepository();
    tester.view.physicalSize = const Size(390,844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    Widget host({String? noteId}) => ProviderScope(overrides:[
      modelServiceProvider.overrideWithValue(model),
      canvasRepositoryProvider.overrideWithValue(repository),
    ],child:MaterialApp(home:CanvasScreen(noteId:noteId)));
    await tester.pumpWidget(host());
    await tester.pump();
    await tester.tapAt(const Offset(195,300));
    await tester.pump(const Duration(milliseconds:901));
    await tester.pump();
    expect(model.calls,1);
    expect(model.lastStrokes!.single,hasLength(1));
    final sample = model.lastStrokes!.single.single;
    expect(sample.x,closeTo(24,1e-8));
    expect(sample.y,closeTo(24,1e-8));
    expect(model.lastWritingArea, const Size(48,48));
    expect(sample.timestamp,greaterThan(0));
    await tester.pump(const Duration(milliseconds:1900));
    await tester.pumpAndSettle();
    final original = repository.savedNote!;
    final dot = original.strokes.single.points.single;
    expect(dot.timestamp,sample.timestamp);
    expect(original.recognizedText,'y = 0.5x');
    await tester.tap(find.byTooltip('Undo stroke edit')); await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Save note')); await tester.pumpAndSettle();
    expect(repository.savedNote!.strokes,isEmpty);
    await tester.tap(find.byTooltip('Redo stroke edit')); await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Save note')); await tester.pumpAndSettle();
    expect(repository.savedNote!.strokes.single.points.single.toJson(),dot.toJson());
    await tester.pumpWidget(const SizedBox.shrink()); await tester.pump();
    await tester.pumpWidget(host(noteId:original.id)); await tester.pumpAndSettle();
    final painter = tester.widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((p)=>p.painter).whereType<StrokePainter>().first;
    expect(painter.strokes.single.points.single,Offset(dot.x,dot.y));
  });

  testWidgets('Tap and drag commit once each; pan, eraser, CAD taps add no ink', (tester) async {
    final model = _FakeModelService();
    final repository = _FakeCanvasRepository();
    tester.view.physicalSize = const Size(390,844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ProviderScope(overrides:[
      modelServiceProvider.overrideWithValue(model),
      canvasRepositoryProvider.overrideWithValue(repository),
      subscriptionStatusProvider.overrideWithValue(const SubscriptionStatus(isPro:true)),
    ],child:const MaterialApp(home:CanvasScreen())));
    await tester.pump();
    final canceled = await tester.startGesture(const Offset(195,300));
    await canceled.cancel();
    await tester.pump(const Duration(milliseconds:901));
    expect(model.calls,0);
    await tester.tapAt(const Offset(195,300));
    await tester.dragFrom(const Offset(100,330),const Offset(90,30));
    await tester.pump(const Duration(milliseconds:901)); await tester.pump();
    expect(model.lastStrokes,hasLength(2));
    expect(model.lastStrokes!.first,hasLength(1));
    expect(model.lastStrokes!.last.length,greaterThan(1));
    await tester.tap(find.byTooltip('Save note')); await tester.pumpAndSettle();
    final original = repository.savedNote!.strokes.map((s)=>s.toJson()).toList();
    await tester.tap(find.byTooltip('pan')); await tester.pump();
    await tester.tapAt(const Offset(195,300)); await tester.pump();
    await tester.tap(find.byTooltip('Save note')); await tester.pumpAndSettle();
    expect(repository.savedNote!.strokes.map((s)=>s.toJson()).toList(),original);
    await tester.ensureVisible(find.byKey(const ValueKey('quick-eraser')));
    await tester.tap(find.byKey(const ValueKey('quick-eraser'))); await tester.pump();
    await tester.tapAt(const Offset(280,300)); await tester.pump();
    await tester.tap(find.byTooltip('Save note')); await tester.pumpAndSettle();
    expect(repository.savedNote!.strokes.map((s)=>s.toJson()).toList(),original);
    await tester.ensureVisible(find.byKey(const ValueKey('quick-pen')));
    await tester.tap(find.byKey(const ValueKey('quick-pen'))); await tester.pump();
    await _openStudyTray(tester);
    await tester.ensureVisible(find.text('Generate CAD from this sketch'));
    await tester.tap(find.text('Generate CAD from this sketch')); await tester.pump();
    expect(find.text('Draw a rectangle around the sketch area to send to CAD.'),findsOneWidget);
    await tester.tapAt(const Offset(195,330)); await tester.pump();
    await tester.tap(find.byTooltip('Save note')); await tester.pumpAndSettle();
    expect(repository.savedNote!.strokes.map((s)=>s.toJson()).toList(),original);
    expect(model.calls,1);
  });

  testWidgets('Canceled accepted pen drag preserves saved ink and recognition', (tester) async {
    final model = _FakeModelService(text:'F = mg');
    final repository = _FakeCanvasRepository();
    tester.view.physicalSize = const Size(390,844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    Widget host({String? noteId}) => ProviderScope(overrides:[
      modelServiceProvider.overrideWithValue(model),
      canvasRepositoryProvider.overrideWithValue(repository),
    ],child:MaterialApp(home:CanvasScreen(noteId:noteId)));
    StrokePainter painter() => tester.widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((p)=>p.painter).whereType<StrokePainter>().first;
    await tester.pumpWidget(host());
    await tester.pump();
    await tester.dragFrom(const Offset(100,310),const Offset(60,25));
    await tester.pump(const Duration(milliseconds:901)); await tester.pump();
    await tester.tap(find.byTooltip('Save note')); await tester.pumpAndSettle();
    final original = repository.savedNote!;
    final originalInk = original.strokes.map((s)=>s.toJson()).toList();
    expect(original.recognizedText,'F = mg');
    expect(model.calls,1);
    final gesture = await tester.startGesture(const Offset(230,350));
    await gesture.moveBy(const Offset(30,10)); await gesture.moveBy(const Offset(45,20));
    await gesture.moveBy(const Offset(15,5));
    await tester.pump();
    StrokePainter active() => tester.widget<CustomPaint>(find.descendant(of:find.byKey(const ValueKey('active-ink-layer')),matching:find.byType(CustomPaint))).painter! as StrokePainter;
    expect(active().currentPoints.length,greaterThan(1));
    await gesture.cancel();
    await tester.pump();
    expect(active().currentPoints,isEmpty);
    expect(painter().strokes,hasLength(1));
    expect(find.text('F = mg'),findsOneWidget);
    await tester.pump(const Duration(milliseconds:901)); await tester.pumpAndSettle();
    expect(model.calls,1);
    await tester.tap(find.byTooltip('Save note')); await tester.pumpAndSettle();
    expect(repository.savedNote!.strokes.map((s)=>s.toJson()).toList(),originalInk);
    expect(repository.savedNote!.recognizedText,'F = mg');
    // The next live pointer after a raw cancellation still writes normally.
    await tester.tapAt(const Offset(220,330)); await tester.pump();
    expect(painter().strokes,hasLength(2));
    expect(painter().strokes.last.points,hasLength(1));
    await tester.tap(find.byTooltip('Undo stroke edit')); await tester.pumpAndSettle();
    expect(painter().strokes,hasLength(1));
    await tester.tap(find.byTooltip('Undo stroke edit')); await tester.pumpAndSettle();
    expect(painter().strokes,isEmpty);
    await tester.tap(find.byTooltip('Redo stroke edit')); await tester.pumpAndSettle();
    expect(painter().strokes,hasLength(1));
    await tester.pump(const Duration(milliseconds:901)); await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Save note')); await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox.shrink()); await tester.pump();
    await tester.pumpWidget(host(noteId:original.id)); await tester.pumpAndSettle();
    expect(painter().strokes,hasLength(1));
    expect(repository.savedNote!.strokes.map((s)=>s.toJson()).toList(),originalInk);
    expect(find.text('F = mg'),findsOneWidget);
  });

  testWidgets('Canceled provisional ink does not invalidate in-flight recognition of committed ink', (tester) async {
    final pending = Completer<RecognitionResult>();
    final model = _FakeModelService(firstResult:pending);
    final repository = _FakeCanvasRepository();
    tester.view.physicalSize = const Size(390,844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ProviderScope(overrides:[
      modelServiceProvider.overrideWithValue(model),
      canvasRepositoryProvider.overrideWithValue(repository),
    ],child:const MaterialApp(home:CanvasScreen())));
    await tester.pump();
    await tester.dragFrom(const Offset(100,310),const Offset(60,25));
    await tester.pump(const Duration(milliseconds:901)); await tester.pump();
    expect(model.calls,1);
    final gesture = await tester.startGesture(const Offset(230,350));
    await gesture.moveBy(const Offset(30,10)); await gesture.moveBy(const Offset(45,20));
    await gesture.moveBy(const Offset(15,5));
    await tester.pump();
    await gesture.cancel(); await tester.pump();
    pending.complete(const RecognitionResult(text:'F = mg'));
    await tester.pumpAndSettle();
    expect(find.text('F = mg'),findsOneWidget);
    await tester.pump(const Duration(milliseconds:901)); await tester.pumpAndSettle();
    expect(model.calls,1);
    await tester.tap(find.byTooltip('Save note')); await tester.pumpAndSettle();
    expect(repository.savedNote!.strokes,hasLength(1));
    expect(repository.savedNote!.recognizedText,'F = mg');
  });

  testWidgets('Canceled selected-ink marquee does not become a usable region', (tester) async {
    final model = _FakeModelService(text:'F = mg');
    final repository = _FakeCanvasRepository();
    tester.view.physicalSize = const Size(390,844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ProviderScope(overrides:[
      modelServiceProvider.overrideWithValue(model),
      canvasRepositoryProvider.overrideWithValue(repository),
    ],child:const MaterialApp(home:CanvasScreen())));
    await tester.pump();
    await tester.dragFrom(const Offset(100,310),const Offset(60,25));
    await tester.pump(const Duration(milliseconds:901)); await tester.pump();
    final select = find.byKey(const ValueKey('recognize-selected-ink'));
    await tester.ensureVisible(select); await tester.tap(select); await tester.pump();
    final gesture = await tester.startGesture(const Offset(50,280));
    await gesture.moveBy(const Offset(70,40)); await gesture.moveBy(const Offset(80,70));
    await tester.pump();
    await gesture.cancel(); await tester.pump();
    expect(find.text('Recognize selection'),findsNothing);
    await tester.dragFrom(const Offset(50,280),const Offset(150,110)); await tester.pump();
    expect(find.text('Recognize selection'),findsOneWidget);
    await tester.tap(find.text('Recognize selection')); await tester.pumpAndSettle();
    expect(model.calls,2);
    expect(model.lastStrokes,hasLength(1));
  });

  testWidgets('A pen dot invalidates a recognition already in flight', (tester) async {
    final old = Completer<RecognitionResult>();
    final model = _FakeModelService(text:'y = 0.5x', firstResult:old);
    final repository = _FakeCanvasRepository();
    tester.view.physicalSize = const Size(390,844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ProviderScope(overrides:[
      modelServiceProvider.overrideWithValue(model),
      canvasRepositoryProvider.overrideWithValue(repository),
    ],child:const MaterialApp(home:CanvasScreen())));
    await tester.pump();
    await tester.dragFrom(const Offset(130,300),const Offset(60,30));
    await tester.pump(const Duration(milliseconds:901)); await tester.pump();
    expect(model.calls,1);
    await tester.tapAt(const Offset(220,330)); await tester.pump();
    old.complete(const RecognitionResult(text:'y = 05x'));
    await tester.pump();
    expect(find.text('y = 05x'),findsNothing);
    await tester.pump(const Duration(milliseconds:901)); await tester.pumpAndSettle();
    expect(model.calls,2);
    expect(model.lastStrokes!.last,hasLength(1));
    expect(find.text('y = 0.5x'),findsOneWidget);
    await tester.tap(find.byTooltip('Save note')); await tester.pumpAndSettle();
    expect(repository.savedNote!.strokes,hasLength(2));
    expect(repository.savedNote!.recognizedText,'y = 0.5x');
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
    await _openStudyTray(tester);
    expect(find.text('Recognition:'), findsOneWidget);
    expect(find.text('Graph: y = x^2'), findsNothing);
    expect(find.byIcon(Icons.show_chart), findsNothing);
    expect(find.text('Generate CAD from this sketch'), findsNothing);
  });

  testWidgets('Recognized note text can open real offline visualization', (tester) async {
    final model = _FakeModelService(text: 'Projectile at 20 m/s at 30°');
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        modelServiceProvider.overrideWithValue(model),
        canvasRepositoryProvider.overrideWithValue(_FakeCanvasRepository()),
      ],
      child: MaterialApp(
        home: const CanvasScreen(),
        routes: {
          '/visualize': (context) => TextVisualizationScreen(
            initialText: ModalRoute.of(context)!.settings.arguments! as String),
        },
      ),
    ));
    await tester.pump();
    await tester.drag(
      find.descendant(of: find.byType(InteractiveViewer),
        matching: find.byType(GestureDetector)).first, const Offset(80,40));
    await tester.pump(const Duration(milliseconds: 901));
    await tester.pump();
    await _openStudyTray(tester);
    await tester.ensureVisible(find.text('Visualize text'));
    await tester.tap(find.text('Visualize text'));
    await tester.pumpAndSettle();
    expect(find.text('Projectile at 20 m/s at 30°'), findsWidgets);
    await tester.ensureVisible(find.text('Visualize'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Visualize'));
    await tester.pumpAndSettle();
    expect(find.text('Projectile motion'), findsOneWidget);
  });

  testWidgets('Recognition alternate requires review and preserves original ink and text', (tester) async {
    final model = _FakeModelService(text: 'F = rn g', alternatives: ['F = mg']);
    final repository = _FakeCanvasRepository();
    tester.view.physicalSize = const Size(390,844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ProviderScope(overrides:[
      modelServiceProvider.overrideWithValue(model),
      canvasRepositoryProvider.overrideWithValue(repository),
    ],child:const MaterialApp(home:CanvasScreen())));
    await tester.pump();
    await tester.drag(find.descendant(of:find.byType(InteractiveViewer),matching:find.byType(GestureDetector)).first,const Offset(100,40));
    await tester.pump(const Duration(milliseconds:901));
    await tester.pump();
    await tester.tap(find.byTooltip('Visualize recognized text'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('recognition-alternatives')));
    await tester.pumpAndSettle();
    final alternate = find.byKey(const ValueKey('recognition-alternative-0'));
    await tester.ensureVisible(alternate); await tester.tap(alternate); await tester.pumpAndSettle();
    await tester.tap(find.text('Keep input')); await tester.pumpAndSettle();
    final input = find.byType(TextField);
    expect(tester.widget<TextField>(input).controller!.text,'F = rn g');
    await tester.tap(alternate); await tester.pumpAndSettle();
    await tester.tap(find.text('Use alternative')); await tester.pumpAndSettle();
    expect(tester.widget<TextField>(input).controller!.text,'F = mg');
    final submit = find.byKey(const ValueKey('visualize-submit'));
    await tester.ensureVisible(submit); await tester.tap(submit); await tester.pumpAndSettle();
    expect(find.text('49.05 N'),findsOneWidget);
    await tester.pageBack(); await tester.pumpAndSettle();
    await tester.pageBack(); await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Save note')); await tester.pumpAndSettle();
    expect(repository.savedNote?.recognizedText,'F = rn g');
    expect(repository.savedNote?.strokes.length,1);
    expect(tester.takeException(),isNull);
  });

  testWidgets('Multiline recognition alternative refreshes lines and protects an edited draft', (tester) async {
    const original = 'Physics notes\nF = ma\nExtra notes';
    const alternate = 'Physics notes\nF = mg\nExtra notes';
    final model = _FakeModelService(text:original, alternatives:[alternate]);
    final repository = _FakeCanvasRepository();
    tester.view.physicalSize = const Size(390,844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ProviderScope(overrides:[
      modelServiceProvider.overrideWithValue(model),
      canvasRepositoryProvider.overrideWithValue(repository),
    ],child:const MaterialApp(home:CanvasScreen())));
    await tester.pump();
    await tester.dragFrom(const Offset(195,300),const Offset(80,30));
    await tester.pump(const Duration(milliseconds:901)); await tester.pump();
    await tester.tap(find.byTooltip('Visualize recognized text')); await tester.pumpAndSettle();
    final line=find.byKey(const ValueKey('recognized-line-2'));
    expect((tester.widget<ListTile>(line).title as Text).data,'F = ma');
    await tester.ensureVisible(find.byKey(const ValueKey('recognition-alternatives')));
    await tester.tap(find.byKey(const ValueKey('recognition-alternatives'))); await tester.pumpAndSettle();
    final option=find.byKey(const ValueKey('recognition-alternative-0'));
    await tester.ensureVisible(option); await tester.tap(option); await tester.pumpAndSettle();
    await tester.tap(find.text('Use alternative')); await tester.pumpAndSettle();
    // The retained correct equation must be available as an exact line.
    expect((tester.widget<ListTile>(line).title as Text).data,'F = mg');
    expect(find.text('F = ma'),findsNothing);
    final input=find.byKey(const ValueKey('visualization-input'));
    await tester.ensureVisible(input); await tester.pumpAndSettle();
    await tester.enterText(input,'y = x^2');
    FocusManager.instance.primaryFocus?.unfocus();
    tester.testTextInput.hide(); await tester.pumpAndSettle();
    expect(tester.widget<TextField>(input).controller!.text,'y = x^2');
    await tester.ensureVisible(line); await tester.pumpAndSettle();
    await tester.tap(line); await tester.pumpAndSettle();
    expect(find.text('Replace current input with this recognized line?'),findsOneWidget);
    await tester.tap(find.text('Keep input')); await tester.pumpAndSettle();
    expect(tester.widget<TextField>(input).controller!.text,'y = x^2');
    await tester.ensureVisible(line); await tester.pumpAndSettle(); await tester.tap(line); await tester.pumpAndSettle();
    await tester.tap(find.text('Use line')); await tester.pumpAndSettle();
    expect(tester.widget<TextField>(input).controller!.text,'F = mg');
    final submit=find.byKey(const ValueKey('visualize-submit'));
    await tester.ensureVisible(submit); await tester.tap(submit); await tester.pumpAndSettle();
    expect(find.text('49.05 N'),findsOneWidget);
    await tester.pageBack(); await tester.pumpAndSettle();
    await tester.pageBack(); await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Save note')); await tester.pumpAndSettle();
    expect(repository.savedNote!.recognizedText,original);
    expect(repository.savedNote!.strokes,hasLength(1));
  });

  testWidgets('Selected ink recognizes one equation and its dot without changing the notebook', (tester) async {
    final model = _FakeModelService(
      text: 'Full notebook transcript',
      laterResult: const RecognitionResult(text: 'F = mg', alternatives: ['F = ma']),
    );
    final repository = _FakeCanvasRepository();
    tester.view.physicalSize = const Size(390,844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ProviderScope(overrides:[
      modelServiceProvider.overrideWithValue(model),
      canvasRepositoryProvider.overrideWithValue(repository),
    ],child:const MaterialApp(home:CanvasScreen())));
    await tester.pump();
    await tester.dragFrom(const Offset(95,300),const Offset(60,25));
    await tester.tapAt(const Offset(165,310));
    await tester.dragFrom(const Offset(260,310),const Offset(65,25));
    await tester.pump(const Duration(milliseconds:901)); await tester.pump();
    expect(model.calls,1);
    await tester.tap(find.byTooltip('Save note')); await tester.pumpAndSettle();
    final original = repository.savedNote!;
    final originalStrokes = original.strokes.map((s)=>s.toJson()).toList();
    Size expectedArea(Iterable<CanvasStroke> strokes) {
      final xs = strokes.expand((s) => s.points).map((p) => p.x).toList()..sort();
      final ys = strokes.expand((s) => s.points).map((p) => p.y).toList()..sort();
      return Size(xs.last - xs.first + 48, ys.last - ys.first + 48);
    }
    final wholeArea = expectedArea(original.strokes);
    expect(model.lastWritingArea!.width, closeTo(wholeArea.width, 1e-8));
    expect(model.lastWritingArea!.height, closeTo(wholeArea.height, 1e-8));
    final select = find.byKey(const ValueKey('recognize-selected-ink'));
    await tester.ensureVisible(select); await tester.tap(select); await tester.pump();
    expect(find.text('Draw a rectangle around one handwritten equation.'),findsOneWidget);
    // A region covering only part of the first stroke must not call the model.
    await tester.dragFrom(const Offset(150,280),const Offset(70,100)); await tester.pump();
    await tester.tap(find.text('Recognize selection')); await tester.pump();
    expect(find.byKey(const ValueKey('selected-ink-error')),findsOneWidget);
    expect(model.calls,1);
    // Full first equation, including its dot, but not the neighboring line.
    await tester.dragFrom(const Offset(50,280),const Offset(150,110)); await tester.pump();
    await tester.tap(find.text('Recognize selection')); await tester.pumpAndSettle();
    expect(model.calls,2);
    expect(model.lastStrokes,hasLength(2));
    final selected = model.lastStrokes!;
    expect(selected.last,hasLength(1));
    final selectedArea = expectedArea(original.strokes.take(2));
    expect(model.lastWritingArea!.width, closeTo(selectedArea.width, 1e-8));
    expect(model.lastWritingArea!.height, closeTo(selectedArea.height, 1e-8));
    expect(selectedArea.width, lessThan(wholeArea.width));
    for (var i=0; i<2; i++) {
      expect(selected[i].map((p)=>p.timestamp),original.strokes[i].points.map((p)=>p.timestamp));
    }
    expect(selected.last.single.x-selected.first.first.x,
      closeTo(original.strokes[1].points.single.x-original.strokes[0].points.first.x,1e-8));
    final input=find.byKey(const ValueKey('visualization-input'));
    expect(tester.widget<TextField>(input).controller!.text,'F = mg');
    final submit=find.byKey(const ValueKey('visualize-submit'));
    await tester.ensureVisible(submit); await tester.tap(submit); await tester.pumpAndSettle();
    expect(find.text('49.05 N'),findsOneWidget);
    await tester.tap(find.byTooltip('Save visualization to notebook'));
    await tester.pumpAndSettle();
    expect(repository.savedPins,hasLength(1));
    expect(repository.savedPins.single.snapshot!.values,{'m':5.0,'g':9.81});
    await tester.pageBack(); await tester.pumpAndSettle();
    await tester.pageBack(); await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Save note')); await tester.pumpAndSettle();
    expect(repository.savedNote!.recognizedText,'Full notebook transcript');
    expect(repository.savedNote!.strokes.map((s)=>s.toJson()).toList(),originalStrokes);
  });

  testWidgets('Smart Visual uses reviewed selected ink, retains values and protects original strokes', (tester) async {
    final model = _FakeModelService(
      text: 'Full notebook transcript',
      laterResult: const RecognitionResult(text: 'F = mg', alternatives: ['F = ma']),
    );
    final repository = _FakeCanvasRepository();
    tester.view.physicalSize = const Size(390,844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ProviderScope(overrides:[
      modelServiceProvider.overrideWithValue(model),
      canvasRepositoryProvider.overrideWithValue(repository),
    ],child:const MaterialApp(home:CanvasScreen())));
    await tester.pump();
    await tester.dragFrom(const Offset(95,300),const Offset(60,25));
    await tester.tapAt(const Offset(165,310));
    await tester.dragFrom(const Offset(260,310),const Offset(65,25));
    await tester.pump(const Duration(milliseconds:901)); await tester.pump();
    expect(model.calls,1);
    await tester.tap(find.byTooltip('Save note')); await tester.pumpAndSettle();
    final original = repository.savedNote!;
    final originalStrokes = original.strokes.map((s)=>s.toJson()).toList();
    Size expectedArea(Iterable<CanvasStroke> strokes) {
      final xs = strokes.expand((s) => s.points).map((p) => p.x).toList()..sort();
      final ys = strokes.expand((s) => s.points).map((p) => p.y).toList()..sort();
      return Size(xs.last - xs.first + 48, ys.last - ys.first + 48);
    }
    final wholeArea = expectedArea(original.strokes);
    expect(model.lastWritingArea!.width, closeTo(wholeArea.width, 1e-8));
    expect(model.lastWritingArea!.height, closeTo(wholeArea.height, 1e-8));
    final select = find.byKey(const ValueKey('recognize-selected-ink'));
    await tester.ensureVisible(select); await tester.tap(select); await tester.pump();
    expect(find.text('Draw a rectangle around one handwritten equation.'),findsOneWidget);
    // A region covering only part of the first stroke must not call the model.
    await tester.dragFrom(const Offset(150,280),const Offset(70,100)); await tester.pump();
    await tester.tap(find.text('Recognize selection')); await tester.pump();
    expect(find.byKey(const ValueKey('selected-ink-error')),findsOneWidget);
    expect(model.calls,1);
    // Full first equation, including its dot, but not the neighboring line.
    await tester.dragFrom(const Offset(50,280),const Offset(150,110)); await tester.pump();
    await tester.tap(find.text('Recognize selection')); await tester.pumpAndSettle();
    expect(model.calls,2);
    expect(model.lastStrokes,hasLength(2));
    final selected = model.lastStrokes!;
    expect(selected.last,hasLength(1));
    final selectedArea = expectedArea(original.strokes.take(2));
    expect(model.lastWritingArea!.width, closeTo(selectedArea.width, 1e-8));
    expect(model.lastWritingArea!.height, closeTo(selectedArea.height, 1e-8));
    expect(selectedArea.width, lessThan(wholeArea.width));
    for (var i=0; i<2; i++) {
      expect(selected[i].map((p)=>p.timestamp),original.strokes[i].points.map((p)=>p.timestamp));
    }
    expect(selected.last.single.x-selected.first.first.x,
      closeTo(original.strokes[1].points.single.x-original.strokes[0].points.first.x,1e-8));
    final input=find.byKey(const ValueKey('visualization-input'));
    expect(tester.widget<TextField>(input).controller!.text,'F = mg');
    final preview=find.byKey(const ValueKey('smart-visual-preview'));
    await tester.ensureVisible(preview); await tester.tap(preview); await tester.pumpAndSettle();
    expect(find.byType(CanvasScreen), findsOneWidget);
    expect(find.byKey(const ValueKey('smart-visual-graph')),findsOneWidget);
    expect(find.byKey(const ValueKey('smart-visual-equation')),findsOneWidget);
    expect(find.text('F = 49.0500 N'),findsOneWidget);
    final mass=find.byKey(const ValueKey('smart-visual-input-m'));
    await tester.ensureVisible(mass);
    tester.widget<Slider>(mass).onChanged!(10);
    await tester.pumpAndSettle();
    expect(find.text('F = 98.1000 N'),findsOneWidget);
    final explore=find.text('Explore and save');
    await tester.ensureVisible(explore); await tester.tap(explore); await tester.pumpAndSettle();
    expect(find.text('98.1 N'),findsOneWidget);
    await tester.tap(find.byTooltip('Save visualization to notebook')); await tester.pumpAndSettle();
    expect(repository.savedPins.single.snapshot!.values,{'m':10.0,'g':9.81});
    await tester.pageBack(); await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Collapse Smart Visual')); await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('smart-visual-graph')),findsNothing);
    await tester.tap(find.byTooltip('Expand Smart Visual')); await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('smart-visual-graph')),findsOneWidget);
    await tester.tap(find.byTooltip('Save note')); await tester.pumpAndSettle();
    expect(repository.savedNote!.recognizedText,'Full notebook transcript');
    expect(repository.savedNote!.strokes.map((s)=>s.toJson()).toList(),originalStrokes);
    await tester.tap(find.byTooltip('Collapse Smart Visual')); await tester.pumpAndSettle();
    await tester.dragFrom(const Offset(95,220), const Offset(40,20)); await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('smart-visual-card')),findsNothing);
    expect(tester.takeException(),isNull);
  });

  testWidgets('Canceled selected recognition cannot open a late visualizer', (tester) async {
    final late = Completer<RecognitionResult>();
    final model = _FakeModelService(text: 'Full transcript', laterFuture: late);
    final repository = _FakeCanvasRepository();
    tester.view.physicalSize = const Size(390,844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ProviderScope(overrides:[
      modelServiceProvider.overrideWithValue(model),
      canvasRepositoryProvider.overrideWithValue(repository),
    ],child:const MaterialApp(home:CanvasScreen())));
    await tester.pump();
    await tester.dragFrom(const Offset(100,310),const Offset(60,25));
    await tester.pump(const Duration(milliseconds:901)); await tester.pump();
    await tester.tap(find.byTooltip('Save note')); await tester.pumpAndSettle();
    final select = find.byKey(const ValueKey('recognize-selected-ink'));
    await tester.ensureVisible(select); await tester.tap(select); await tester.pump();
    await tester.dragFrom(const Offset(50,280),const Offset(150,110)); await tester.pump();
    await tester.tap(find.text('Recognize selection')); await tester.pump();
    expect(model.calls,2);
    expect(find.text('Recognizing selected handwriting locally…'),findsOneWidget);
    await tester.tap(find.text('Cancel')); await tester.pump();
    late.complete(const RecognitionResult(text:'F = mg'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('visualization-input')),findsNothing);
    expect(find.byTooltip('Visualize recognized text'),findsOneWidget);
    expect(repository.savedNote!.recognizedText,'Full transcript');
    expect(repository.savedNote!.strokes,hasLength(1));
  });

  testWidgets('Selected recognition failure offers manual entry with the exact ink reference', (tester) async {
    final model = _FakeModelService(
      text: 'Whole notebook transcript',
      laterResult: const RecognitionResult.failure('Set up handwriting on Wi-Fi.'),
    );
    final repository = _FakeCanvasRepository();
    tester.view.physicalSize = const Size(390,844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ProviderScope(overrides:[
      modelServiceProvider.overrideWithValue(model),
      canvasRepositoryProvider.overrideWithValue(repository),
    ],child:const MaterialApp(home:CanvasScreen())));
    await tester.pump();
    await tester.dragFrom(const Offset(95,300),const Offset(60,25));
    await tester.tapAt(const Offset(165,310));
    await tester.dragFrom(const Offset(260,310),const Offset(65,25));
    await tester.pump(const Duration(milliseconds:901)); await tester.pump();
    await tester.tap(find.byTooltip('Save note')); await tester.pumpAndSettle();
    final original = repository.savedNote!;
    final originalStrokes = original.strokes.map((s)=>s.toJson()).toList();
    Size expectedArea(Iterable<CanvasStroke> strokes) {
      final xs = strokes.expand((s) => s.points).map((p) => p.x).toList()..sort();
      final ys = strokes.expand((s) => s.points).map((p) => p.y).toList()..sort();
      return Size(xs.last - xs.first + 48, ys.last - ys.first + 48);
    }
    final wholeArea = expectedArea(original.strokes);
    expect(model.lastWritingArea!.width, closeTo(wholeArea.width, 1e-8));
    expect(model.lastWritingArea!.height, closeTo(wholeArea.height, 1e-8));
    final select = find.byKey(const ValueKey('recognize-selected-ink'));
    await tester.ensureVisible(select); await tester.tap(select); await tester.pump();
    await tester.dragFrom(const Offset(50,280),const Offset(150,110)); await tester.pump();
    await tester.tap(find.text('Recognize selection')); await tester.pumpAndSettle();
    expect(model.calls,2);
    expect(find.text('Set up handwriting on Wi-Fi.'),findsOneWidget);
    expect(find.text('Retry recognition'),findsOneWidget);
    final samples = model.lastStrokes!;
    expect(samples,hasLength(2));
    await tester.tap(find.byKey(const ValueKey('type-selected-ink'))); await tester.pumpAndSettle();
    final preview = find.byType(SelectedInkPreview);
    expect(preview,findsOneWidget);
    final capture = tester.widget<SelectedInkPreview>(preview).capture;
    expect(capture.strokes.map((s)=>s.map((p)=>[p.x,p.y,p.timestamp]).toList()).toList(),
      samples.map((s)=>s.map((p)=>[p.x,p.y,p.timestamp]).toList()).toList());
    expect(capture.strokes.last,hasLength(1));
    expect(model.calls,2);
    await tester.ensureVisible(find.byTooltip('Enlarge handwriting'));
    await tester.tap(find.byTooltip('Enlarge handwriting')); await tester.pumpAndSettle();
    expect(find.byType(AlertDialog),findsOneWidget);
    await tester.tap(find.text('Close')); await tester.pumpAndSettle();
    final input = find.byKey(const ValueKey('visualization-input'));
    expect(tester.widget<TextField>(input).controller!.text,isEmpty);
    await tester.ensureVisible(input); await tester.enterText(input,'F = mg');
    FocusManager.instance.primaryFocus?.unfocus();
    tester.testTextInput.hide(); await tester.pumpAndSettle();
    final submit = find.byKey(const ValueKey('visualize-submit'));
    await tester.ensureVisible(submit); await tester.tap(submit); await tester.pumpAndSettle();
    expect(find.text('49.05 N'),findsOneWidget);
    await tester.tap(find.byTooltip('Save visualization to notebook')); await tester.pumpAndSettle();
    expect(repository.savedPins,hasLength(1));
    await tester.pageBack(); await tester.pumpAndSettle();
    await tester.pageBack(); await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Save note')); await tester.pumpAndSettle();
    expect(repository.savedNote!.recognizedText,'Whole notebook transcript');
    expect(repository.savedNote!.strokes.map((s)=>s.toJson()).toList(),originalStrokes);
    expect(model.calls,2);
  });

  testWidgets('Writing-first notebook uses learned Math OCR without downloading or altering ink', (tester) async {
    final model = _FakeModelService(text: 'Whole notebook transcript');
    final repository = _FakeCanvasRepository()
      ..savedNote = CanvasNote(
        id: 'math-ocr-test', title: 'Maths',
        strokes: [
          for (final stroke in math_ocr_fixtures.equation())
            CanvasStroke(
              points: [
                for (final point in stroke)
                  CanvasPoint(x: 70+point.x*3, y: 180+point.y*3, timestamp: point.timestamp),
              ],
              colorValue: 0xff38bdf8, width: 2,
            ),
        ],
        recognizedText: 'Whole notebook transcript',
        createdAt: DateTime.utc(2026), updatedAt: DateTime.utc(2026),
      );
    tester.view.physicalSize = const Size(390,844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ProviderScope(overrides:[
      modelServiceProvider.overrideWithValue(model),
      canvasRepositoryProvider.overrideWithValue(repository),
    ], child: const MaterialApp(home: CanvasScreen(noteId: 'math-ocr-test'))));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('open-study-content')),findsNothing);
    expect(find.byKey(const ValueKey('strokeWidthSlider')),findsNothing);
    final original=repository.savedNote!.strokes.map((s)=>s.toJson()).toList();
    final nativeCalls=model.calls;
    final viewer=find.byType(InteractiveViewer);
    tester.widget<InteractiveViewer>(viewer).transformationController!.value=Matrix4.identity();
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('recognize-selected-ink')));
    await tester.pump();
    final origin=tester.getTopLeft(viewer);
    await tester.dragFrom(origin+const Offset(60,165),const Offset(220,70));
    await tester.pump();
    expect(find.text('Math OCR'), findsNothing);
    await tester.tap(find.text('Recognize selection')); await tester.pumpAndSettle();
    expect(model.mathCalls,1);
    expect(model.lastMathExpanded,true);
    expect(model.calls,nativeCalls);
    expect(model.loads,0);
    expect(tester.widget<TextField>(find.byKey(const ValueKey('visualization-input'))).controller!.text, model.lastMathResult!.text);
    expect([model.lastMathResult!.text, ...model.lastMathResult!.alternatives], contains('x=2+3'));
    expect(find.byType(SelectedInkPreview),findsOneWidget);
    await tester.pageBack(); await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Save note')); await tester.pumpAndSettle();
    expect(repository.savedNote!.recognizedText,'Whole notebook transcript');
    expect(repository.savedNote!.strokes.map((s)=>s.toJson()).toList(),original);
  });

  testWidgets('Compact landscape OCR keeps selection, error details and maths controls reachable at 200 percent text', (tester) async {
    final model = _FakeModelService(text: 'Whole notebook transcript');
    final repository = _FakeCanvasRepository()
      ..savedNote = CanvasNote(
        id: 'landscape-math-ocr', title: 'Maths',
        strokes: [
          for (final stroke in math_ocr_fixtures.equation())
            CanvasStroke(points: [
                for (final point in stroke)
                  CanvasPoint(x: 70 + point.x * 3, y: 20 + point.y * 3, timestamp: point.timestamp),
              ], colorValue: 0xff38bdf8, width: 2),
        ],
        recognizedText: 'Whole notebook transcript',
        createdAt: DateTime.utc(2026), updatedAt: DateTime.utc(2026),
      );
    tester.view.physicalSize = const Size(720, 360);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ProviderScope(overrides: [
      modelServiceProvider.overrideWithValue(model),
      canvasRepositoryProvider.overrideWithValue(repository),
    ], child: MaterialApp(
      builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(
        textScaler: const TextScaler.linear(2),
      ), child: child!),
      home: const CanvasScreen(noteId: 'landscape-math-ocr'),
    )));
    await tester.pumpAndSettle();
    final original = repository.savedNote!.strokes.map((s) => s.toJson()).toList();
    final viewer = find.byType(InteractiveViewer);
    final layer = find.byKey(const ValueKey('committed-ink-layer'));
    final toolbar = find.byKey(const ValueKey('region-toolbar'));
    tester.widget<InteractiveViewer>(viewer).transformationController!.value = Matrix4.identity();
    await tester.pump();
    await _openWritingOptions(tester);
    await tester.tap(find.byKey(const ValueKey('recognize-selected-ink')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('strokeWidthSlider')), findsNothing);
    expect(tester.getSize(layer).height - tester.getSize(toolbar).height, greaterThan(90));
    final origin = tester.getTopLeft(viewer);
    await tester.dragFrom(origin + const Offset(80, 10), const Offset(200, 65));
    await tester.pumpAndSettle();
    expect(tester.getSize(toolbar).height, lessThanOrEqualTo(tester.getSize(layer).height * .55 + .01));
    final recognize = find.text('Recognize selection');
    await tester.ensureVisible(recognize);
    await tester.pumpAndSettle();
    await tester.tap(recognize);
    await tester.pumpAndSettle();
    expect(model.calls, 0);
    expect(find.byKey(const ValueKey('selected-ink-error')), findsOneWidget);
    await tester.tap(find.byTooltip('Read recognition error'));
    await tester.pumpAndSettle();
    expect(find.text('Enlarge the region to include whole strokes.'), findsWidgets);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    await tester.dragFrom(origin + const Offset(55, 8), const Offset(230, 65));
    await tester.pumpAndSettle();
    expect(find.text('Math OCR'), findsNothing);
    await tester.ensureVisible(recognize);
    await tester.pumpAndSettle();
    await tester.tap(recognize);
    await tester.pumpAndSettle();
    expect(model.mathCalls, 1);
    expect(model.calls, 0);
    expect(tester.widget<TextField>(find.byKey(const ValueKey('visualization-input'))).controller!.text, model.lastMathResult!.text);
    expect([model.lastMathResult!.text, ...model.lastMathResult!.alternatives], contains('x=2+3'));
    expect(find.byType(SelectedInkPreview), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Save note'));
    await tester.pumpAndSettle();
    expect(repository.savedNote!.strokes.map((s) => s.toJson()).toList(), original);
    expect(repository.savedNote!.recognizedText, 'Whole notebook transcript');
    expect(tester.takeException(), isNull);
  });

  testWidgets('Missing handwriting model can be set up without losing selection', (tester) async {
    final model = _FakeModelService(
      text: 'Whole notebook transcript',
      responsesByCall: const {
        2: RecognitionResult.failure('Model unavailable.', needsModelSetup: true),
        3: RecognitionResult(text: 'F = mg'),
      },
    );
    final repository = _FakeCanvasRepository();
    tester.view.physicalSize = const Size(390,844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ProviderScope(overrides:[
      modelServiceProvider.overrideWithValue(model),
      canvasRepositoryProvider.overrideWithValue(repository),
    ],child:const MaterialApp(home:CanvasScreen())));
    await tester.pump();
    await tester.dragFrom(const Offset(95,300),const Offset(60,25));
    await tester.pump(const Duration(milliseconds:901)); await tester.pump();
    await tester.tap(find.byTooltip('Save note')); await tester.pumpAndSettle();
    final select = find.byKey(const ValueKey('recognize-selected-ink'));
    await tester.ensureVisible(select); await tester.tap(select); await tester.pump();
    await tester.dragFrom(const Offset(50,280),const Offset(150,110)); await tester.pump();
    await tester.tap(find.text('Recognize selection')); await tester.pumpAndSettle();
    final savedSamples = model.lastStrokes!.map((s)=>s.map((p)=>[p.x,p.y,p.timestamp]).toList()).toList();
    expect(model.loads,0);
    await tester.tap(find.byKey(const ValueKey('setup-selected-ink'))); await tester.pumpAndSettle();
    expect(model.loads,1);
    expect(model.calls,3);
    expect(model.lastStrokes!.map((s)=>s.map((p)=>[p.x,p.y,p.timestamp]).toList()).toList(),savedSamples);
    expect(find.byKey(const ValueKey('visualization-input')),findsOneWidget);
    expect(tester.widget<TextField>(find.byKey(const ValueKey('visualization-input'))).controller!.text,'F = mg');
  });

  testWidgets('Selected recognition retries the same region and displays its correctable reference', (tester) async {
    final model = _FakeModelService(
      text: 'Whole notebook transcript',
      responsesByCall: const {
        2: RecognitionResult.failure('Local recognizer unavailable.'),
        3: RecognitionResult(text:'F = ma',alternatives:['F = mg']),
      },
    );
    final repository = _FakeCanvasRepository();
    tester.view.physicalSize = const Size(390,844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ProviderScope(overrides:[
      modelServiceProvider.overrideWithValue(model),
      canvasRepositoryProvider.overrideWithValue(repository),
    ],child:const MaterialApp(home:CanvasScreen())));
    await tester.pump();
    await tester.dragFrom(const Offset(100,310),const Offset(60,25));
    await tester.pump(const Duration(milliseconds:901)); await tester.pump();
    await tester.tap(find.byTooltip('Save note')); await tester.pumpAndSettle();
    final select = find.byKey(const ValueKey('recognize-selected-ink'));
    await tester.ensureVisible(select); await tester.tap(select); await tester.pump();
    await tester.dragFrom(const Offset(50,280),const Offset(150,110)); await tester.pump();
    await tester.tap(find.text('Recognize selection')); await tester.pumpAndSettle();
    final failedSamples = model.lastStrokes!.map((s)=>s.map((p)=>[p.x,p.y,p.timestamp]).toList()).toList();
    await tester.tap(find.text('Retry recognition')); await tester.pumpAndSettle();
    expect(model.calls,3);
    expect(model.lastStrokes!.map((s)=>s.map((p)=>[p.x,p.y,p.timestamp]).toList()).toList(),failedSamples);
    final preview = find.byType(SelectedInkPreview);
    expect(preview,findsOneWidget);
    final input = find.byKey(const ValueKey('visualization-input'));
    expect(tester.widget<TextField>(input).controller!.text,'F = ma');
    expect(find.byKey(const ValueKey('recognized-line-1')),findsNothing);
    final alternative = find.byKey(const ValueKey('recognition-alternative-0'));
    await tester.ensureVisible(alternative); await tester.tap(alternative); await tester.pumpAndSettle();
    expect(find.text('Use alternative'),findsNothing);
    expect(tester.widget<TextField>(input).controller!.text,'F = mg');
    // An actual edit is protected even though an unchanged reading switches in one tap.
    await tester.ensureVisible(input); await tester.enterText(input,'V=IR');
    FocusManager.instance.primaryFocus?.unfocus(); tester.testTextInput.hide(); await tester.pumpAndSettle();
    final original=find.byKey(const ValueKey('recognition-original'));
    await tester.ensureVisible(original); await tester.pumpAndSettle(); await tester.tap(original); await tester.pumpAndSettle();
    expect(find.text('Return to the original recognition?'),findsOneWidget);
    await tester.tap(find.text('Keep input')); await tester.pumpAndSettle();
    expect(tester.widget<TextField>(input).controller!.text,'V=IR');
    // Restore the accepted alternative before visualizing.
    await tester.ensureVisible(alternative); await tester.pumpAndSettle(); await tester.tap(alternative); await tester.pumpAndSettle();
    await tester.tap(find.text('Use alternative')); await tester.pumpAndSettle();

    expect(tester.widget<SelectedInkPreview>(preview).capture.strokes.map((s)=>s.map((p)=>[p.x,p.y,p.timestamp]).toList()).toList(),failedSamples);
    final submit = find.byKey(const ValueKey('visualize-submit'));
    await tester.ensureVisible(submit); await tester.tap(submit); await tester.pumpAndSettle();
    expect(find.text('49.05 N'),findsOneWidget);
    await tester.pageBack(); await tester.pumpAndSettle();
    await tester.pageBack(); await tester.pumpAndSettle();
    expect(repository.savedNote!.recognizedText,'Whole notebook transcript');
  });

  testWidgets('Selected ink manual action rejects clipped strokes then works without a model call', (tester) async {
    final model = _FakeModelService(text:'Whole notebook transcript');
    final repository = _FakeCanvasRepository();
    tester.view.physicalSize = const Size(390,844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ProviderScope(overrides:[
      modelServiceProvider.overrideWithValue(model),
      canvasRepositoryProvider.overrideWithValue(repository),
    ],child:const MaterialApp(home:CanvasScreen())));
    await tester.pump();
    await tester.dragFrom(const Offset(95,300),const Offset(60,25));
    await tester.tapAt(const Offset(165,310));
    await tester.pump(const Duration(milliseconds:901)); await tester.pump();
    await tester.tap(find.byTooltip('Save note')); await tester.pumpAndSettle();
    final select = find.byKey(const ValueKey('recognize-selected-ink'));
    await tester.ensureVisible(select); await tester.tap(select); await tester.pump();
    final manual = find.byKey(const ValueKey('type-selected-ink'));
    await tester.dragFrom(const Offset(150,280),const Offset(70,100)); await tester.pump();
    await tester.tap(manual); await tester.pumpAndSettle();
    expect(find.text('Enlarge the region to include whole strokes.'),findsOneWidget);
    expect(find.byType(SelectedInkPreview),findsNothing);
    await tester.dragFrom(const Offset(50,280),const Offset(150,110)); await tester.pump();
    await tester.tap(manual); await tester.pumpAndSettle();
    expect(find.byType(SelectedInkPreview),findsOneWidget);
    expect(model.calls,1);
    expect(tester.widget<TextField>(find.byKey(const ValueKey('visualization-input'))).controller!.text,isEmpty);
  });

  testWidgets('Undo invalidates a recognizer request even when its selected ink was not edited', (tester) async {
    final deferred = Completer<RecognitionResult>();
    final model = _FakeModelService(
      text:'Whole transcript',
      laterFuture:deferred,
      responsesByCall: const {3: RecognitionResult(text:'Remaining ink')},
    );
    final repository = _FakeCanvasRepository();
    tester.view.physicalSize = const Size(390,844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ProviderScope(overrides:[
      modelServiceProvider.overrideWithValue(model),
      canvasRepositoryProvider.overrideWithValue(repository),
    ],child:const MaterialApp(home:CanvasScreen())));
    await tester.pump();
    await tester.dragFrom(const Offset(100,310),const Offset(60,25));
    await tester.tapAt(const Offset(260,310));
    await tester.pump(const Duration(milliseconds:901)); await tester.pump();
    await tester.tap(find.byTooltip('Save note')); await tester.pumpAndSettle();
    final select = find.byKey(const ValueKey('recognize-selected-ink'));
    await tester.ensureVisible(select); await tester.tap(select); await tester.pump();
    await tester.dragFrom(const Offset(50,280),const Offset(150,110)); await tester.pump();
    await tester.tap(find.text('Recognize selection')); await tester.pump();
    expect(model.calls,2);
    await tester.tap(find.byTooltip('Undo stroke edit')); await tester.pump();
    expect(find.text('Recognizing selected handwriting locally…'),findsNothing);
    deferred.complete(const RecognitionResult(text:'F = mg'));
    await tester.pumpAndSettle();
    expect(find.byType(SelectedInkPreview),findsNothing);
    expect(find.byKey(const ValueKey('visualization-input')),findsNothing);
    await tester.pump(const Duration(milliseconds:901)); await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Save note')); await tester.pumpAndSettle();
    expect(repository.savedNote!.recognizedText,'Remaining ink');
    expect(repository.savedNote!.strokes,hasLength(1));
  });

  testWidgets('Selected recognition rejects an old result after profile changes', (tester) async {
    final users = StreamController<User?>();
    final deferred = Completer<RecognitionResult>();
    final model = _FakeModelService(text:'Whole transcript',laterFuture:deferred);
    final repository = _FakeCanvasRepository();
    tester.view.physicalSize = const Size(390,844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(users.close);
    await tester.pumpWidget(ProviderScope(overrides:[
      authUserProvider.overrideWith((_)=>users.stream),
      modelServiceProvider.overrideWithValue(model),
      canvasRepositoryProvider.overrideWithValue(repository),
    ],child:const MaterialApp(home:CanvasScreen())));
    users.add(null); await tester.pump();
    await tester.dragFrom(const Offset(100,310),const Offset(60,25));
    await tester.pump(const Duration(milliseconds:901)); await tester.pump();
    await tester.tap(find.byTooltip('Save note')); await tester.pumpAndSettle();
    final select = find.byKey(const ValueKey('recognize-selected-ink'));
    await tester.ensureVisible(select); await tester.tap(select); await tester.pump();
    await tester.dragFrom(const Offset(50,280),const Offset(150,110)); await tester.pump();
    await tester.tap(find.text('Recognize selection')); await tester.pump();
    expect(model.calls,2);
    users.add(const User(id:'different-profile',appMetadata:{},userMetadata:{},aud:'authenticated',createdAt:'2026-12-24'));
    await tester.pump();
    deferred.complete(const RecognitionResult(text:'F = mg'));
    await tester.pumpAndSettle();
    expect(find.byType(SelectedInkPreview),findsNothing);
    expect(find.byKey(const ValueKey('visualization-input')),findsNothing);
    expect(repository.savedNote!.recognizedText,'Whole transcript');
    expect(repository.savedPins,isEmpty);
  });

  for (final switchProfile in [false, true]) {
    testWidgets('Saved comparison report ${switchProfile ? 'rejects a changed profile' : 'appends to actual notebook flow'}', (tester) async {
      final users = StreamController<User?>();
      final repository = _FakeCanvasRepository();
      addTearDown(users.close);
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(ProviderScope(overrides: [
        authUserProvider.overrideWith((_) => users.stream),
        modelServiceProvider.overrideWithValue(_FakeModelService(text: 'F=mg')),
        canvasRepositoryProvider.overrideWithValue(repository),
      ], child: const MaterialApp(home: CanvasScreen())));
      users.add(null); await tester.pump();
      await tester.dragFrom(const Offset(100,310), const Offset(60,25));
      await tester.pump(const Duration(milliseconds: 901));
      await tester.pump();
      await tester.tap(find.byTooltip('Save note'));
      await tester.pumpAndSettle();
      final model = FormulaParser().parse('F=mg').model!;
      for (final mass in [5.0, 7.125]) {
        await repository.saveFormulaPin(repository.savedNote!.id, null,
          FormulaSnapshot.capture(source: 'F=mg', model: model,
            values: {'m': mass, 'g': 8}, axis: 'm', domainMin: 1, domainMax: 10));
      }
      await repository.appendStudySection(repository.savedNote!.id, null,
        const StudySection(title: 'Earlier notes', text: 'Keep me.'));
      final pins = List.of(repository.savedPins);
      await tester.tap(find.byTooltip('Saved visualizations'));
      await tester.pumpAndSettle();
      Future<void> tap(String key) async {
        final target = find.byKey(ValueKey(key));
        await tester.ensureVisible(target);
        await tester.tap(target);
        await tester.pumpAndSettle();
      }
      await tap('compare-saved-studies');
      await tap('compare-select-A'); await tap('compare-choice-${pins[0].id}');
      await tap('compare-select-B'); await tap('compare-choice-${pins[1].id}');
      await tap('create-comparison-report');
      await tester.enterText(find.byKey(const ValueKey('report-reflection')), 'Gravity held constant.');
      tester.testTextInput.hide(); await tester.pumpAndSettle();
      if (switchProfile) {
        users.add(const User(id:'different-profile',appMetadata:{},userMetadata:{},aud:'authenticated',createdAt:'2026-12-25'));
        await tester.pumpAndSettle();
      }
      await tap('save-study-report');
      final sections = repository.savedStudy.values.single.sections;
      expect(sections.first.text, 'Keep me.');
      if (switchProfile) {
        expect(sections, hasLength(1));
        expect(find.textContaining('Could not add report'), findsOneWidget);
      } else {
        expect(sections, hasLength(2));
        expect(sections.last.text, contains('B − A: 17.0 N'));
        expect(sections.last.text, endsWith('Gravity held constant.'));
      }
      expect(repository.savedNote!.strokes, hasLength(1));
      expect(repository.savedPins, pins);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Missing handwriting model leaves ink saveable and offers manual input', (tester) async {
    final model = _FakeModelService(text:'',error:'Set up handwriting on Wi-Fi');
    final repository = _FakeCanvasRepository();
    await tester.pumpWidget(ProviderScope(overrides:[
      modelServiceProvider.overrideWithValue(model),
      canvasRepositoryProvider.overrideWithValue(repository),
    ],child:const MaterialApp(home:CanvasScreen())));
    await tester.pump();
    await tester.drag(find.descendant(of:find.byType(InteractiveViewer),matching:find.byType(GestureDetector)).first,const Offset(100,40));
    await tester.pump(const Duration(milliseconds:901));
    await tester.pump();
    await _openStudyTray(tester);
    final tile=find.byKey(const ValueKey('recognition-error'));
    await tester.ensureVisible(tile);
    expect(tile,findsOneWidget);
    expect(find.byTooltip('Visualize recognized text'),findsNothing);
    await tester.tap(find.byTooltip('Enter text manually')); await tester.pumpAndSettle();
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text,isEmpty);
    await tester.pageBack(); await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Save note')); await tester.pumpAndSettle();
    expect(repository.savedNote?.recognizedText,isEmpty);
    expect(repository.savedNote?.strokes.length,1);
  });

  testWidgets('Handwritten F = mg can visualize a real force result while preserving the note', (tester) async {
    final model=_FakeModelService(text:'F = mg');
    final repository=_FakeCanvasRepository();
    await tester.pumpWidget(ProviderScope(overrides:[
      modelServiceProvider.overrideWithValue(model),
      canvasRepositoryProvider.overrideWithValue(repository),
    ],child:MaterialApp(home:const CanvasScreen(),routes:{
      '/visualize':(context)=>TextVisualizationScreen(initialText:ModalRoute.of(context)!.settings.arguments! as String),
    })));
    await tester.pump();
    await tester.drag(find.descendant(of:find.byType(InteractiveViewer),matching:find.byType(GestureDetector)).first,const Offset(100,40));
    await tester.pump(const Duration(milliseconds:901));
    await tester.pump();
    await tester.tap(find.byTooltip('Visualize recognized text'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('visualize-submit')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('visualize-submit')));
    await tester.pumpAndSettle();
    expect(find.text('49.05 N'),findsOneWidget);
    expect(find.text('Weight & gravity'),findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('F = mg'),findsOneWidget);
    await tester.tap(find.byTooltip('Save note'));
    await tester.pumpAndSettle();
    expect(repository.savedNote?.strokes.length,1);
  });

  testWidgets('Canvas retains ink and gains writing space when study tools collapse', (tester) async {
    final model=_FakeModelService(text:'F = mg');
    final repository=_FakeCanvasRepository();
    tester.view.physicalSize=const Size(360,760);
    tester.view.devicePixelRatio=1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ProviderScope(overrides:[
      modelServiceProvider.overrideWithValue(model),
      canvasRepositoryProvider.overrideWithValue(repository),
    ],child:const MaterialApp(home:CanvasScreen())));
    await tester.pump();
    await tester.drag(find.descendant(of:find.byType(InteractiveViewer),matching:find.byType(GestureDetector)).first,const Offset(100,30));
    await tester.pump(const Duration(milliseconds:901));
    await tester.pump();
    final defaultHeight=tester.getSize(find.byType(InteractiveViewer)).height;
    expect(find.byKey(const ValueKey('open-study-content')), findsNothing);
    await _openStudyTray(tester);
    final before=tester.getSize(find.byType(InteractiveViewer)).height;
    expect(defaultHeight,greaterThan(before));
    await tester.tap(find.byKey(const ValueKey('study-tray-toggle')));
    await tester.pumpAndSettle();
    final after=tester.getSize(find.byType(InteractiveViewer)).height;
    expect(after,greaterThan(before));
    expect(find.byTooltip('Expand study tools'),findsOneWidget);
    await _openWritingOptions(tester);
    await tester.ensureVisible(find.byTooltip('Light paper'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Light paper'));
    await tester.pumpAndSettle();
    final painter=tester.widgetList<CustomPaint>(find.byType(CustomPaint)).map((p)=>p.painter).whereType<StrokePainter>().first;
    expect(painter.adaptInkForLightPaper,isTrue);
    await tester.tap(find.byTooltip('Save note'));
    await tester.pumpAndSettle();
    expect(repository.savedNote?.strokes.length,1);
    expect(repository.savedNote?.strokes.single.colorValue,const Color(0xFF38BDF8).value);
    expect(tester.takeException(),isNull);
  });

  test('Light paper display adapts bright ink without changing alpha', () {
    const paper=Color(0xFFF6F8FC);
    for(final color in [Colors.white,const Color(0xFF38BDF8),const Color(0xFFFBBF24)]) {
      final adapted=readableInkOnLightPaper(color);
      expect((paper.computeLuminance()+.05)/(adapted.computeLuminance()+.05),greaterThanOrEqualTo(4.5));
      expect(adapted.a,color.a);
    }
  });

  testWidgets('Pro can recognize canvas ink with Mathpix', (tester) async {
    final model = _FakeModelService();
    final mathpix = _FakeMathpixService();
    final solver = _FakeMathSolverService();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          modelServiceProvider.overrideWithValue(model),
          subscriptionStatusProvider.overrideWithValue(
            const SubscriptionStatus(isPro: true),
          ),
          mathpixServiceProvider.overrideWithValue(mathpix),
          mathSolverServiceProvider.overrideWithValue(solver),
          mathInkImageCaptureProvider.overrideWithValue(
            () async => Uint8List.fromList([137, 80, 78, 71, 13, 10, 26, 10]),
          ),
        ],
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
    await tester.pump(const Duration(milliseconds: 901));
    await tester.pump();

    expect(find.byIcon(Icons.show_chart), findsOneWidget);
    await _openStudyTray(tester);
    expect(find.text('Generate CAD from this sketch'), findsOneWidget);
    await _openStudyTray(tester);
    await tester.ensureVisible(find.text('Recognize equation with Pro'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Recognize equation with Pro'));
    await tester.pumpAndSettle();
    expect(mathpix.calls, 1);
    expect(mathpix.lastImage!.take(8).toList(), [
      137,
      80,
      78,
      71,
      13,
      10,
      26,
      10,
    ]);
    expect(find.text('Mathpix LaTeX:'), findsOneWidget);
    expect(find.text('y = x^2'), findsWidgets);
    await tester.ensureVisible(find.text('Solve equation with Pro'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Solve equation with Pro'));
    await tester.pumpAndSettle();
    expect(solver.calls, 1);
    expect(solver.lastEquation, 'y = x^2');
    expect(find.text('x = -sqrt(y), x = sqrt(y)'), findsOneWidget);
  });

  testWidgets('Pro can recognize a hand-drawn molecule structure', (tester) async {
    final model = _FakeModelService();
    final mathpix = _FakeMathpixService();
    final pubChem = _FakePubChemService();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ProviderScope(overrides: [
      modelServiceProvider.overrideWithValue(model),
      mathpixServiceProvider.overrideWithValue(mathpix),
      pubChemServiceProvider.overrideWithValue(pubChem),
      mathInkImageCaptureProvider.overrideWithValue(
        () async => Uint8List.fromList([137, 80, 78, 71, 13, 10, 26, 10]),
      ),
      subscriptionStatusProvider.overrideWithValue(const SubscriptionStatus(isPro: true)),
    ], child: const MaterialApp(home: CanvasScreen())));
    await tester.pump();
    await tester.drag(
      find.descendant(of: find.byType(InteractiveViewer), matching: find.byType(GestureDetector)).first,
      const Offset(80, 40),
    );
    await tester.pump(const Duration(milliseconds: 901));
    await tester.pump();
    await tester.tap(find.byTooltip('Recognize molecule drawing with Pro'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));
    expect(mathpix.moleculeCalls, 1);
    expect(pubChem.smilesLookups, 1);
    expect(find.text('3D molecular models are a Pro feature.'), findsNothing);
  });

  testWidgets('Canvas AI dialog displays generated study flashcards', (
    tester,
  ) async {
    final model = _FakeModelService();
    final aiTutor = _FakeAiTutorService();
    final canvasRepository = _FakeCanvasRepository();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          modelServiceProvider.overrideWithValue(model),
          aiTutorServiceProvider.overrideWithValue(aiTutor),
          canvasRepositoryProvider.overrideWithValue(canvasRepository),
        ],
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
    await tester.pump(const Duration(milliseconds: 901));
    await tester.pump();
    await _openStudyTray(tester);
    await tester.ensureVisible(find.text('Ask AI about this note'));
    await tester.tap(find.text('Ask AI about this note'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Make flashcards'));
    await tester.pumpAndSettle();

    expect(aiTutor.flashcardCalls, 1);
    expect(canvasRepository.savedNote?.flashcards, hasLength(6));
    expect(find.text('1. What does the equation describe?'), findsOneWidget);
    await tester.tap(find.text('1. What does the equation describe?'));
    await tester.pumpAndSettle();
    expect(find.text('A relationship between variables.'), findsOneWidget);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ask AI about this note'));
    await tester.pumpAndSettle();
    expect(find.text('1. What does the equation describe?'), findsOneWidget);
  });

  testWidgets('Canvas stroke edits can be undone and redone', (tester) async {
    IconButton historyButton(String tooltip) => tester.widget<IconButton>(
      find
          .ancestor(
            of: find.byTooltip(tooltip),
            matching: find.byType(IconButton),
          )
          .first,
    );
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          modelServiceProvider.overrideWithValue(_FakeModelService()),
          canvasRepositoryProvider.overrideWithValue(_FakeCanvasRepository()),
        ],
        child: const MaterialApp(home: CanvasScreen()),
      ),
    );
    await tester.pump();

    final undo = historyButton('Undo stroke edit');
    final redo = historyButton('Redo stroke edit');
    expect(undo.onPressed, isNull);
    expect(redo.onPressed, isNull);

    await tester.drag(
      find
          .descendant(
            of: find.byType(InteractiveViewer),
            matching: find.byType(GestureDetector),
          )
          .first,
      const Offset(80, 40),
    );
    await tester.pump();
    expect(historyButton('Undo stroke edit').onPressed, isNotNull);

    await tester.tap(find.byTooltip('Undo stroke edit'));
    await tester.pump();
    expect(historyButton('Undo stroke edit').onPressed, isNull);
    expect(historyButton('Redo stroke edit').onPressed, isNotNull);

    await tester.tap(find.byTooltip('Redo stroke edit'));
    await tester.pump();
    expect(historyButton('Undo stroke edit').onPressed, isNotNull);
    expect(historyButton('Redo stroke edit').onPressed, isNull);
  });

  testWidgets('Canvas eraser edits are undoable', (tester) async {
    final repository = _FakeCanvasRepository();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          modelServiceProvider.overrideWithValue(_FakeModelService()),
          canvasRepositoryProvider.overrideWithValue(repository),
        ],
        child: const MaterialApp(home: CanvasScreen()),
      ),
    );
    await tester.pump();

    final gestureTarget = find
        .descendant(
          of: find.byType(InteractiveViewer),
          matching: find.byType(GestureDetector),
        )
        .first;
    await tester.drag(gestureTarget, const Offset(120, 0));
    await tester.pump();
    await tester.tap(find.byTooltip('Save note'));
    await tester.pumpAndSettle();
    expect(repository.savedNote?.strokes, hasLength(1));

    await tester.ensureVisible(find.byKey(const ValueKey('quick-eraser')));
    await tester.tap(find.byKey(const ValueKey('quick-eraser')));
    await tester.pump();
    expect(
      tester
          .widget<IconButton>(find.byKey(const ValueKey('quick-eraser')))
          .isSelected,
      isTrue,
    );
    await tester.drag(gestureTarget, const Offset(120, 0));
    await tester.pump();
    await tester.tap(find.byTooltip('Save note'));
    await tester.pumpAndSettle();
    expect(repository.savedNote?.strokes, isEmpty);

    await tester.ensureVisible(find.byTooltip('Undo stroke edit'));
    await tester.tap(find.byTooltip('Undo stroke edit'));
    await tester.pump();
    await tester.tap(find.byTooltip('Save note'));
    await tester.pumpAndSettle();
    expect(repository.savedNote?.strokes, hasLength(1));
  });

  testWidgets('Pro can select a canvas region and send it to CAD', (
    tester,
  ) async {
    final model = _FakeModelService();
    Rect? selectedRegion;
    Uint8List? sentImage;
    const imageBytes = [137, 80, 78, 71, 13, 10, 26, 10];
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          modelServiceProvider.overrideWithValue(model),
          subscriptionStatusProvider.overrideWithValue(
            const SubscriptionStatus(isPro: true),
          ),
          cadInkImageCaptureProvider.overrideWithValue((region) async {
            selectedRegion = region;
            return Uint8List.fromList(imageBytes);
          }),
        ],
        child: MaterialApp(
          home: const CanvasScreen(),
          onGenerateRoute: (settings) {
            if (settings.name != '/cad') return null;
            sentImage = settings.arguments as Uint8List;
            return MaterialPageRoute<void>(
              builder: (_) => const Scaffold(body: Text('CAD input received')),
            );
          },
        ),
      ),
    );
    await tester.pump();

    await tester.dragFrom(const Offset(195, 300), const Offset(80, 30));
    await tester.pump(const Duration(milliseconds: 901));
    await tester.pump();
    await _openStudyTray(tester);
    await tester.ensureVisible(find.text('Generate CAD from this sketch'));
    await tester.tap(find.text('Generate CAD from this sketch'));
    await tester.pump();
    expect(
      find.text('Draw a rectangle around the sketch area to send to CAD.'),
      findsOneWidget,
    );
    expect(find.text('Recognition:'), findsNothing);

    await tester.dragFrom(const Offset(195, 300), const Offset(150, 80));
    await tester.pump();
    expect(find.text('Use region'), findsOneWidget);
    await tester.tap(find.text('Use region'));
    await tester.pumpAndSettle();

    expect(selectedRegion, isNotNull);
    expect(selectedRegion!.width, greaterThan(12));
    expect(selectedRegion!.height, greaterThan(12));
    expect(sentImage, orderedEquals(imageBytes));
    expect(find.text('CAD input received'), findsOneWidget);
  });

  testWidgets('Explicit online molecule lookup can insert a saved 2D diagram', (
    tester,
  ) async {
    final model = _FakeModelService(text: 'Caffeine');
    final pubChem = _FakePubChemService();
    final repository = _FakeCanvasRepository();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          modelServiceProvider.overrideWithValue(model),
          pubChemServiceProvider.overrideWithValue(pubChem),
          canvasRepositoryProvider.overrideWithValue(repository),
        ],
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
    await tester.pump(const Duration(milliseconds: 901));
    await tester.pump();
    expect(pubChem.lookupNames, isEmpty);
    expect(pubChem.fetch3dCalls, 0);
    await _openStudyTray(tester);
    expect(find.text('Caffeine'), findsOneWidget);
    await _openStudyTray(tester);
    final lookup = find.byKey(const ValueKey('pubchem-lookup'));
    await tester.ensureVisible(lookup);
    await tester.tap(lookup);
    await tester.pumpAndSettle();
    expect(pubChem.lookupNames, ['caffeine']);
    expect(find.text('3D molecular models are a Pro feature.'), findsOneWidget);
    expect(find.text('Add 2D structure to canvas'), findsOneWidget);

    await tester.ensureVisible(find.text('Add 2D structure to canvas'));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.text('Add 2D structure to canvas'));
      await Future<void>.delayed(const Duration(milliseconds: 250));
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(pubChem.fetch2dCalls, 1);
    expect(find.textContaining('Could not load diagram'), findsNothing);
    expect(find.text('Unsaved changes'), findsOneWidget);
    await tester.tap(find.byTooltip('Save note'));
    await tester.pumpAndSettle();
    final note = repository.savedNote!;
    expect(note.diagrams.single.imageBase64,isNotEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.pumpWidget(ProviderScope(overrides:[
      modelServiceProvider.overrideWithValue(model),
      pubChemServiceProvider.overrideWithValue(pubChem),
      canvasRepositoryProvider.overrideWithValue(repository),
    ],child:MaterialApp(home:CanvasScreen(noteId:note.id))));
    await tester.pump();
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 250));
    });
    await tester.pump();
    expect(pubChem.lookupNames,['caffeine']);
    expect(pubChem.fetch2dCalls,1);
    expect(pubChem.fetch3dCalls,0);
    expect(find.textContaining('Could not load diagram'),findsNothing);
  });

  testWidgets('Pro molecule lookup requests a 3D structure', (tester) async {
    final model = _FakeModelService(text: 'Caffeine');
    final pubChem = _FakePubChemService();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          modelServiceProvider.overrideWithValue(model),
          pubChemServiceProvider.overrideWithValue(pubChem),
          subscriptionStatusProvider.overrideWithValue(
            const SubscriptionStatus(isPro: true),
          ),
        ],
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
    await tester.pump(const Duration(milliseconds: 901));
    await tester.pump();

    expect(pubChem.lookupNames, isEmpty);
    expect(pubChem.fetch3dCalls, 0);
    await _openStudyTray(tester);
    final lookup = find.byKey(const ValueKey('pubchem-lookup'));
    await tester.ensureVisible(lookup);
    await tester.tap(lookup);
    await tester.pumpAndSettle();
    expect(pubChem.lookupNames, ['caffeine']);
    expect(pubChem.fetch3dCalls, 1);
    expect(find.text('3D molecular models are a Pro feature.'), findsNothing);
  });

  testWidgets('Ink-only reopen recognizes locally, lookup failure preserves manual retry', (tester) async {
    final model = _FakeModelService(text:'Compound: Sample A 17');
    final pubChem = _FakePubChemService();
    final repository = _FakeCanvasRepository()
      ..savedNote = CanvasNote(
        id:'chemistry-reopen', title:'Chemistry',
        strokes: const [CanvasStroke(points:[CanvasPoint(x:20,y:30,timestamp:10),CanvasPoint(x:70,y:50,timestamp:20)], colorValue:0xff000000,width:2)],
        createdAt:DateTime.utc(2026),updatedAt:DateTime.utc(2026),
      );
    final pending = Completer<PubChemCompound?>();
    pubChem.deferredLookup = pending;
    await tester.pumpWidget(ProviderScope(overrides:[
      modelServiceProvider.overrideWithValue(model),
      pubChemServiceProvider.overrideWithValue(pubChem),
      canvasRepositoryProvider.overrideWithValue(repository),
    ],child:const MaterialApp(home:CanvasScreen(noteId:'chemistry-reopen'))));
    await tester.pump();
    await tester.pump(const Duration(milliseconds:901));
    await tester.pump();
    await _openStudyTray(tester);
    final lookup=find.byKey(const ValueKey('pubchem-lookup'));
    await tester.ensureVisible(lookup);
    expect(pubChem.lookupNames,isEmpty);
    expect(find.text('Detected compound: Sample A 17'),findsOneWidget);
    await tester.tap(lookup);
    await tester.pump();
    expect(pubChem.lookupNames,['Sample A 17']);
    expect(tester.widget<OutlinedButton>(lookup).onPressed,isNull);
    final analyze = find.widgetWithIcon(IconButton, Icons.auto_awesome).first;
    expect(tester.widget<IconButton>(analyze).onPressed,isNotNull);
    // Local recognition is complete even with the network lookup stalled.
    await tester.tap(find.byTooltip('Visualize recognized text'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text,'Compound: Sample A 17');
    await tester.pageBack(); await tester.pumpAndSettle();
    pending.completeError(StateError('network unavailable'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(lookup);
    expect(tester.widget<OutlinedButton>(lookup).onPressed,isNotNull);
    expect(find.textContaining('Online lookup failed'),findsOneWidget);
    await tester.tap(find.byTooltip('Save note'));
    await tester.pumpAndSettle();
    expect(repository.savedNote!.recognizedText,'Compound: Sample A 17');
    expect(repository.savedNote!.strokes.length,1);
    expect(pubChem.lookupNames,['Sample A 17']);
  });

  testWidgets('Old PubChem response cannot repopulate changed ink', (tester) async {
    final model = _FakeModelService(text:'Caffeine');
    final pubChem = _FakePubChemService();
    final pending = Completer<PubChemCompound?>();
    pubChem.deferredLookup = pending;
    await tester.pumpWidget(ProviderScope(overrides:[
      modelServiceProvider.overrideWithValue(model), pubChemServiceProvider.overrideWithValue(pubChem),
    ],child:const MaterialApp(home:CanvasScreen())));
    await tester.pump();
    final canvas = find.descendant(of:find.byType(InteractiveViewer),matching:find.byType(GestureDetector)).first;
    await tester.drag(canvas,const Offset(80,40));
    await tester.pump(const Duration(milliseconds:901)); await tester.pump();
    await _openStudyTray(tester);
    final lookup = find.byKey(const ValueKey('pubchem-lookup'));
    await tester.ensureVisible(lookup); await tester.tap(lookup); await tester.pump();
    expect(pubChem.lookupNames,['caffeine']);
    await tester.drag(canvas,const Offset(100,25));
    await tester.pump(const Duration(milliseconds:901)); await tester.pump();
    pending.complete(pubChem.sample);
    await tester.pumpAndSettle();
    expect(pubChem.lookupNames,['caffeine']);
    expect(find.text('Add 2D structure to canvas'),findsNothing);
    await tester.ensureVisible(lookup);
    expect(tester.widget<OutlinedButton>(lookup).onPressed,isNotNull);
  });

}

class _FakeOnboardingRepository implements OnboardingRepository {
  _FakeOnboardingRepository({this.completed = false});

  bool completed;

  @override
  Future<bool> hasCompletedIntro() async => completed;

  @override
  Future<void> markIntroComplete() async => completed = true;
}

class _FakeModelService implements ModelService {
  _FakeModelService({this.text = 'y = x^2', this.alternatives = const [], this.error,this.firstResult,this.laterResult,this.laterFuture,this.responsesByCall=const {}});

  final String text;
  final List<String> alternatives;
  final String? error;
  final Completer<RecognitionResult>? firstResult;
  final RecognitionResult? laterResult;
  final Completer<RecognitionResult>? laterFuture;
  final Map<int,RecognitionResult> responsesByCall;
  int mathCalls = 0;
  bool? lastMathExpanded;
  RecognitionResult? lastMathResult;
  @override
  Future<RecognitionResult> recognizeMathSymbols(
    List<List<InkSample>> strokes, {
    required double writingWidth,
    required double writingHeight,
    bool expanded = true,
  }) async {
    mathCalls++;
    lastMathExpanded = expanded;
    return lastMathResult = const MathSymbolOcr().recognize(strokes, expanded: expanded);
  }
  int loads = 0;
  @override
  Future<bool> load() async { loads++; return true; }
  int calls = 0;
  List<List<InkSample>>? lastStrokes;
  Size? lastWritingArea;

  @override
  Future<RecognitionResult> recognizeContent(
    List<List<InkSample>> strokes, {
    required double writingWidth,
    required double writingHeight,
    String preContext = '',
  }) async {
    calls++;
    lastStrokes = strokes.map((stroke) => List<InkSample>.of(stroke)).toList();
    lastWritingArea = Size(writingWidth, writingHeight);
    if (calls == 1 && firstResult != null) return firstResult!.future;
    if (responsesByCall.containsKey(calls)) return responsesByCall[calls]!;
    if (calls > 1 && laterFuture != null) return laterFuture!.future;
    if (calls > 1 && laterResult != null) return laterResult!;
    return RecognitionResult(text: text, alternatives: alternatives, error: error);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakePubChemService implements PubChemService {
  int fetch2dCalls = 0;
  int fetch3dCalls = 0;

  final lookupNames = <String>[];
  Completer<PubChemCompound?>? deferredLookup;
  @override
  Future<PubChemCompound?> lookup(String compoundName) async {
    lookupNames.add(compoundName);
    return deferredLookup == null ? sample : await deferredLookup!.future;
  }

  PubChemCompound get sample => PubChemCompound(
    cid: 2519,
    title: 'Caffeine',
    molecularFormula: 'C8H10N4O2',
    smiles: 'Cn1c(=O)c2c(ncn2C)n(C)c1=O',
    iupacName: '1,3,7-trimethylpurine-2,6-dione',
    structureImage: Uri.parse('https://example.com/caffeine.png'),
  );

  int smilesLookups = 0;

  @override
  Future<PubChemCompound?> lookupSmiles(String smiles) async {
    smilesLookups++;
    return lookup('Caffeine');
  }

  @override
  Future<String?> fetch3dSdf(int cid) async {
    fetch3dCalls++;
    return null;
  }

  @override
  void close() {}

  @override
  Future<Uint8List> fetch2dStructure(int cid) async {
    fetch2dCalls++;
    return base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR4nGP4z8DwHwAFAAH/iZk9HQAAAABJRU5ErkJggg==',
    );
  }
}

class _FakeMathpixService implements MathpixService {
  int calls = 0;
  int moleculeCalls = 0;
  Uint8List? lastImage;

  @override
  Future<String> recognizeImage(Uint8List image) async {
    calls++;
    lastImage = image;
    return 'y = x^2';
  }

  @override
  Future<String> recognizeMoleculeImage(Uint8List image) async {
    moleculeCalls++;
    lastImage = image;
    return 'CCO';
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeMathSolverService extends MathSolverService {
  _FakeMathSolverService()
    : super(baseUrl: null, isPro: () => true, accessToken: () => 'token');

  int calls = 0;
  String? lastEquation;

  @override
  Future<String> solve(String equation) async {
    calls++;
    lastEquation = equation;
    return 'x = -sqrt(y), x = sqrt(y)';
  }
}

class _FakeAiTutorService extends AiTutorService {
  _FakeAiTutorService() : super(baseUrl: null, accessToken: () => null);

  int flashcardCalls = 0;

  @override
  Future<AiTutorAnswer> generateFlashcards({
    required String context,
    required String title,
  }) async {
    flashcardCalls++;
    return const AiTutorAnswer(
      flashcards: [
        AiStudyFlashcard(
          front: 'What does the equation describe?',
          back: 'A relationship between variables.',
        ),
        AiStudyFlashcard(front: 'Card 2', back: 'Answer 2'),
        AiStudyFlashcard(front: 'Card 3', back: 'Answer 3'),
        AiStudyFlashcard(front: 'Card 4', back: 'Answer 4'),
        AiStudyFlashcard(front: 'Card 5', back: 'Answer 5'),
        AiStudyFlashcard(front: 'Card 6', back: 'Answer 6'),
      ],
    );
  }
}

class _FakeCanvasRepository extends CanvasRepository {
  CanvasNote? savedNote;
  final savedPins = <SavedFormulaPin>[];
  final savedStudy = <String,StudyContent>{};
  final savedReviews = <String,ReviewRecord>{};
  final savedSources=<StudySource>[];
  final savedAnnotations=<SourceAnnotation>[];
  @override
  Future<List<StudySource>> listReadingSources(String noteId,String? ownerId) async=>savedSources.where((s)=>s.noteId==noteId).toList();
  @override
  Future<StudySource> addReadingSource(String noteId,String? ownerId,StudySourceDraft draft) async {
    if(savedNote?.id!=noteId)throw StateError('Missing note');
    final source=StudySource(id:CanvasNote.createId(),noteId:noteId,draft:draft);
    savedSources.add(source);return source;
  }
  @override
  Future<List<SourceAnnotation>> listSourceAnnotations(String noteId,String sourceId,String? ownerId) async=>savedAnnotations.where((a)=>a.sourceId==sourceId).toList();
  @override
  Future<SourceAnnotation> saveSourceAnnotation(String noteId,String sourceId,String? ownerId,int start,int end,String comment) async {
    final source=savedSources.singleWhere((s)=>s.id==sourceId&&s.noteId==noteId);
    final annotation=SourceAnnotation.create(source,id:CanvasNote.createId(),start:start,end:end,comment:comment);
    savedAnnotations.add(annotation);return annotation;
  }
  @override
  Future<({List<CanvasFlashcard> cards,bool added})> appendExcerptCard(String noteId,String? ownerId,CanvasFlashcard card) async {
    if(savedNote?.id!=noteId)throw StateError('Missing note');
    final cards=List<CanvasFlashcard>.of(savedNote!.flashcards);
    if(cards.any((c)=>c.front==card.front&&c.back==card.back))return (cards:cards,added:false);
    cards.add(card);
    savedNote=CanvasNote.fromRow({...savedNote!.toRow(),'flashcards_json':jsonEncode(cards.map((c)=>c.toJson()).toList())});
    return (cards:cards,added:true);
  }
  @override
  Future<List<ReviewRecord>> listCardReviews(String? ownerId) async => savedReviews.values.toList();
  @override
  Future<ReviewProgress> recordCardReview(String noteId,String? ownerId,CanvasFlashcard card,RecallRating rating,DateTime at) async {
    if (savedNote?.id != noteId) throw StateError('Missing note');
    final entry=ReviewCard(noteId:noteId,noteTitle:'',card:card);
    final current=savedReviews[entry.identity]?.progress??const ReviewProgress.newCard();
    final next=current.rate(rating,at);
    savedReviews[entry.identity]=ReviewRecord(noteId:noteId,cardKey:entry.key,progress:next);
    return next;
  }
  CanvasNote _hydrate(CanvasNote note) => CanvasNote.fromRow({
    ...note.toRow(),
    if(savedStudy.containsKey(note.id)) 'study_payload':savedStudy[note.id]!.encode(),
  });
  @override
  Future<void> saveStudyContent(String noteId,String? ownerId,StudyContent study, {
    required StudyContent expected,
  }) async {
    if(savedNote?.id!=noteId) throw StateError('Missing note');
    final current = savedStudy[noteId] ?? const StudyContent.empty();
    if (current.encode() == study.encode()) return;
    if (current.encode() != expected.encode()) throw StudyContentConflict(current);
    savedStudy[noteId]=study;
  }
  int savedQuestionWrites = 0;
  @override
  Future<StudyContent> appendSourceQuestion(String noteId, String? ownerId, StudySource source,
      SourceAnnotation excerpt, String reviewed) async {
    savedQuestionWrites++;
    final stored = savedSources.singleWhere((s) => s.id == source.id && s.noteId == noteId);
    return appendStudySection(noteId, ownerId,
      StudySection.savedQuestion(SavedSourceQuestion.fromSource(stored, excerpt, reviewed)));
  }
  @override
  Future<StudyContent> appendStudySection(String noteId,String? ownerId,StudySection section) async {
    final current = savedStudy[noteId] ?? const StudyContent.empty();
    if (current.sections.any((s) => s.title == section.title && s.text == section.text)) return current;
    final updated = StudyContent.create([...current.sections, section], current.subjects);
    savedStudy[noteId] = updated;
    return updated;
  }
  @override
  Future<List<SavedFormulaPin>> listFormulaPins(String noteId, String? ownerId) async =>
    savedNote?.id == noteId ? List.of(savedPins) : [];
  @override
  Future<void> saveFormulaPin(String noteId, String? ownerId, FormulaSnapshot snapshot) async {
    if (savedNote?.id != noteId) throw StateError('Missing note');
    savedPins.add(SavedFormulaPin(id: CanvasNote.createId(), payload: snapshot.encode(), createdAt: DateTime.now()));
  }
  @override
  Future<void> saveVectorPin(String noteId, String? ownerId, VectorSnapshot snapshot) async {
    if (savedNote?.id != noteId) throw StateError('Missing note');
    savedPins.add(SavedFormulaPin(id: CanvasNote.createId(), payload: snapshot.encode(), createdAt: DateTime.now()));
  }
  @override
  Future<void> saveChemistryPin(String noteId, String? ownerId, ChemistrySnapshot snapshot) async {
    if (savedNote?.id != noteId) throw StateError('Missing note');
    savedPins.add(SavedFormulaPin(id: CanvasNote.createId(), payload: snapshot.encode(), createdAt: DateTime.now()));
  }
  @override
  Future<void> saveExperimentPin(String noteId, String? ownerId, ExperimentSnapshot snapshot) async {
    if (savedNote?.id != noteId) throw StateError('Missing note');
    savedPins.add(SavedFormulaPin(id: CanvasNote.createId(), payload: snapshot.encode(), createdAt: DateTime.now()));
  }
  @override
  Future<void> removeFormulaPin(String noteId, String? ownerId, String pinId) async =>
    savedPins.removeWhere((pin) => pin.id == pinId);

  @override
  Future<void> save(CanvasNote note, {bool claimGuest = false}) async => savedNote = note;

  @override
  Future<CanvasNote?> getById(String id, {String? ownerId}) async =>
      savedNote?.id == id ? _hydrate(savedNote!) : null;

  @override
  Future<void> updateRecognizedText(String noteId, String text, {String? ownerId}) async {}

  @override
  Future<List<CanvasNote>> listNotesForUser(String userId) async => const [];

  @override
  Future<List<CanvasNote>> listNotebookSummaries({String? ownerId}) => listNotes(ownerId: ownerId);
  @override
  Future<List<CanvasNote>> listNotes({String? ownerId}) async =>
      savedNote == null ? const [] : [_hydrate(savedNote!)];
}


class _FailOnceCanvasRepository extends _FakeCanvasRepository {
  bool failed = false;
  @override
  Future<void> save(CanvasNote note, {bool claimGuest = false}) async {
    if (!failed) {
      failed = true;
      throw StateError('simulated storage failure');
    }
    await super.save(note);
  }
}

class _SlowCanvasRepository extends _FakeCanvasRepository {
  final first = Completer<void>();
  final writes = <CanvasNote>[];

  @override
  Future<void> save(CanvasNote note, {bool claimGuest = false}) async {
    writes.add(note);
    if (writes.length == 1) await first.future;
    await super.save(note);
  }
}

class _ListCanvasRepository extends CanvasRepository {
  _ListCanvasRepository(this.notes);
  final List<CanvasNote> notes;
  String? lastOpened;
  final links=<({String source,String target,StudyRelation relation})>[];
  @override
  Future<void> addStudyConnection(String source,String target,String? ownerId,StudyRelation relation) async {
    links.add((source:source,target:target,relation:relation));
  }
  @override
  Future<List<StudyConnection>> listStudyConnections(String id,String? ownerId) async => [
    for(final link in links)
      if(link.source==id||link.target==id)
        StudyConnection(id:'link',otherNoteId:link.source==id?link.target:link.source,
          otherTitle:notes.firstWhere((n)=>n.id==(link.source==id?link.target:link.source)).title,
          relation:link.relation,outgoing:link.source==id),
  ];
  @override
  Future<List<CanvasNote>> listNotebookSummaries({String? ownerId}) => listNotes(ownerId: ownerId);
  @override
  Future<List<CanvasNote>> listNotes({String? ownerId}) async => List.of(notes);
  @override
  Future<CanvasNote?> getById(String id, {String? ownerId}) async {
    lastOpened=id;
    return notes.where((note)=>note.id==id).firstOrNull;
  }
  @override
  Future<void> save(CanvasNote note, {bool claimGuest = false}) async {
    notes.removeWhere((n)=>n.id==note.id);
    notes.add(note);
  }
}
