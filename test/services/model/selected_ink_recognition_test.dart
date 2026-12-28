import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/services/model/model_service.dart';
import 'package:swordnote/services/model/models.dart';
import 'package:swordnote/services/model/selected_ink_recognition.dart';

class Reader implements ModelService {
  Reader(this.local, this.native, {this.localThrows = false, this.draft});
  final RecognitionResult? draft;
  final bool localThrows;
  final RecognitionResult local, native;
  final calls = <String>[];
  @override
  Future<RecognitionResult> recognizeMathSymbols(
    List<List<InkSample>> strokes, {
    required double writingWidth,
    required double writingHeight,
    bool expanded = true,
  }) async {
    expect(expanded, isTrue);
    calls.add('local');
    if (localThrows) throw StateError('worker unavailable');
    return local;
  }

  @override
  Future<RecognitionResult> recognizeContent(
    List<List<InkSample>> strokes, {
    required double writingWidth,
    required double writingHeight,
    String preContext = '',
  }) async {
    calls.add('native');
    return native;
  }

  @override
  Future<RecognitionResult> recognizeMathDraft(
    List<List<InkSample>> strokes, {
    required double writingWidth,
    required double writingHeight,
  }) async {
    if (draft == null) throw StateError('No draft');
    calls.add('draft');
    return draft!;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  const ink = [
    [InkSample(0, 0, 0), InkSample(1, 1, 1)],
  ];
  Future<RecognitionResult> run(Reader reader, {bool nativeOnly = false}) =>
      recognizeSelectedInk(
        reader,
        ink,
        writingWidth: 10,
        writingHeight: 10,
        nativeOnly: nativeOnly,
      );
  const missing = RecognitionResult.failure(
    'Missing model',
    needsModelSetup: true,
  );
  const declined = RecognitionResult.failure('Uncertain math');
  const equation = RecognitionResult(
    text: 'X=2+3',
    alternatives: ['x=2+3'],
    symbolAlternatives: {
      0: ['x'],
    },
  );
  test(
    'one offline action preserves exact equation candidates, no setup',
    () async {
      final reader = Reader(equation, missing);
      expect(await run(reader), same(equation));
      expect(reader.calls, ['local']);
    },
  );
  test('declined math automatically tries the native reader', () async {
    const native = RecognitionResult(text: 'F = mg');
    final reader = Reader(declined, native);
    expect(await run(reader), same(native));
    expect(reader.calls, ['local', 'native']);
  });
  test('failed local worker still tries native recognition', () async {
    const native = RecognitionResult(text: 'F = mg');
    final reader = Reader(declined, native, localThrows: true);
    expect(await run(reader), same(native));
    expect(reader.calls, ['local', 'native']);
  });
  test(
    'ordinary letters prefer native prose; offline draft stays available',
    () async {
      const letters = RecognitionResult(text: 'hello');
      const prose = RecognitionResult(text: 'Hello world');
      expect(await run(Reader(letters, prose)), same(prose));
      expect(await run(Reader(letters, missing)), same(letters));
    },
  );
  test(
    'both unavailable remains an honest failure with setup option',
    () async {
      final reader = Reader(declined, missing);
      expect(await run(reader), same(missing));
      expect(reader.calls, ['local', 'native']);
    },
  );
  test('partial draft follows both failed full readers', () async {
    const partial = RecognitionResult(text: 'F=m□');
    final reader = Reader(declined, missing, draft: partial);
    expect(await run(reader), same(partial));
    expect(reader.calls, ['local', 'native', 'draft']);
  });
  test(
    'native flattened exponent cannot override a review-only raised draft',
    () async {
      const partial = RecognitionResult(text: 'X^□=3');
      final reader = Reader(
        declined,
        const RecognitionResult(text: 'X2=3'),
        draft: partial,
      );
      expect(await run(reader), same(partial));
      expect(reader.calls, ['local', 'native', 'draft']);
    },
  );
  test(
    'native loses decimal mark, so review the partial layout instead',
    () async {
      const partial = RecognitionResult(text: 'X=□.3');
      final reader = Reader(
        declined,
        const RecognitionResult(text: 'X=23'),
        draft: partial,
      );
      expect(await run(reader), same(partial));
    },
  );
  test('native reading with explicit exponent is preserved', () async {
    const native = RecognitionResult(text: 'x²=3');
    final reader = Reader(
      declined,
      native,
      draft: const RecognitionResult(text: 'X^□=3'),
    );
    expect(await run(reader), same(native));
  });
  test(
    'operator layout conflict cannot be bypassed by prose recognition',
    () async {
      const conflict = RecognitionResult.failure(
        'Overlapping operator',
        requiresLayoutReview: true,
      );
      const flattened = RecognitionResult(text: 'X=z3');
      const partial = RecognitionResult(
        text: 'X=□3',
        requiresLayoutReview: true,
      );
      final reader = Reader(conflict, flattened, draft: partial);
      expect(await run(reader), same(partial));
      expect(reader.calls, ['local', 'draft']);
      final declined = Reader(conflict, flattened);
      expect(await run(declined), same(conflict));
      expect(declined.calls, ['local']);
    },
  );

  test('explicit text-model preparation retries native only', () async {
    const prose = RecognitionResult(text: 'F = mg');
    final reader = Reader(equation, prose);
    expect(await run(reader, nativeOnly: true), same(prose));
    expect(reader.calls, ['native']);
  });
}
