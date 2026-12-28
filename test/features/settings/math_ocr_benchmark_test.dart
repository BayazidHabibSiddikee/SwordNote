import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/settings/presentation/math_ocr_benchmark_screen.dart';
import 'package:swordnote/features/settings/presentation/student_settings_screen.dart';
import 'package:swordnote/providers/model_providers.dart';
import 'package:swordnote/services/model/model_service.dart';
import 'package:swordnote/services/model/models.dart';

class _Model implements ModelService {
  int mathCalls = 0, downloads = 0;
  @override
  Future<bool> isModelReady() async => false;
  @override
  Future<bool> load() async {
    downloads++;
    return false;
  }

  @override
  Future<RecognitionResult> recognizeMathSymbols(
    List<List<InkSample>> strokes, {
    required double writingWidth,
    required double writingHeight,
    bool expanded = true,
  }) async {
    expect(expanded, isTrue);
    expect(strokes, hasLength(1));
    expect(writingWidth, greaterThanOrEqualTo(48));
    expect(writingHeight, greaterThanOrEqualTo(48));
    mathCalls++;
    return mathCalls == 1
        ? const RecognitionResult(text: 'x=2+5', alternatives: ['x=2+3'])
        : const RecognitionResult.failure('Not recognized');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets(
    'benchmark counts wrong top, recovered alternative and decline without downloading',
    (t) async {
      t.view.physicalSize = const Size(390, 844);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final model = _Model();
      await t.pumpWidget(
        ProviderScope(
          overrides: [modelServiceProvider.overrideWithValue(model)],
          child: const MaterialApp(home: StudentSettingsScreen()),
        ),
      );
      await t.pumpAndSettle();
      final link = find.byKey(const ValueKey('open-math-ocr-benchmark'));
      await t.scrollUntilVisible(
        link,
        100,
        scrollable: find.byType(Scrollable).first,
      );
      await t.ensureVisible(link);
      await t.pumpAndSettle();
      await t.tap(link);
      await t.pumpAndSettle();
      expect(find.byType(MathOcrBenchmarkScreen), findsOneWidget);
      final pad = find.byKey(const ValueKey('math-benchmark-pad'));
      final run = find.byKey(const ValueKey('math-benchmark-run'));
      await t.ensureVisible(pad);
      final canceled = await t.startGesture(t.getCenter(pad));
      await canceled.moveBy(const Offset(10, 0));
      await canceled.cancel();
      await t.pumpAndSettle();
      expect(t.widget<FilledButton>(run).onPressed, isNull);
      await t.dragFrom(t.getCenter(pad), const Offset(35, 12));
      await t.pumpAndSettle();
      await t.ensureVisible(run);
      await t.tap(run);
      await t.pumpAndSettle();
      expect(model.mathCalls, 1);
      expect(model.downloads, 0);
      expect(find.text('Top exact match: 0/1'), findsOneWidget);
      expect(find.text('Any retained candidate: 1/1'), findsOneWidget);
      expect(find.text('Top candidate: x=2+5'), findsOneWidget);
      expect(find.text('Alternative: x=2+3'), findsOneWidget);
      expect(find.textContaining('Tap to review frame:'), findsOneWidget);
      expect(run, findsNothing);
      final next = find.text('Next sample');
      await t.ensureVisible(next);
      await t.tap(next);
      await t.pumpAndSettle();
      await t.ensureVisible(pad);
      await t.tapAt(t.getCenter(pad));
      await t.pumpAndSettle();
      await t.ensureVisible(run);
      await t.tap(run);
      await t.pumpAndSettle();
      expect(model.mathCalls, 2);
      expect(find.text('Top exact match: 0/2'), findsOneWidget);
      expect(find.text('Any retained candidate: 1/2'), findsOneWidget);
      expect(find.text('No candidate: 1'), findsOneWidget);
      String? copied;
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData')
          copied = (call.arguments as Map)['text'] as String;
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      final copy = find.text('Copy test summary');
      await t.scrollUntilVisible(
        copy,
        120,
        scrollable: find.byType(Scrollable).first,
      );
      await t.tap(copy);
      await t.pumpAndSettle();
      expect(copied, contains('Attempts: 2/6'));
      expect(copied, contains('x=2+3 | x=2+5 | x=2+3'));
      expect(copied, contains('F=mg | declined'));
      expect(copied, isNot(contains('timestamp')));
      expect(copied, contains('recognition '));
      expect(copied, contains('review frame '));
      expect(model.downloads, 0);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets('benchmark remains usable at 320dp and two-times text', (
    t,
  ) async {
    t.view.physicalSize = const Size(320, 640);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final model = _Model();
    await t.pumpWidget(
      ProviderScope(
        overrides: [modelServiceProvider.overrideWithValue(model)],
        child: MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: const MathOcrBenchmarkScreen(),
        ),
      ),
    );
    await t.pumpAndSettle();
    final pad = find.byKey(const ValueKey('math-benchmark-pad'));
    await t.scrollUntilVisible(
      pad,
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await Scrollable.ensureVisible(t.element(pad), alignment: .5);
    await t.pumpAndSettle();
    await t.tapAt(t.getCenter(pad));
    await t.pumpAndSettle();
    final run = find.byKey(const ValueKey('math-benchmark-run'));
    await t.scrollUntilVisible(
      run,
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await Scrollable.ensureVisible(t.element(run), alignment: .5);
    await t.pumpAndSettle();
    expect(t.widget<FilledButton>(run).onPressed, isNotNull);
    await t.tap(run);
    await t.pumpAndSettle();
    expect(model.mathCalls, 1);
    expect(t.takeException(), isNull);
  });
}
