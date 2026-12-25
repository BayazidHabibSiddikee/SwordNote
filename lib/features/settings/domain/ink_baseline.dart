import 'dart:convert';
import 'dart:ui';

import '../../canvas/domain/ink_region_capture.dart';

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

/// Two calls on the same frozen ink and same recognizer instance. Exact
/// transcription scores remain independent of later worksheet routing.
class InkBaselinePair {
  const InkBaselinePair._({
    required this.fixed,
    required this.notebook,
    required this.notebookArea,
    required this.notebookFirst,
  });

  final InkBaselineResult fixed, notebook;
  final Size notebookArea;
  final bool notebookFirst;
  InkTrainingSample get sample => fixed.sample;
  InkBaselineLanguage get language => fixed.language;
  bool get comparable => fixed.measured && notebook.measured;
  bool get firstImproved =>
      comparable && !fixed.exactFirst && notebook.exactFirst;
  bool get firstRegressed =>
      comparable && fixed.exactFirst && !notebook.exactFirst;

  Map<String, Object?> toJson() => {
    'sampleId': sample.id,
    'modelLanguage': language.code,
    'order': notebookFirst
        ? ['notebook-padded', 'fixed-320x180']
        : ['fixed-320x180', 'notebook-padded'],
    'comparable': comparable,
    'fixed': {'writingWidth': 320, 'writingHeight': 180, ...fixed.toJson()},
    'notebook': {
      'writingWidth': notebookArea.width,
      'writingHeight': notebookArea.height,
      ...notebook.toJson(),
    },
  };
}

class InkPairSummary {
  InkPairSummary(Iterable<InkBaselinePair> pairs)
    : pairs = List.unmodifiable(pairs);
  final List<InkBaselinePair> pairs;
  int get comparable => pairs.where((p) => p.comparable).length;
  int get improved => pairs.where((p) => p.firstImproved).length;
  int get regressed => pairs.where((p) => p.firstRegressed).length;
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

  void _validateSample(InkTrainingSample sample, InkBaselineLanguage language) {
    if (!batch.samples.contains(sample) || sample.script != language.script) {
      throw ArgumentError('Sample is not in the selected language lane.');
    }
  }

  InkRegionCapture _frozenCapture(InkTrainingSample sample) {
    final base = DateTime.now().millisecondsSinceEpoch;
    return InkRegionCapture(
      strokes: [
        for (final stroke in sample.strokes)
          [for (final p in stroke) InkSample(p.x, p.y, base + p.tMs)],
      ],
      writingArea: const Size(320, 180),
    );
  }

  /// Existing Stage 75 fixed-area benchmark, including its original report.
  Future<InkBaselineResult> measure(
    InkTrainingSample sample,
    InkBaselineLanguage language,
    ModelService model,
  ) async {
    _validateSample(sample, language);
    return _measureCapture(sample, language, model, _frozenCapture(sample));
  }

  /// Alternate order across a lane's sample sequence to reduce warm-up bias.
  /// There is no scaling; both variants share the exact same epoch base,
  /// timestamps, stroke ordering and model instance. No label context.
  Future<InkBaselinePair> measurePair(
    InkTrainingSample sample,
    InkBaselineLanguage language,
    ModelService model, {
    required bool notebookFirst,
  }) async {
    _validateSample(sample, language);
    final fixed = _frozenCapture(sample);
    final notebook = InkRegionCapture.notebook(fixed.strokes);
    late final InkBaselineResult fixedResult, notebookResult;
    if (notebookFirst) {
      notebookResult = await _measureCapture(sample, language, model, notebook);
      fixedResult = await _measureCapture(sample, language, model, fixed);
    } else {
      fixedResult = await _measureCapture(sample, language, model, fixed);
      notebookResult = await _measureCapture(sample, language, model, notebook);
    }
    return InkBaselinePair._(
      fixed: fixedResult,
      notebook: notebookResult,
      notebookArea: notebook.writingArea,
      notebookFirst: notebookFirst,
    );
  }

  Future<InkBaselineResult> _measureCapture(
    InkTrainingSample sample,
    InkBaselineLanguage language,
    ModelService model,
    InkRegionCapture capture,
  ) async {
    final clock = Stopwatch()..start();
    RecognitionResult result;
    try {
      result = await model.recognizeContent(
        capture.strokes,
        writingWidth: capture.writingArea.width,
        writingHeight: capture.writingArea.height,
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

  /// Separate versioned report: never overwrite or relabel Stage 75 results.
  String pairedReport(Iterable<InkBaselinePair> pairs) => jsonEncode({
    'version': 1,
    'kind': 'swordnote-private-ink-paired-baseline',
    'engine': 'ML Kit Digital Ink',
    'build': 'SwordNote stage77; google_mlkit_digital_ink_recognition 1.0.3',
    'modality': 'touchscreen-strokes',
    'offlineAttestation': 'self-reported-before-measurement',
    'writerId': batch.writerId,
    'unsupportedSamples': unsupported,
    'sampleCount': batch.samples.length,
    'notebookPadding': InkRegionCapture.notebookPadding,
    'pairs': [for (final pair in pairs) pair.toJson()],
  });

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
