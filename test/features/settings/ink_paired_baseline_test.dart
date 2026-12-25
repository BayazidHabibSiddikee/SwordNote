import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/canvas/domain/ink_region_capture.dart';
import 'package:swordnote/features/settings/data/ink_training_files.dart';
import 'package:swordnote/features/settings/domain/handwriting_diagnostics.dart';
import 'package:swordnote/features/settings/domain/ink_baseline.dart';
import 'package:swordnote/features/settings/domain/ink_training.dart';
import 'package:swordnote/features/settings/presentation/ink_baseline_screen.dart';
import 'package:swordnote/services/model/model_service.dart';
import 'package:swordnote/services/model/models.dart';

import 'ink_baseline_test.dart' show batch;

class CapturedCall {
  CapturedCall(this.ink, this.area, this.context);
  final List<List<InkSample>> ink;
  final Size area;
  final String context;
}

class PairedFake implements ModelService {
  final calls = <CapturedCall>[];
  int loads = 0, closes = 0;
  bool ready = true;
  bool fixedUnavailable = false;
  bool notebookUnavailable = false;
  bool reverseAccuracy = false;

  @override
  Future<bool> isModelReady() async => ready;
  @override
  Future<bool> load() async {
    loads++;
    return ready;
  }

  @override
  Future<void> unload() async {
    closes++;
  }

