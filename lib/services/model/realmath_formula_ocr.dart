import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_onnxruntime/flutter_onnxruntime.dart';

import 'models.dart';

abstract interface class FormulaImageCandidateRecognizer {
  Future<List<String>?> recognize(List<List<InkSample>> strokes);

  Future<void> close();
}

/// Render selected vector ink to the fixed image format used for RealMath.
class FormulaInkRasterizer {
  const FormulaInkRasterizer();

  static const width = 512;
  static const height = 64;

  Future<Float32List?> rasterize(
    List<List<InkSample>> strokes, {
    int targetWidth = width,
    int targetHeight = height,
  }) async {
    final rgba = await rasterizeRgba(
      strokes,
      targetWidth: targetWidth,
      targetHeight: targetHeight,
    );
    if (rgba == null) return null;
    final values = Float32List(targetWidth * targetHeight);
    for (var i = 0; i < values.length; i++) {
      values[i] = 1 - rgba[i * 4] / 255.0;
    }
    return values;
  }

  Future<Uint8List?> rasterizeRgba(
    List<List<InkSample>> strokes, {
    int targetWidth = width,
    int targetHeight = height,
    double? writingWidth,
    double? writingHeight,
  }) async {
    if (targetWidth <= 0 || targetHeight <= 0) return null;
    final points = strokes.expand((stroke) => stroke).toList(growable: false);
    if (points.isEmpty ||
        points.any((point) => !point.x.isFinite || !point.y.isFinite)) {
      return null;
    }
    final left = points.map((point) => point.x).reduce((a, b) => a < b ? a : b);
    final right = points
        .map((point) => point.x)
        .reduce((a, b) => a > b ? a : b);
    final top = points.map((point) => point.y).reduce((a, b) => a < b ? a : b);
    final bottom = points
        .map((point) => point.y)
        .reduce((a, b) => a > b ? a : b);
    final sourceLeft = writingWidth == null ? left : 0.0;
    final sourceTop = writingHeight == null ? top : 0.0;
    final sourceWidth = (writingWidth ?? (right - left))
        .abs()
        .clamp(1.0, 1e8)
        .toDouble();
    final sourceHeight = (writingHeight ?? (bottom - top))
        .abs()
        .clamp(1.0, 1e8)
        .toDouble();
    const margin = 4.0;
    final scale = ((targetWidth - margin * 2) / sourceWidth)
        .clamp(0.001, (targetHeight - margin * 2) / sourceHeight)
        .toDouble();
    final drawnWidth = sourceWidth * scale;
    final drawnHeight = sourceHeight * scale;
    final offsetX = (targetWidth - drawnWidth) / 2;
    final offsetY = (targetHeight - drawnHeight) / 2;

    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    canvas.drawColor(const ui.Color(0xffffffff), ui.BlendMode.src);
    final paint = ui.Paint()
      ..color = const ui.Color(0xff111111)
      ..strokeWidth = (1.5 * scale).clamp(1.0, 2.5).toDouble()
      ..strokeCap = ui.StrokeCap.round
      ..strokeJoin = ui.StrokeJoin.round
      ..style = ui.PaintingStyle.stroke
      ..isAntiAlias = true;
    for (final stroke in strokes) {
      if (stroke.isEmpty) continue;
      final path = ui.Path()
        ..moveTo(
          offsetX + (stroke.first.x - sourceLeft) * scale,
          offsetY + (stroke.first.y - sourceTop) * scale,
        );
      for (final point in stroke.skip(1)) {
        path.lineTo(
          offsetX + (point.x - sourceLeft) * scale,
          offsetY + (point.y - sourceTop) * scale,
        );
      }
      canvas.drawPath(path, paint);
      if (stroke.length == 1) {
        canvas.drawCircle(
          ui.Offset(
            offsetX + (stroke.first.x - sourceLeft) * scale,
            offsetY + (stroke.first.y - sourceTop) * scale,
          ),
          paint.strokeWidth / 2,
          paint,
        );
      }
    }
    final picture = recorder.endRecording();
    final image = await picture.toImage(targetWidth, targetHeight);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    picture.dispose();
    image.dispose();
    if (byteData == null) return null;
    final rgba = byteData.buffer.asUint8List(
      byteData.offsetInBytes,
      byteData.lengthInBytes,
    );
    return rgba;
  }
}

