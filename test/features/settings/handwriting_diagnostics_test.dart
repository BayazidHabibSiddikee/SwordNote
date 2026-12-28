import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:swordnote/features/settings/domain/handwriting_diagnostics.dart';
import 'package:swordnote/features/settings/data/diagnostic_files.dart';
import 'package:swordnote/features/settings/presentation/student_settings_screen.dart';
import 'package:swordnote/features/settings/presentation/handwriting_diagnostics_screen.dart';
import 'package:swordnote/providers/model_providers.dart';
import 'package:swordnote/services/model/model_service.dart';
import 'package:swordnote/services/model/models.dart';

class _Model implements ModelService {
  bool ready = true;
  int calls = 0, downloads = 0;
  final inputs = <List<List<InkSample>>>[];
  @override
  Future<bool> isModelReady() async => ready;
  @override
  Future<bool> load() async {
    downloads++;
    return true;
  }

  @override
  Future<RecognitionResult> recognizeContent(
    List<List<InkSample>> strokes, {
    required double writingWidth,
    required double writingHeight,
    String preContext = '',
  }) async {
    calls++;
    inputs.add(strokes);
    expect(writingWidth, greaterThanOrEqualTo(48));
    expect(writingHeight, greaterThanOrEqualTo(48));
    return const RecognitionResult(text: 'F = mg', alternatives: ['F = ma']);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Files extends DiagnosticFiles {
  String? contents;
  @override
  Future<bool> save(String json) async {
    contents = json;
    return true;
  }
}

void main() {
  test(
    'benchmark schema has 30 planned rows, paired replay requires same ink',
    () {
      final session = DiagnosticSession();
      final prompt = DiagnosticPrompt.all[6];
      DiagnosticRun row(String id) => DiagnosticRun(
        inkId: id,
        device: 'Android',
        elapsedMs: 7,
        status: 'ok',
        candidates: ['F = mg'],
      );
      expect((jsonDecode(session.exportJson())['runs'] as List).length, 30);
      expect(
        () => session.record(1, prompt, 'selected-line', row('one')),
        throwsFormatException,
      );
      session.record(1, prompt, 'whole-page', row('one'));
      expect(
        () => session.record(1, prompt, 'selected-line', row('two')),
        throwsFormatException,
      );
      session.record(1, prompt, 'selected-line', row('one'));
      final runs = jsonDecode(session.exportJson())['runs'] as List;
      expect(runs.where((r) => r['status'] == 'native').length, 2);
      expect(runs.where((r) => r['status'] == 'pending').length, 28);
      expect(
        runs
            .where((r) => r['status'] == 'native')
            .map((r) => r['ink_id'])
            .toSet(),
        {'one'},
      );
      // Optional synthetic interoperability fixture, never a native accuracy measurement.
      final fixture =
          Platform.environment['SWORDNOTE_DIAGNOSTICS_TEST_FIXTURE'];
      if (fixture != null)
        File(fixture).writeAsStringSync(session.exportJson());
      session.record(1, prompt, 'whole-page', row('three'));
      expect(session.count, 1);
      expect(session.run(1, prompt, 'selected-line'), isNull);
      session.clearCase(1, prompt);
      expect(session.count, 0);
    },
  );

  test('capture preserves timestamps and dots, refuses crossing and empty selection', () {
    final ink = [
      [const InkSample(10, 20, 11), const InkSample(20, 20, 12)],
      [const InkSample(25, 25, 13)],
      [const InkSample(80, 80, 14)],
    ];
    final selected = diagnosticCapture(
      ink,
      region: const Rect.fromLTRB(5, 15, 30, 35),
    );
    expect(selected.strokes.map((s) => s.map((p) => p.timestamp).toList()), [
      [11, 12],
      [13],
    ]);
    expect(selected.strokes.last.single.x, 39);
    expect(selected.strokes.last.single.y, 29);
    expect(
      () => diagnosticCapture(ink, region: const Rect.fromLTRB(15, 15, 30, 35)),
      throwsFormatException,
    );
    expect(
      () => diagnosticCapture(ink, region: const Rect.fromLTRB(30, 30, 40, 40)),
      throwsFormatException,
    );
    expect(ink.length, 3);
  });

  test('narrow notation normalization does not confuse case or operators', () {
    expect(diagnosticLineMatches('heading\nW = 1/2mv^2', 'W = ½mv²'), true);
    expect(diagnosticLineMatches('V = lR', 'V = IR'), false);
    expect(diagnosticLineMatches('F + mg', 'F = mg'), false);
  });

  testWidgets(
    'Settings diagnostics uses explicit offline recognition, discards canceled ink and exports reviewed rows',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final model = _Model(), files = _Files();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            modelServiceProvider.overrideWithValue(model),
            diagnosticFilesProvider.overrideWithValue(files),
          ],
          child: const MaterialApp(home: StudentSettingsScreen()),
        ),
      );
      await tester.pumpAndSettle();
      final link = find.text('Handwriting diagnostics');
      await tester.scrollUntilVisible(
        link,
        120,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(link);
      await tester.pumpAndSettle();
      await tester.tap(link);
      await tester.pumpAndSettle();
      expect(find.byType(HandwritingDiagnosticsScreen), findsOneWidget);
      final canvas = find.byKey(const ValueKey('diagnostic-ink'));
      Future<void> tapText(String label) async {
        final f = find.text(label);
        await Scrollable.ensureVisible(tester.element(f), alignment: 0.5);
        await tester.pumpAndSettle();
        await tester.tap(f);
        await tester.pumpAndSettle();
      }

      await tester.ensureVisible(canvas);
      await tester.pumpAndSettle();
      final canceled = await tester.startGesture(tester.getCenter(canvas));
      await canceled.moveBy(const Offset(30, 5));
      await canceled.cancel();
      await tester.pumpAndSettle();
      await tester.tapAt(tester.getCenter(canvas));
      await tester.pumpAndSettle();
      final run = find.widgetWithText(FilledButton, 'Recognize whole sample');
      expect(tester.widget<FilledButton>(run).onPressed, isNull);
      await tapText(
        'I have set up the model and disconnected internet access.',
      );
      await tapText('Recognize whole sample');
      expect(model.calls, 1);
      expect(model.downloads, 0);
      expect(model.inputs.single.single, hasLength(1));
      expect(find.text('1. F = mg'), findsOneWidget);
      await tapText('No');
      await tapText('Review & export JSON');
      expect(find.text('Review diagnostics export'), findsOneWidget);
      expect(files.contents, isNull);
      await tester.tap(find.text('Cancel').last);
      await tester.pumpAndSettle();
      expect(files.contents, isNull);
      await tapText('Review & export JSON');
      await tester.tap(find.text('Save JSON'));
      await tester.pumpAndSettle();
      final rows = jsonDecode(files.contents!)['runs'] as List;
      final measured = rows.where((r) => r['status'] == 'native').single;
      expect(measured['case_id'], 'writer-1-weight');
      expect(measured['correction_needed'], false);
      expect(measured['candidates'], ['F = mg', 'F = ma']);
      expect(measured['visual_check'], 'not-attempted');
      expect(rows.length, 30);
      expect(tester.takeException(), isNull);
    },
    variant: const TargetPlatformVariant({TargetPlatform.android}),
  );

  testWidgets(
    'paired selection reuses frozen ink and missing model never downloads',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final model = _Model(), files = _Files();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            modelServiceProvider.overrideWithValue(model),
            diagnosticFilesProvider.overrideWithValue(files),
          ],
          child: const MaterialApp(home: HandwritingDiagnosticsScreen()),
        ),
      );
      await tester.pumpAndSettle();
      Future<void> tapText(String label) async {
        final f = find.text(label);
        await Scrollable.ensureVisible(tester.element(f), alignment: 0.5);
        await tester.pumpAndSettle();
        await tester.tap(f);
        await tester.pumpAndSettle();
      }

      await tapText(
        'I have set up the model and disconnected internet access.',
      );
      await tapText('1. weight');
      await tester.tap(find.text('7. mixed-prose').last);
      await tester.pumpAndSettle();
      final canvas = find.byKey(const ValueKey('diagnostic-ink'));
      await tester.ensureVisible(canvas);
      await tester.pumpAndSettle();
      final rect = tester.getRect(canvas);
      await tester.tapAt(rect.topLeft + const Offset(35, 30));
      await tester.pump();
      await tester.tapAt(rect.topLeft + const Offset(140, 100));
      await tester.pump();
      await tapText('Recognize whole sample');
      expect(model.inputs.single, hasLength(2));
      await tapText('Select equation');
      await tester.ensureVisible(canvas);
      await tester.pumpAndSettle();
      final updated = tester.getRect(canvas);
      await tester.dragFrom(
        updated.topLeft + const Offset(100, 65),
        const Offset(80, 65),
      );
      await tester.pumpAndSettle();
      await tapText('Recognize selection');
      expect(model.inputs.last, hasLength(1));
      expect(
        model.inputs.first.last.single.timestamp,
        model.inputs.last.single.single.timestamp,
      );
      await tapText('Review & export JSON');
      await tester.tap(find.text('Save JSON'));
      await tester.pumpAndSettle();
      final measured = (jsonDecode(files.contents!)['runs'] as List)
          .where((r) => r['status'] == 'native')
          .toList();
      expect(measured.length, 2);
      expect(measured.map((r) => r['ink_id']).toSet(), hasLength(1));
      model.ready = false;
      await tapText('Restart case (replace results)');
      await tester.ensureVisible(canvas);
      await tester.pumpAndSettle();
      await tester.tapAt(tester.getCenter(canvas));
      await tester.pumpAndSettle();
      await tapText('Recognize whole sample');
      expect(model.calls, 2);
      expect(model.downloads, 0);
      expect(find.textContaining('Status: unavailable'), findsOneWidget);
    },
    variant: const TargetPlatformVariant({TargetPlatform.android}),
  );
}
