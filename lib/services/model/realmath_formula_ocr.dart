import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_onnxruntime/flutter_onnxruntime.dart';

import 'models.dart';

abstract interface class FormulaImageCandidateRecognizer {
  Future<String?> recognize(List<List<InkSample>> strokes);

  Future<void> close();
}

/// Render selected vector ink to the fixed image format used for RealMath.
class FormulaInkRasterizer {
  const FormulaInkRasterizer();

  static const width = 512;
  static const height = 64;

  Future<Float32List?> rasterize(List<List<InkSample>> strokes) async {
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
    final sourceWidth = (right - left).abs().clamp(1.0, 1e8).toDouble();
    final sourceHeight = (bottom - top).abs().clamp(1.0, 1e8).toDouble();
    const margin = 4.0;
    final scale = ((width - margin * 2) / sourceWidth)
        .clamp(0.001, (height - margin * 2) / sourceHeight)
        .toDouble();
    final drawnWidth = sourceWidth * scale;
    final drawnHeight = sourceHeight * scale;
    final offsetX = (width - drawnWidth) / 2;
    final offsetY = (height - drawnHeight) / 2;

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
          offsetX + (stroke.first.x - left) * scale,
          offsetY + (stroke.first.y - top) * scale,
        );
      for (final point in stroke.skip(1)) {
        path.lineTo(
          offsetX + (point.x - left) * scale,
          offsetY + (point.y - top) * scale,
        );
      }
      canvas.drawPath(path, paint);
      if (stroke.length == 1) {
        canvas.drawCircle(
          ui.Offset(
            offsetX + (stroke.first.x - left) * scale,
            offsetY + (stroke.first.y - top) * scale,
          ),
          paint.strokeWidth / 2,
          paint,
        );
      }
    }
    final picture = recorder.endRecording();
    final image = await picture.toImage(width, height);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    picture.dispose();
    image.dispose();
    if (byteData == null) return null;
    final rgba = byteData.buffer.asUint8List(
      byteData.offsetInBytes,
      byteData.lengthInBytes,
    );
    final values = Float32List(width * height);
    for (var i = 0; i < values.length; i++) {
      values[i] = 1 - rgba[i * 4] / 255.0;
    }
    return values;
  }
}

/// Bundled, offline image-to-LaTeX candidate from the Stage 170 RealMath run.
/// It returns one editable hypothesis; it never replaces the source strokes.
class RealMathFormulaOcr implements FormulaImageCandidateRecognizer {
  RealMathFormulaOcr({OnnxRuntime? runtime})
    : _runtime = runtime ?? OnnxRuntime();

  static const _assetRoot = 'assets/models/realmath-hmer-v1';
  static const _maxGeneratedTokens = 120;
  final OnnxRuntime _runtime;
  final FormulaInkRasterizer _rasterizer = const FormulaInkRasterizer();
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
    final tokens = (manifest['tokens'] as List).cast<String>();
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
    } catch (_) {
      await encoder.close();
      rethrow;
    }
  }

  @override
  Future<String?> recognize(List<List<InkSample>> strokes) async {
    final image = await _rasterizer.rasterize(strokes);
    if (image == null) return null;
    await _ensureLoaded();
    final encoder = _encoder!;
    final decoder = _decoder!;
    final vocabulary = _vocabulary!;
    final ids = _tokenIds!;
    final imageTensor = await OrtValue.fromList(image, [
      1,
      1,
      FormulaInkRasterizer.height,
      FormulaInkRasterizer.width,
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
    final generated = <int>[ids['<bos>']!];
    try {
      for (var step = 0; step < _maxGeneratedTokens; step++) {
        final tokenTensor = await OrtValue.fromList(
          Int32List.fromList(generated),
          [1, generated.length],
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
        for (final value in decoderOutputs.values) {
          await value.dispose();
        }
        final offset = (generated.length - 1) * vocabulary.length;
        if (logits.length < offset + vocabulary.length) {
          throw StateError(
            'Formula decoder returned an unexpected output shape.',
          );
        }
        var best = 0;
        for (var i = 1; i < vocabulary.length; i++) {
          if ((logits[offset + i] as num) > (logits[offset + best] as num)) {
            best = i;
          }
        }
        if (best == ids['<eos>']) break;
        if (best == ids['<pad>'] ||
            best == ids['<bos>'] ||
            best == ids['<unk>']) {
          return null;
        }
        generated.add(best);
      }
    } finally {
      await memory.dispose();
    }
    final text = generated.skip(1).map((id) => vocabulary[id]).join(' ').trim();
    return text.isEmpty ? null : text;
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