/// Bundled offline RealMath image-to-LaTeX candidate. It returns ranked,
/// editable hypotheses; it never replaces the source strokes. `assetRoot`
/// selects the Stage 192 default or another explicitly chosen model package.
class RealMathFormulaOcr implements FormulaImageCandidateRecognizer {
  RealMathFormulaOcr({
    OnnxRuntime? runtime,
    String assetRoot = 'assets/models/realmath-hmer-v2',
  }) : _runtime = runtime ?? OnnxRuntime(),
       _assetRoot = assetRoot;

  final String _assetRoot;
  static const _beamWidth = 3;
  static const _lengthPenaltyAlpha = 0.6;
  final OnnxRuntime _runtime;
  final FormulaInkRasterizer _rasterizer = const FormulaInkRasterizer();
  int _inputWidth = FormulaInkRasterizer.width;
  int _inputHeight = FormulaInkRasterizer.height;
  int _maxGeneratedTokens = 120;
  Future<void>? _loading;
  OrtSession? _encoder;
  OrtSession? _decoder;
  List<String>? _vocabulary;
  Map<String, int>? _tokenIds;

  Future<void> _ensureLoaded() async {
    if (_encoder != null && _decoder != null && _tokenIds != null) return;
    _loading ??= _load();
    try {
      await _loading;
    } catch (_) {
      _loading = null;
      rethrow;
    }
  }

  Future<void> _load() async {
    final manifest = jsonDecode(
      await rootBundle.loadString('$_assetRoot/vocabulary.json'),
    ) as Map<String, dynamic>;
    final inputWidth = manifest['input_width'] as int? ??
        FormulaInkRasterizer.width;
    final inputHeight = manifest['input_height'] as int? ??
        FormulaInkRasterizer.height;
    final maxGeneratedTokens = manifest['max_generated_tokens'] as int? ?? 120;
    if (inputWidth < 32 ||
        inputWidth > 2048 ||
        inputHeight < 32 ||
        inputHeight > 256 ||
        maxGeneratedTokens < 1 ||
        maxGeneratedTokens > 255) {
      throw const FormatException('Invalid local math OCR model dimensions.');
    }
    final tokens = (manifest['tokens'] as List).cast<String>();
    if (!{'<pad>', '<bos>', '<eos>', '<unk>'}.every(tokens.contains)) {
      throw const FormatException('Local math OCR vocabulary is incomplete.');
    }
    final tokenIds = {for (var i = 0; i < tokens.length; i++) tokens[i]: i};
    final encoder = await _runtime.createSessionFromAsset(
      '$_assetRoot/encoder.onnx',
      options: OrtSessionOptions(intraOpNumThreads: 2, interOpNumThreads: 1),
    );
    try {
      final decoder = await _runtime.createSessionFromAsset(
        '$_assetRoot/decoder.onnx',
        options: OrtSessionOptions(intraOpNumThreads: 2, interOpNumThreads: 1),
      );
      _encoder = encoder;
      _decoder = decoder;
      _vocabulary = tokens;
      _tokenIds = tokenIds;
      _inputWidth = inputWidth;
      _inputHeight = inputHeight;
      _maxGeneratedTokens = maxGeneratedTokens;
    } catch (_) {
      await encoder.close();
      rethrow;
    }
  }