  @override
  Future<RecognitionResult> recognizeContent(
    List<List<InkSample>> strokes, {
    required double writingWidth,
    required double writingHeight,
    String preContext = '',
  }) async {
    final area = Size(writingWidth, writingHeight);
    calls.add(CapturedCall(strokes, area, preContext));
    final fixed = area == const Size(320, 180);
    if (fixed ? fixedUnavailable : notebookUnavailable) {
      throw StateError('Unavailable');
    }
    final exact = fixed == reverseAccuracy;
    return RecognitionResult.fromCandidates(
      exact ? ['F = mg'] : ['F + mg', 'F = mg'],
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class PairFiles extends InkTrainingFiles {
  int imports = 0;
  String? fixedSaved, pairedSaved;
  bool succeed = true;
  @override
  bool get available => true;
  @override
  Future<InkTrainingBatch?> chooseAndRead() async {
    imports++;
    return batch();
  }

  @override
  Future<bool> saveBenchmark(String report) async {
    fixedSaved = report;
    return succeed;
  }

  @override
  Future<bool> savePairedBenchmark(String report) async {
    pairedSaved = report;
    return succeed;
  }
}

List<List<List<num>>> points(InkRegionCapture c) => [
  for (final stroke in c.strokes)
    [
      for (final p in stroke) [p.x, p.y, p.timestamp],
    ],
];

void main() {
  test('shared notebook crop preserves all positions and timing, handles dots and rejects invalid ink', () {
    final ink = [
      [const InkSample(-20, 10, 1), const InkSample(-10, 20, 2)],
      [const InkSample(30, 5, 3)],
      [const InkSample(35, 80, 4)],
    ];
    final crop = InkRegionCapture.notebook(ink);
    expect(crop.writingArea, const Size(103, 123));
    expect(points(crop), [
      [
        [24, 29, 1],
        [34, 39, 2],
      ],
      [
        [74, 24, 3],
      ],
      [
        [79, 99, 4],
      ],
    ]);
    expect(ink.first.first.x, -20);
    expect(() => crop.strokes.first.clear(), throwsUnsupportedError);
    expect(() => InkRegionCapture.notebook([]), throwsFormatException);
    expect(
      () => InkRegionCapture.notebook([
        [const InkSample(double.nan, 0, 1)],
      ]),
      throwsFormatException,
    );
    final dot = InkRegionCapture.notebook([
      [const InkSample(2, 7, 11)],
    ]);
    expect(dot.writingArea, const Size(48, 48));
    expect(points(dot), [
      [
        [24, 24, 11],
      ],
    ]);
    // Diagnostic selected input takes only contained complete strokes, then
    // invokes the same production crop; it does not reuse the whole-page area.
    final whole = diagnosticCapture(ink);
    final selected = diagnosticCapture(
      ink,
      region: const Rect.fromLTRB(-25, 0, 32, 30),
    );
    expect(points(whole), points(crop));
    expect(whole.writingArea, crop.writingArea);
    expect(selected.writingArea, const Size(98, 63));
    expect(selected.strokes.length, 2);
    expect(
      () => diagnosticCapture(ink, region: const Rect.fromLTRB(-15, 0, 32, 30)),
      throwsFormatException,
    );
  });

  test('both replay modes use one recognizer and same frozen timebase; order is explicit', () async {
    final source = batch(), baseline = InkBaseline(source);
    final model = PairedFake();
    final p = await baseline.measurePair(
      source.samples.first,
      InkBaselineLanguage.english,
      model,
      notebookFirst: false,
    );
    expect(model.calls.map((c) => c.area), [
      const Size(320, 180),
      const Size(60, 68),
    ]);
    expect(p.notebookArea, const Size(60, 68));
    final fixed = model.calls.first.ink, cropped = model.calls.last.ink;
    expect(fixed.first.single.x, 8);
    expect(cropped.first.single.x, 24);
    expect(cropped.first.single.y, 24);
    expect(cropped.last.last.x, 36);
    expect(cropped.last.last.y, 44);
    expect(
      fixed.map((s) => s.map((p) => p.timestamp).toList()).toList(),
      cropped.map((s) => s.map((p) => p.timestamp).toList()).toList(),
    );
    expect(fixed.last.last.timestamp - fixed.first.single.timestamp, 35);
    expect(model.calls.every((c) => c.context == ''), true);
    expect(p.firstImproved, true);
    expect(p.firstRegressed, false);
    expect(p.fixed.exactTopFive, true);
    expect(model.loads, 0);
    final reverse = await baseline.measurePair(
      source.samples.first,
      InkBaselineLanguage.english,
      model,
      notebookFirst: true,
    );
    expect(model.calls.skip(2).map((c) => c.area), [
      const Size(60, 68),
      const Size(320, 180),
    ]);
    expect(reverse.firstImproved, true);
    expect(source.samples.first.strokes.first.single.x, 8);
    expect(
      jsonDecode(baseline.pairedReport([p, reverse]))['pairs'][1]['order'],
      ['notebook-padded', 'fixed-320x180'],
    );
    expect(
      () => baseline.measurePair(
        source.samples[1],
        InkBaselineLanguage.english,
        model,
        notebookFirst: true,
      ),
      throwsArgumentError,
    );
  });

  test('synthetic Dart exported fixed and paired reports are available for offline scorer integration', () async {
    final source = batch(),
        baseline = InkBaseline(source),
        model = PairedFake();
    final fixed = await baseline.measure(
      source.samples.first,
      InkBaselineLanguage.english,
      model,
    );
    final p = await baseline.measurePair(
      source.samples.first,
      InkBaselineLanguage.english,
      model,
      notebookFirst: false,
    );
    final fixedJson = baseline.report([fixed]);
    final pairedJson = baseline.pairedReport([p]);
    expect(jsonDecode(fixedJson)['results'][0]['exactFirst'], false);
    expect(jsonDecode(pairedJson)['pairs'][0]['notebook']['exactFirst'], true);
    final directory = Platform.environment['SWORDNOTE_INK_REPORT_FIXTURE_DIR'];
    if (directory != null) {
      // Only synthetic, invented test material. Never write user samples.
      File('$directory/synthetic-fixed.json').writeAsStringSync(fixedJson);
      File('$directory/synthetic-paired.json').writeAsStringSync(pairedJson);
      File('$directory/synthetic-raw.json').writeAsStringSync(source.encode());
    }
  });

  test(
    'missing candidates and errors do not count as paired gains or losses',
    () async {
      final source = batch(), baseline = InkBaseline(source);
      final p = await baseline.measurePair(
        source.samples.first,
        InkBaselineLanguage.english,
        PairedFake()..fixedUnavailable = true,
        notebookFirst: false,
      );
      final q = await baseline.measurePair(
        source.samples.first,
        InkBaselineLanguage.english,
        PairedFake()..reverseAccuracy = true,
        notebookFirst: true,
      );
      final summary = InkPairSummary([p, q]);
      expect(p.comparable, false);
      expect(p.firstImproved, false);
      expect(p.fixed.edits, isNull);
      expect(q.firstRegressed, true);
      expect(summary.comparable, 1);
      expect(summary.improved, 0);
      expect(summary.regressed, 1);
      final json = baseline.pairedReport([p, q]);
      final parsed = jsonDecode(json);
      expect(parsed['kind'], 'swordnote-private-ink-paired-baseline');
      expect(parsed['notebookPadding'], 24);
      expect(parsed['pairs'][0]['fixed']['exactFirst'], isNull);
      expect(parsed['pairs'][0]['notebook']['exactFirst'], true);
      expect(json, isNot(contains('"strokes"')));
      expect(json, isNot(contains('timestamp')));
      // Stage 75's shape and results are unchanged and separate.
      expect(
        jsonDecode(baseline.report([p.fixed]))['kind'],
        'swordnote-private-ink-baseline',
      );
      expect(
        jsonDecode(baseline.report([p.fixed])).containsKey('pairs'),
        false,
      );
    },
  );

  testWidgets(
    'paired run is explicit, separately exportable, and retains earlier fixed results',
    (t) async {
      t.view.physicalSize = const Size(390, 844);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final files = PairFiles(), model = PairedFake();
      await t.pumpWidget(
        ProviderScope(
          overrides: [
            inkTrainingFilesProvider.overrideWithValue(files),
            inkBaselinePlatformProvider.overrideWithValue(true),
            inkBaselineModelFactoryProvider.overrideWithValue((_) => model),
          ],
          child: const MaterialApp(home: InkBaselineScreen()),
        ),
      );
      Future<void> tap(String key, {double direction = 180}) async {
        final f = find.byKey(ValueKey(key));
        if (f.evaluate().isEmpty) {
          await t.scrollUntilVisible(
            f,
            direction,
            scrollable: find.byType(Scrollable).first,
          );
        }
        await t.ensureVisible(f);
        await t.pumpAndSettle();
        await t.tap(f);
        await t.pumpAndSettle();
      }

      await tap('baseline-import');
      expect(
        t
            .widget<OutlinedButton>(
              find.byKey(const ValueKey('baseline-paired-en')),
            )
            .onPressed,
        isNull,
      );
      await tap('baseline-offline');
      model.ready = false;
      await tap('baseline-paired-en');
      expect(model.calls, isEmpty);
      expect(model.loads, 0);
      model.ready = true;
      await tap('baseline-run-en');
      expect(model.calls, hasLength(1));
      await tap('baseline-paired-en');
      expect(model.calls, hasLength(3));
      expect(model.calls.skip(1).map((c) => c.area), [
        const Size(320, 180),
        const Size(60, 68),
      ]);
      expect(find.text('Exact first: 0/1'), findsOneWidget);
      expect(find.text('Exact-first gains: 1 · losses: 0'), findsOneWidget);
      await tap('baseline-export-paired');
      expect(files.pairedSaved, isNull);
      await t.tap(find.text('Save private results'));
      await t.pumpAndSettle();
      final paired = jsonDecode(files.pairedSaved!);
      expect(paired['pairs'][0]['fixed']['exactFirst'], false);
      expect(paired['pairs'][0]['notebook']['exactFirst'], true);
      expect(files.fixedSaved, isNull);
      await tap('baseline-export', direction: -180);
      await t.tap(find.text('Save private results'));
      await t.pumpAndSettle();
      expect(jsonDecode(files.fixedSaved!)['results'][0]['exactFirst'], false);
      expect(jsonDecode(files.fixedSaved!).containsKey('pairs'), false);
      expect(model.loads, 0);
      expect(model.closes, 3);
    },
  );
}
