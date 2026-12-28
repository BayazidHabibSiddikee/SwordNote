import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:swordnote/features/settings/data/ink_training_files.dart';
import 'package:swordnote/features/settings/domain/ink_training.dart';
import 'package:swordnote/features/settings/presentation/ink_training_screen.dart';
import 'package:swordnote/features/settings/presentation/student_settings_screen.dart';
import 'package:swordnote/providers/model_providers.dart';
import 'package:swordnote/services/model/model_service.dart';

class _Files extends InkTrainingFiles {
  final saved = <String>[];
  bool succeed = true;
  @override
  bool get available => true;
  @override
  Future<bool> save(String json) async {
    saved.add(json);
    return succeed;
  }
}

class _Model implements ModelService {
  int statusChecks = 0;
  @override
  Future<bool> isModelReady() async {
    statusChecks++;
    return true;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw StateError(
    'Unexpected recognizer invocation: ${invocation.memberName}',
  );
}

const writer = 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
const id = 'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb';
InkTrainingSample sample() => InkTrainingSample.capture(
  id: id,
  promptId: 'bangla-fraction',
  script: InkScript.bangla,
  transcription: '১/৩ + ১/৪',
  strokes: [
    [TrainingInkPoint(2, 3, 100)],
    [TrainingInkPoint(4, 5, 110), TrainingInkPoint(8, 9, 120)],
  ],
);
void main() {
  test('relative times, dot-only strokes and exact Bengali label survive an immutable roundtrip', () {
    final s = sample();
    expect(s.strokes.map((line) => line.map((p) => p.tMs).toList()), [
      [0],
      [10, 20],
    ]);
    expect(s.strokes.first.single.x, 2);
    final batch = InkTrainingBatch(writerId: writer, samples: [s]);
    final encoded = batch.encode();
    expect(encoded, contains('১/৩ + ১/৪'));
    final decoded = InkTrainingBatch.decode(encoded);
    expect(decoded.encode(), encoded);
    expect(decoded.samples.single.script, InkScript.bangla);
    expect(decoded.samples.single.transcription, '১/৩ + ১/৪');
    expect(() => decoded.samples.clear(), throwsUnsupportedError);
    expect(
      () => decoded.samples.single.strokes.first.clear(),
      throwsUnsupportedError,
    );
    final fixture = Platform.environment['SWORDNOTE_INK_TRAINING_TEST_FIXTURE'];
    if (fixture != null) File(fixture).writeAsStringSync(encoded);
  });
  test('strict schema rejects unknown fields, absent consent, epoch times, wrong scripts and duplicates', () {
    final source = InkTrainingBatch(
      writerId: writer,
      samples: [sample()],
    ).encode();
    for (final mutator in <void Function(Map<String, dynamic>)>[
      (m) => m['consent'] = false,
      (m) => m['writerId'] = 'real name',
      (m) => m['email'] = 'should not exist',
      (m) => m['modality'] = 'board-photo',
      (m) => m['canvasWidth'] = 640,
      (m) => m['samples'][0]['script'] = 'en',
      (m) => m['samples'][0]['transcription'] = ' ',
      (m) => m['samples'][0]['strokes'][0][0][2] = 1730000000000,
      (m) => m['samples'][0]['strokes'][0][0][0] = 321,
      (m) => m['samples'][0]['strokes'][1][1][2] = 1,
      (m) => m['samples'].add(m['samples'][0]),
    ]) {
      final m = jsonDecode(source) as Map<String, dynamic>;
      mutator(m);
      expect(
        () => InkTrainingBatch.decode(jsonEncode(m)),
        throwsFormatException,
        reason: m.toString(),
      );
    }
    expect(() => TrainingInkPoint(double.nan, 0, 0), throwsFormatException);
    expect(
      () => InkTrainingBatch(writerId: writer, samples: []),
      throwsFormatException,
    );
    expect(validInkTrainingId(newInkTrainingId()), true);
    expect(newInkTrainingId(), isNot(newInkTrainingId()));
  });

  testWidgets(
    'Settings capture explicitly consents, records only completed strokes, reviews and saves private file',
    (t) async {
      t.view.physicalSize = const Size(390, 844);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      SharedPreferences.setMockInitialValues({});
      final files = _Files(), model = _Model();
      await t.pumpWidget(
        ProviderScope(
          overrides: [
            inkTrainingFilesProvider.overrideWithValue(files),
            modelServiceProvider.overrideWithValue(model),
            nativeHandwritingSupportedProvider.overrideWithValue(true),
          ],
          child: const MaterialApp(home: StudentSettingsScreen()),
        ),
      );
      await t.pumpAndSettle();
      Future<void> tap(Finder f) async {
        await t.ensureVisible(f);
        await t.pumpAndSettle();
        await t.tap(f);
        await t.pumpAndSettle();
      }

      final training = find.byKey(const ValueKey('open-ink-training'));
      // Settings now shows the bundled maths model above optional private
      // data tools. Scroll the actual settings list to the consent flow.
      expect(find.text('Math OCR · built in'), findsOneWidget);
      await t.scrollUntilVisible(
        training,
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tap(training);
      expect(find.byType(InkTrainingScreen), findsOneWidget);
      final canvas = find.byKey(const ValueKey('ink-training-canvas'));
      expect(canvas, findsNothing);
      expect(files.saved, isEmpty);
      await tap(find.byKey(const ValueKey('ink-training-consent')));
      final code = find.byKey(const ValueKey('ink-training-writer'));
      await t.ensureVisible(code);
      await t.enterText(code, writer);
      t.testTextInput.hide();
      await t.pumpAndSettle();
      await tap(find.byKey(const ValueKey('ink-training-prompt')));
      await t.tap(find.text('১/৩ + ১/৪').last);
      await t.pumpAndSettle();
      await t.ensureVisible(canvas);
      await t.pumpAndSettle();
      final canceled = await t.startGesture(t.getCenter(canvas));
      await canceled.moveBy(const Offset(20, 5));
      await canceled.cancel();
      await t.pumpAndSettle();
      await t.tapAt(t.getCenter(canvas));
      await t.pumpAndSettle();
      final stroke = await t.startGesture(
        t.getCenter(canvas) + const Offset(-30, -15),
      );
      await stroke.moveBy(const Offset(35, 12));
      await stroke.up();
      await t.pumpAndSettle();
      expect(find.textContaining('2 completed strokes'), findsOneWidget);
      final script = find.byKey(const ValueKey('ink-training-script-unset'));
      await tap(script);
      await t.tap(find.text('Bangla script').last);
      await t.pumpAndSettle();
      final label = find.byKey(const ValueKey('ink-training-label'));
      await t.ensureVisible(label);
      await t.enterText(label, '১/৩ + ১/৪');
      t.testTextInput.hide();
      await t.pumpAndSettle();
      final add = find.byKey(const ValueKey('ink-training-add'));
      expect(t.widget<FilledButton>(add).onPressed, isNull);
      await tap(find.byKey(const ValueKey('ink-training-reviewed')));
      await t.enterText(label, '১/৩ + ১/৪ ');
      t.testTextInput.hide();
      await t.pumpAndSettle();
      expect(t.widget<FilledButton>(add).onPressed, isNull);
      await tap(find.byKey(const ValueKey('ink-training-reviewed')));
      await tap(add);
      expect(find.textContaining('1 / 20 samples'), findsOneWidget);
      final export = find.byKey(const ValueKey('ink-training-export'));
      await tap(export);
      expect(find.text('Review private ink export'), findsOneWidget);
      expect(
        find.textContaining('Raw handwriting can identify you'),
        findsOneWidget,
      );
      await t.tap(find.text('Cancel'));
      await t.pumpAndSettle();
      expect(files.saved, isEmpty);
      await tap(export);
      await t.tap(find.text('Save private JSON'));
      await t.pumpAndSettle();
      final batch = InkTrainingBatch.decode(files.saved.single);
      expect(batch.writerId, writer);
      final captured = batch.samples.single;
      expect(captured.script, InkScript.bangla);
      expect(captured.promptId, 'bangla-fraction');
      expect(captured.transcription, '১/৩ + ১/৪ ');
      expect(captured.strokes.length, 2);
      expect(captured.strokes.first.length, 1);
      expect(captured.strokes.first.first.tMs, 0);
      expect(model.statusChecks, 1);
      expect(find.textContaining('Private JSON saved'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'withdrawal discards in-memory data and canceled export retains it; back requires discard confirmation',
    (t) async {
      final files = _Files()..succeed = false;
      t.view.physicalSize = const Size(360, 760);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(
        ProviderScope(
          overrides: [inkTrainingFilesProvider.overrideWithValue(files)],
          child: MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const InkTrainingScreen(),
                    ),
                  ),
                  child: const Text('Open capture'),
                ),
              ),
            ),
          ),
        ),
      );
      Future<void> tap(Finder f) async {
        await t.ensureVisible(f);
        await t.pumpAndSettle();
        await t.tap(f);
        await t.pumpAndSettle();
      }

      await tap(find.text('Open capture'));
      final consent = find.byKey(const ValueKey('ink-training-consent'));
      await tap(consent);
      final canvas = find.byKey(const ValueKey('ink-training-canvas'));
      await t.ensureVisible(canvas);
      await t.pumpAndSettle();
      await t.tapAt(t.getCenter(canvas));
      await t.pumpAndSettle();
      await tap(find.byKey(const ValueKey('ink-training-script-unset')));
      await t.tap(find.text('Latin / English').last);
      await t.pumpAndSettle();
      final label = find.byKey(const ValueKey('ink-training-label'));
      await t.ensureVisible(label);
      await t.enterText(label, 'F = mg');
      t.testTextInput.hide();
      await t.pumpAndSettle();
      await tap(find.byKey(const ValueKey('ink-training-reviewed')));
      await tap(find.byKey(const ValueKey('ink-training-add')));
      await tap(find.byKey(const ValueKey('ink-training-export')));
      await t.tap(find.text('Save private JSON'));
      await t.pumpAndSettle();
      expect(
        find.textContaining('Export canceled; samples retained'),
        findsOneWidget,
      );
      await t.pageBack();
      await t.pumpAndSettle();
      expect(find.text('Leave sample collection?'), findsOneWidget);
      await t.tap(find.text('Keep working'));
      await t.pumpAndSettle();
      await tap(consent);
      expect(find.byKey(const ValueKey('ink-training-canvas')), findsNothing);
      expect(
        find.textContaining('In-memory samples discarded'),
        findsOneWidget,
      );
      await tap(consent);
      expect(find.textContaining('0 / 20 samples'), findsOneWidget);
      expect(
        t
            .widget<OutlinedButton>(
              find.byKey(const ValueKey('ink-training-export')),
            )
            .onPressed,
        isNull,
      );
      await t.pageBack();
      await t.pumpAndSettle();
      expect(find.text('Open capture'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
}
