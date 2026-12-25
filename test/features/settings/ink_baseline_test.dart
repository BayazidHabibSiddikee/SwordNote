import 'dart:convert';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/settings/data/ink_training_files.dart';
import 'package:swordnote/features/settings/domain/ink_baseline.dart';
import 'package:swordnote/features/settings/domain/ink_training.dart';
import 'package:swordnote/features/settings/presentation/ink_baseline_screen.dart';
import 'package:swordnote/services/model/model_service.dart';
import 'package:swordnote/services/model/models.dart';

InkTrainingBatch batch() => InkTrainingBatch(
  writerId: 'a' * 32,
  samples: [
    for (final (id, script, label) in [
      ('b', InkScript.latin, 'F = mg'),
      ('c', InkScript.bangla, '১/৩ + ১/৪'),
      ('d', InkScript.mixed, 'ভর m'),
      ('e', InkScript.unknown, 'x'),
    ])
      InkTrainingSample(
        id: id * 32,
        promptId: 'weight',
        script: script,
        transcription: label,
        strokes: [
          [TrainingInkPoint(8, 10, 0)],
          [TrainingInkPoint(10, 20, 19), TrainingInkPoint(20, 30, 35)],
        ],
      ),
  ],
);

class FakeModel implements ModelService {
  FakeModel(this.language);
  final InkBaselineLanguage language;
  bool ready = true;
  int loads = 0, calls = 0, closes = 0;
  bool fail = false;
  @override
  Future<bool> load() async {
    loads++;
    return ready;
  }

  @override
  Future<bool> isModelReady() async => ready;
  @override
  Future<RecognitionResult> recognizeContent(
    List<List<InkSample>> strokes, {
    required double writingWidth,
    required double writingHeight,
    String preContext = '',
  }) async {
    calls++;
    expect(writingWidth, 320);
    expect(writingHeight, 180);
    expect(preContext, '');
    expect(strokes.map((s) => s.length), [1, 2]);
    expect(strokes.first.first.x, 8);
    expect(strokes.last.last.y, 30);
    expect(strokes.last.first.timestamp - strokes.first.first.timestamp, 19);
    expect(strokes.last.last.timestamp - strokes.first.first.timestamp, 35);
    if (fail) throw StateError('native failure');
    return RecognitionResult.fromCandidates(
      language == InkBaselineLanguage.english
          ? ['F = mg']
          : ['1/3 + 1/4', '১/৩ + ১/৪'],
    );
  }