  @override
  Future<List<String>?> recognize(List<List<InkSample>> strokes) async {
    if (strokes.isEmpty || strokes.every((stroke) => stroke.isEmpty)) {
      return null;
    }
    await _ensureLoaded();
    final image = await _rasterizer.rasterize(
      strokes,
      targetWidth: _inputWidth,
      targetHeight: _inputHeight,
    );
    if (image == null) return null;
    final encoder = _encoder!;
    final decoder = _decoder!;
    final vocabulary = _vocabulary!;
    final ids = _tokenIds!;
    final imageTensor = await OrtValue.fromList(image, [
      1,
      1,
      _inputHeight,
      _inputWidth,
    ]);
    late final Map<String, OrtValue> encoderOutputs;
    try {
      encoderOutputs = await encoder.run({'image': imageTensor});
    } finally {
      await imageTensor.dispose();
    }
    final memory = encoderOutputs['memory'];
    if (memory == null) {
      for (final value in encoderOutputs.values) {
        await value.dispose();
      }
      throw StateError('Formula encoder returned no memory tensor.');
    }
    var beams = <_FormulaBeam>[
      _FormulaBeam(tokens: [ids['<bos>']!], score: 0, generated: 0),
    ];
    try {
      for (var step = 0; step < _maxGeneratedTokens; step++) {
        final next = <_FormulaBeam>[];
        for (final beam in beams) {
          if (beam.finished) {
            next.add(beam);
            continue;
          }

          final tokenTensor = await OrtValue.fromList(
            Int32List.fromList(beam.tokens),
            [1, beam.tokens.length],
          );
          late final Map<String, OrtValue> decoderOutputs;
          try {
            decoderOutputs = await decoder.run({
              'memory': memory,
              'tokens': tokenTensor,
            });
          } finally {
            await tokenTensor.dispose();
          }
          final logitsValue = decoderOutputs['logits'];
          if (logitsValue == null) {
            for (final value in decoderOutputs.values) {
              await value.dispose();
            }
            throw StateError('Formula decoder returned no logits tensor.');
          }
          final logits = await logitsValue.asFlattenedList();
          final logitsShape = logitsValue.shape;
          for (final value in decoderOutputs.values) {
            await value.dispose();
          }
          if (logitsShape.length != 3 ||
              logitsShape[0] != 1 ||
              logitsShape[2] != vocabulary.length) {
            throw StateError(
              'Formula decoder returned an unexpected output shape.',
            );
          }
          final offset = (logitsShape[1] - 1) * vocabulary.length;
          if (logits.length < offset + vocabulary.length) {
            throw StateError(
              'Formula decoder returned an unexpected output shape.',
            );
          }
          var maximum = double.negativeInfinity;
          for (var i = 0; i < vocabulary.length; i++) {
            final value = (logits[offset + i] as num).toDouble();
            if (!value.isFinite) continue;
            if (value > maximum) maximum = value;
          }
          if (!maximum.isFinite) {
            throw StateError('Formula decoder returned nonfinite logits.');
          }
          var expSum = 0.0;
          for (var i = 0; i < vocabulary.length; i++) {
            final value = (logits[offset + i] as num).toDouble();
            if (value.isFinite) expSum += math.exp(value - maximum);
          }
          final logNormalizer = maximum + math.log(expSum);
          final tokenOrder = List<int>.generate(vocabulary.length, (i) => i)
            ..sort((a, b) {
              final aValue = (logits[offset + a] as num).toDouble();
              final bValue = (logits[offset + b] as num).toDouble();
              return bValue.compareTo(aValue);
            });
          var added = 0;
          for (final token in tokenOrder) {
            if (token == ids['<pad>'] ||
                token == ids['<bos>'] ||
                token == ids['<unk>']) {
              continue;
            }
            final logit = (logits[offset + token] as num).toDouble();
            if (!logit.isFinite) continue;
            next.add(
              _FormulaBeam(
                tokens: [...beam.tokens, token],
                score: beam.score + logit - logNormalizer,
                generated: beam.generated + 1,
                finished: token == ids['<eos>'],
              ),
            );
            added++;
            if (added == _beamWidth) break;
          }
        }

        next.sort((a, b) => b.rank.compareTo(a.rank));
        final unique = <String>{};
        beams = [
          for (final candidate in next)
            if (unique.add(candidate.tokens.join(','))) candidate,
        ].take(_beamWidth).toList(growable: false);
        if (beams.isEmpty || beams.every((beam) => beam.finished)) break;
      }
    } finally {
      await memory.dispose();
    }
    final candidates = <String>[];
    final seen = <String>{};
    for (final beam in beams) {
      final text = beam.tokens
          .skip(1)
          .takeWhile((id) => id != ids['<eos>'])
          .map((id) => vocabulary[id])
          .join(' ')
          .trim();
      if (text.isNotEmpty && seen.add(text)) candidates.add(text);
    }
    return candidates.isEmpty ? null : candidates;
  }

  @override
  Future<void> close() async {
    final encoder = _encoder;
    final decoder = _decoder;
    _encoder = null;
    _decoder = null;
    if (encoder != null) await encoder.close();
    if (decoder != null) await decoder.close();
  }
}

class _FormulaBeam {
  const _FormulaBeam({
    required this.tokens,
    required this.score,
    required this.generated,
    this.finished = false,
  });

  final List<int> tokens;
  final double score;
  final int generated;
  final bool finished;

  double get rank =>
      score /
      math.pow((5 + generated) / 6, RealMathFormulaOcr._lengthPenaltyAlpha);
}
