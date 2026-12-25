import 'dart:convert';

import '../../../services/model/model_service.dart';
import '../../../services/model/models.dart';
import 'ink_training.dart';

/// No language inference, transliteration or cross-script fallback.
enum InkBaselineLanguage {
  english('en', InkScript.latin, 'English'),
  bangla('bn', InkScript.bangla, 'Bangla');

  const InkBaselineLanguage(this.code, this.script, this.label);
  final String code, label;
  final InkScript script;
}

class InkBaselineResult {
  InkBaselineResult(
    this.sample,
    this.language,
    this.elapsedMs,
    RecognitionResult result,
  ) : candidates = List.unmodifiable(
        result.error == null
            ? [
                result.text,
                ...result.alternatives,
              ].where((s) => s.trim().isNotEmpty).take(5)
            : const <String>[],
      );

  final InkTrainingSample sample;
  final InkBaselineLanguage language;
  final int elapsedMs;
  final List<String> candidates;
  bool get measured => candidates.isNotEmpty;
  bool get exactFirst => measured && candidates.first == sample.transcription;
  bool get exactTopFive => candidates.contains(sample.transcription);

  /// Unmodified Unicode code point edit distance; not a grapheme/word score.
  late final int? edits = measured
      ? codePointEdits(sample.transcription, candidates.first)
      : null;
  int get referenceLength => sample.transcription.runes.length;

  Map<String, Object?> toJson() => {
    'sampleId': sample.id,
    'promptId': sample.promptId,
    'script': sample.script.name,
    'modelLanguage': language.code,
    'reference': sample.transcription,
    'candidates': candidates,
    'elapsedMs': elapsedMs,
    'measured': measured,
    'exactFirst': measured ? exactFirst : null,
    'exactTopFive': measured ? exactTopFive : null,
    'codePointEdits': edits,
    'referenceCodePoints': referenceLength,
  };
}

int codePointEdits(String reference, String candidate) {
  final a = reference.runes.toList(), b = candidate.runes.toList();
  var row = List.generate(a.length + 1, (i) => i);
  for (var j = 0; j < b.length; j++) {
    final next = List.filled(a.length + 1, j + 1);
    for (var i = 0; i < a.length; i++) {
      final deletion = next[i] + 1;
      final insertion = row[i + 1] + 1;
      final substitution = row[i] + (a[i] == b[j] ? 0 : 1);
      final gap = deletion < insertion ? deletion : insertion;
      next[i + 1] = gap < substitution ? gap : substitution;
    }
    row = next;
  }
  return row.last;
}

class InkBaseline {
  const InkBaseline(this.batch);
  final InkTrainingBatch batch;
  List<InkTrainingSample> matching(InkBaselineLanguage language) => batch
      .samples
      .where((s) => s.script == language.script)
      .toList(growable: false);
  int get unsupported => batch.samples
      .where(
        (s) => s.script == InkScript.mixed || s.script == InkScript.unknown,
      )
      .length;

  /// Same frozen coordinates, stroke order and relative time deltas; do not
  /// supply the reviewed label or prompt as recognizer context.
  Future<InkBaselineResult> measure(
    InkTrainingSample sample,
    InkBaselineLanguage language,
    ModelService model,
  ) async {
    if (!batch.samples.contains(sample) || sample.script != language.script) {
      throw ArgumentError('Sample is not in the selected language lane.');
    }
    final base = DateTime.now().millisecondsSinceEpoch;
    final strokes = [
      for (final stroke in sample.strokes)
        [for (final p in stroke) InkSample(p.x, p.y, base + p.tMs)],
    ];
    final clock = Stopwatch()..start();
    RecognitionResult result;
    try {
      result = await model.recognizeContent(
        strokes,
        writingWidth: 320,
        writingHeight: 180,
        preContext: '',
      );
    } catch (_) {
      result = const RecognitionResult.failure('Recognition unavailable.');
    }
    clock.stop();
    return InkBaselineResult(
      sample,
      language,
      clock.elapsedMilliseconds,
      result,
    );
  }

  String report(Iterable<InkBaselineResult> results) => jsonEncode({
    'version': 1,
    'kind': 'swordnote-private-ink-baseline',
    'engine': 'ML Kit Digital Ink',
    'modality': 'touchscreen-strokes',
    'offlineAttestation': 'self-reported-before-measurement',
    'writerId': batch.writerId,
    'unsupportedSamples': unsupported,
    'sampleCount': batch.samples.length,
    'results': [for (final r in results) r.toJson()],
  });
}