  @override
  Future<void> unload() async {
    closes++;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeFiles extends InkTrainingFiles {
  final source = batch();
  int imports = 0;
  String? saved;
  bool succeed = true;
  @override
  bool get available => true;
  @override
  Future<InkTrainingBatch?> chooseAndRead() async {
    imports++;
    return source;
  }

  @override
  Future<bool> saveBenchmark(String report) async {
    saved = report;
    return succeed;
  }
}

void main() {
  test('language selection validates explicit model and isolates mixed/unknown samples', () async {
    expect(() => ModelService(languageCode: 'bn-Latn'), throwsArgumentError);
    final source = batch(), baseline = InkBaseline(source);
    expect(baseline.unsupported, 2);
    expect(
      baseline.matching(InkBaselineLanguage.english).single.script,
      InkScript.latin,
    );
    expect(
      baseline.matching(InkBaselineLanguage.bangla).single.script,
      InkScript.bangla,
    );
    final native = FakeModel(InkBaselineLanguage.english);
    await expectLater(
      baseline.measure(source.samples[1], InkBaselineLanguage.english, native),
      throwsArgumentError,
    );
    expect(native.calls, 0);
  });

  test('exact scoring neither transliterates Bengali digits nor erases mathematical signs', () async {
    final source = batch(), baseline = InkBaseline(source);
    final r = await baseline.measure(
      source.samples[1],
      InkBaselineLanguage.bangla,
      FakeModel(InkBaselineLanguage.bangla),
    );
    expect(r.exactFirst, false);
    expect(r.exactTopFive, true);
    expect(r.edits, 4);
    expect(codePointEdits('x² − 1', 'x² + 1'), 1);
    expect(codePointEdits('😀', 'x'), 1);
    expect(codePointEdits('0.6', '06'), 1);
    final json = baseline.report([r]);
    final parsed = jsonDecode(json);
    expect(parsed['kind'], 'swordnote-private-ink-baseline');
    expect(parsed['results'][0]['reference'], '১/৩ + ১/৪');
    expect(json, isNot(contains('"strokes"')));
    expect(json, isNot(contains('timestamp')));
    expect(source.samples[1].transcription, '১/৩ + ১/৪');
  });

  test(
    'unavailable results remain separate from wrong transcription',
    () async {
      final source = batch(), baseline = InkBaseline(source);
      final model = FakeModel(InkBaselineLanguage.english)..fail = true;
      final result = await baseline.measure(
        source.samples.first,
        InkBaselineLanguage.english,
        model,
      );
      expect(result.measured, false);
      expect(result.edits, isNull);
      expect(result.toJson()['exactFirst'], isNull);
      expect(result.toJson()['exactTopFive'], isNull);
    },
  );

  test(
    'explicit sample import validates UTF-8 and rejects candidate-only report',
    () async {
      final source = batch();
      final dir = await Directory.systemTemp.createTemp('ink-baseline-test-');
      addTearDown(() => dir.delete(recursive: true));
      Future<XFile> write(String name, String text) async {
        final file = File('${dir.path}/$name');
        await file.writeAsString(text);
        return XFile(file.path);
      }

      final file = await write('private.json', source.encode());
      expect((await InkTrainingFiles.readFile(file)).encode(), source.encode());
      await expectLater(
        InkTrainingFiles.readFile(
          await write('report.json', InkBaseline(source).report([])),
        ),
        throwsFormatException,
      );
      await expectLater(
        InkTrainingFiles.readFile(await write('private.txt', source.encode())),
        throwsFormatException,
      );
    },
  );

  testWidgets(
    'explicit offline benchmark, correct language and no download on missing model',
    (t) async {
      t.view.physicalSize = const Size(390, 844);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final files = FakeFiles();
      final models = {
        for (final l in InkBaselineLanguage.values) l: FakeModel(l),
      };
      models[InkBaselineLanguage.english]!.ready = false;
      await t.pumpWidget(
        ProviderScope(
          overrides: [
            inkTrainingFilesProvider.overrideWithValue(files),
            inkBaselinePlatformProvider.overrideWithValue(true),
            inkBaselineModelFactoryProvider.overrideWithValue(
              (l) => models[l]!,
            ),
          ],
          child: const MaterialApp(home: InkBaselineScreen()),
        ),
      );
      Future<void> tap(String key) async {
        final f = find.byKey(ValueKey(key));
        if (f.evaluate().isEmpty) {
          await t.scrollUntilVisible(
            f,
            180,
            scrollable: find.byType(Scrollable).first,
          );
        }
        await t.ensureVisible(f);
        await t.pumpAndSettle();
        await t.tap(f);
        await t.pumpAndSettle();
      }

      await tap('baseline-import');
      expect(files.imports, 1);
      expect(find.textContaining('2 mixed/unknown excluded'), findsOneWidget);
      expect(
        t
            .widget<FilledButton>(find.byKey(const ValueKey('baseline-run-en')))
            .onPressed,
        isNull,
      );
      await tap('baseline-offline');
      await tap('baseline-run-en');
      expect(models[InkBaselineLanguage.english]!.calls, 0);
      expect(models[InkBaselineLanguage.english]!.loads, 0);
      expect(models[InkBaselineLanguage.english]!.closes, 1);
      await tap('baseline-setup-bn');
      expect(models[InkBaselineLanguage.bangla]!.loads, 1);
      expect(
        t
            .widget<FilledButton>(find.byKey(const ValueKey('baseline-run-bn')))
            .onPressed,
        isNull,
      );
      await tap('baseline-offline');
      await tap('baseline-run-bn');
      expect(models[InkBaselineLanguage.bangla]!.calls, 1);
      expect(find.text('Exact first: 0/1'), findsOneWidget);
      expect(find.text('Exact top five: 1/1'), findsOneWidget);
      await tap('baseline-export');
      expect(files.saved, isNull);
      await t.tap(find.text('Save private results'));
      await t.pumpAndSettle();
      expect(jsonDecode(files.saved!)['results'][0]['modelLanguage'], 'bn');
      expect(models[InkBaselineLanguage.bangla]!.closes, 2);
    },
  );

  testWidgets('desktop import preview never invokes native models', (t) async {
    final files = FakeFiles();
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          inkTrainingFilesProvider.overrideWithValue(files),
          inkBaselinePlatformProvider.overrideWithValue(false),
          inkBaselineModelFactoryProvider.overrideWithValue(
            (_) => throw StateError('native invoked'),
          ),
        ],
        child: const MaterialApp(home: InkBaselineScreen()),
      ),
    );
    await t.tap(find.byKey(const ValueKey('baseline-import')));
    await t.pumpAndSettle();
    expect(
      find.textContaining('Actual recognition requires Android or iOS'),
      findsOneWidget,
    );
    expect(
      t
          .widget<OutlinedButton>(
            find.byKey(const ValueKey('baseline-setup-en')),
          )
          .onPressed,
      isNull,
    );
  });
}
