import 'dart:convert';
import 'dart:math';

/// Separate from recognizer diagnostics: this is explicitly reviewed raw ink,
/// not a recognition measurement or an anonymous dataset.
enum InkScript {
  latin('Latin / English'),
  bangla('Bangla script'),
  mixed('Mixed scripts'),
  unknown('Other / unsure');

  const InkScript(this.label);
  final String label;
}

class InkPrompt {
  const InkPrompt(this.id, this.text);
  final String id, text;
  static const all = [
    InkPrompt('weight', 'F = mg'),
    InkPrompt('ohm', 'V = IR'),
    InkPrompt('quadratic', 'y = x² − 1'),
    InkPrompt('decimal', '0.6 > 0.58'),
    InkPrompt('fraction', '1/3 + 1/4'),
    InkPrompt('energy', 'E = ½mv²'),
    InkPrompt('bangla-fraction', '১/৩ + ১/৪'),
    InkPrompt('bangla-decimal', '০.৬ > ০.৫৮'),
    InkPrompt('bangla-words', 'গতি ও বল'),
    InkPrompt('mixed', 'ভর m = 5 kg'),
  ];
}

String newInkTrainingId() {
  final random = Random.secure();
  return List.generate(
    16,
    (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();
}

bool validInkTrainingId(String value) =>
    RegExp(r'^[0-9a-f]{32}$').hasMatch(value);
bool validInkTranscription(String value) =>
    value.trim().isNotEmpty &&
    value.length <= 256 &&
    !RegExp(r'[\x00-\x1f\x7f\u202a-\u202e\u2066-\u2069]').hasMatch(value);

class TrainingInkPoint {
  TrainingInkPoint(this.x, this.y, this.tMs) {
    if (!x.isFinite ||
        !y.isFinite ||
        x < 0 ||
        x > 320 ||
        y < 0 ||
        y > 180 ||
        tMs < 0 ||
        tMs > 600000) {
      throw const FormatException(
        'Ink point is outside the canvas or time bounds.',
      );
    }
  }
  final double x, y;

  /// Relative elapsed time only; never store a wall-clock timestamp.
  final int tMs;
  List<Object> toJson() => [x, y, tMs];
}

class InkTrainingSample {
  InkTrainingSample({
    required this.id,
    required this.promptId,
    required this.script,
    required this.transcription,
    required List<List<TrainingInkPoint>> strokes,
  }) : strokes = List.unmodifiable(
         strokes.map((s) => List<TrainingInkPoint>.unmodifiable(s)),
       ) {
    if (!validInkTrainingId(id) ||
        !InkPrompt.all.any((p) => p.id == promptId) ||
        !validInkTranscription(transcription)) {
      throw const FormatException(
        'Invalid sample ID, prompt or reviewed transcription.',
      );
    }
    if (this.strokes.isEmpty ||
        this.strokes.length > 100 ||
        this.strokes.any((s) => s.isEmpty) ||
        pointCount > 5000) {
      throw const FormatException(
        'Each sample needs 1–100 strokes and at most 5,000 points.',
      );
    }
    var last = 0;
    if (this.strokes.first.first.tMs != 0)
      throw const FormatException('Sample time must start at zero.');
    for (final stroke in this.strokes) {
      for (final point in stroke) {
        if (point.tMs < last)
          throw const FormatException('Stroke times must be ordered.');
        last = point.tMs;
      }
    }
  }
  final String id, promptId, transcription;
  final InkScript script;
  final List<List<TrainingInkPoint>> strokes;
  int get pointCount => strokes.fold(0, (sum, s) => sum + s.length);
  Map<String, Object> toJson() => {
    'id': id,
    'promptId': promptId,
    'script': script.name,
    'transcription': transcription,
    'strokes': [
      for (final s in strokes) [for (final p in s) p.toJson()],
    ],
  };

  /// Capture preserves dot-only strokes, ordering and coordinate values. The
  /// first retained point is shifted to relative time zero.
  factory InkTrainingSample.capture({
    required String id,
    required String promptId,
    required InkScript script,
    required String transcription,
    required List<List<TrainingInkPoint>> strokes,
  }) {
    if (strokes.isEmpty || strokes.first.isEmpty)
      throw const FormatException('Draw a sample first.');
    final start = strokes.first.first.tMs;
    return InkTrainingSample(
      id: id,
      promptId: promptId,
      script: script,
      transcription: transcription,
      strokes: [
        for (final stroke in strokes)
          [for (final p in stroke) TrainingInkPoint(p.x, p.y, p.tMs - start)],
      ],
    );
  }
}

class InkTrainingBatch {
  InkTrainingBatch({
    required this.writerId,
    required List<InkTrainingSample> samples,
  }) : samples = List.unmodifiable(samples) {
    if (!validInkTrainingId(writerId) ||
        samples.isEmpty ||
        samples.length > 20 ||
        pointCount > 50000 ||
        samples.map((s) => s.id).toSet().length != samples.length) {
      throw const FormatException(
        'Invalid writer code, duplicate sample or batch bounds.',
      );
    }
  }
  final String writerId;
  final List<InkTrainingSample> samples;
  static const consent = 'adult-self-authored-local-export-v1';
  static const maxBytes = 8 * 1024 * 1024;
  int get pointCount => samples.fold(0, (sum, s) => sum + s.pointCount);
  String encode() => jsonEncode({
    'version': 1,
    'kind': 'swordnote-ink-training',
    'modality': 'touchscreen-strokes',
    'canvasWidth': 320,
    'canvasHeight': 180,
    'consent': consent,
    'writerId': writerId,
    'samples': [for (final s in samples) s.toJson()],
  });

  static InkTrainingBatch decode(String raw) {
    Never invalid() =>
        throw const FormatException('Invalid handwriting training JSON.');
    if (raw.length > maxBytes || utf8.encode(raw).length > maxBytes) invalid();
    final obj = jsonDecode(raw);
    bool exactKeys(dynamic item, Set<String> keys) =>
        item is Map<String, dynamic> &&
        item.length == keys.length &&
        item.keys.every(keys.contains);
    if (!exactKeys(obj, {
      'version',
      'kind',
      'modality',
      'canvasWidth',
      'canvasHeight',
      'consent',
      'writerId',
      'samples',
    }))
      invalid();
    final data = obj as Map<String, dynamic>;
    if (data['version'] is! int ||
        data['version'] != 1 ||
        data['kind'] != 'swordnote-ink-training' ||
        data['modality'] != 'touchscreen-strokes' ||
        data['canvasWidth'] is! int ||
        data['canvasWidth'] != 320 ||
        data['canvasHeight'] is! int ||
        data['canvasHeight'] != 180 ||
        data['consent'] != consent ||
        data['writerId'] is! String ||
        data['samples'] is! List ||
        !validInkTrainingId(data['writerId']))
      invalid();
    final list = data['samples'] as List;
    if (list.isEmpty || list.length > 20) invalid();
    final samples = <InkTrainingSample>[];
    var total = 0;
    for (final item in list) {
      if (!exactKeys(item, {
        'id',
        'promptId',
        'script',
        'transcription',
        'strokes',
      }))
        invalid();
      final s = item as Map<String, dynamic>;
      final script = InkScript.values
          .where((v) => v.name == s['script'])
          .firstOrNull;
      if (script == null ||
          s['id'] is! String ||
          s['promptId'] is! String ||
          s['transcription'] is! String ||
          s['strokes'] is! List)
        invalid();
      final rawStrokes = s['strokes'] as List;
      if (rawStrokes.isEmpty || rawStrokes.length > 100) invalid();
      final strokes = <List<TrainingInkPoint>>[];
      var count = 0;
      for (final line in rawStrokes) {
        if (line is! List || line.isEmpty) invalid();
        count += line.length;
        total += line.length;
        if (count > 5000 || total > 50000) invalid();
        final stroke = <TrainingInkPoint>[];
        for (final p in line) {
          if (p is! List ||
              p.length != 3 ||
              p[0] is! num ||
              p[1] is! num ||
              p[2] is! int)
            invalid();
          stroke.add(
            TrainingInkPoint(
              (p[0] as num).toDouble(),
              (p[1] as num).toDouble(),
              p[2] as int,
            ),
          );
        }
        strokes.add(stroke);
      }
      samples.add(
        InkTrainingSample(
          id: s['id'],
          promptId: s['promptId'],
          script: script,
          transcription: s['transcription'],
          strokes: strokes,
        ),
      );
    }
    return InkTrainingBatch(writerId: data['writerId'], samples: samples);
  }
}
