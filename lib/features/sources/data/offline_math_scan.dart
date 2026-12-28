import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_onnxruntime/flutter_onnxruntime.dart';

import '../domain/math_ocr_vocabulary.dart';
import 'math_scan_preprocess.dart';

/// One selected formula crop. The returned text is an unverified suggestion.
class OfflineMathScan {
  static const _assets = 'assets/models/math_ocr';

  Future<String> recognize(Uint8List png) async {
    if (kIsWeb)
      throw UnsupportedError(
        'Offline scan recognition is unavailable on this platform.',
      );
    final input = await compute(MathScanInput.fromPng, png);
    final vocabJson = await rootBundle.loadString(
      '$_assets/swordnote-math-vocab.json',
    );
    final vocabulary = MathOcrVocabulary.fromJson(
      jsonDecode(vocabJson) as Map<String, dynamic>,
    );
    final runtime = OnnxRuntime();
    OrtSession? encoder, decoder;
    final retained = <OrtValue>[];
    try {
      final options = OrtSessionOptions(
        intraOpNumThreads: 1,
        interOpNumThreads: 1,
      );
      encoder = await runtime.createSessionFromAsset(
        '$_assets/math1d_v2_enc.onnx',
        options: options,
      );
      decoder = await runtime.createSessionFromAsset(
        '$_assets/math1d_v2_dec_step_kv.onnx',
        options: options,
      );
      final x = await OrtValue.fromList(input.pixels, [
        1,
        1,
        96,
        input.paddedWidth,
      ]);
      retained.add(x);
      final width = await OrtValue.fromList(Int64List.fromList([input.width]), [
        1,
      ]);
      retained.add(width);
      final encoded = await encoder.run({'x': x, 'w': width});
      retained.addAll(encoded.values);
      final ck = encoded['ck']!, cv = encoded['cv']!, mask = encoded['cmask']!;
      var sk = await OrtValue.fromList(Float32List(0), [3, 1, 8, 0, 24]);
      retained.add(sk);
      var sv = await OrtValue.fromList(Float32List(0), [3, 1, 8, 0, 24]);
      retained.add(sv);
      var current = 1;
      final ids = <int>[];
      final continuation = vocabulary.tokenId(r'\cont');
      var ended = false;
      for (var step = 0; step < 320; step++) {
        final token = await OrtValue.fromList(Int64List.fromList([current]), [
          1,
        ]);
        final position = await OrtValue.fromList(Int64List.fromList([step]), [
          1,
        ]);
        Map<String, OrtValue> result;
        try {
          result = await decoder.run({
            'tok': token,
            'pos_t': position,
            'sk': sk,
            'sv': sv,
            'ck': ck,
            'cv': cv,
            'cmask': mask,
          });
        } finally {
          await token.dispose();
          await position.dispose();
        }
        final oldSk = sk, oldSv = sv;
        sk = result['nsk']!;
        sv = result['nsv']!;
        retained.add(sk);
        retained.add(sv);
        retained.remove(oldSk);
        retained.remove(oldSv);
        await oldSk.dispose();
        await oldSv.dispose();
        final logits = result['logits']!;
        try {
          final values = await logits.asFlattenedList();
          if (values.length != 2048)
            throw const FormatException('Unexpected OCR output.');
          var best = double.negativeInfinity, next = -1;
          for (var i = 0; i < values.length; i++) {
            if (step == 0 && i == continuation) continue;
            final score = (values[i] as num).toDouble();
            if (!score.isFinite)
              throw const FormatException('Invalid OCR output.');
            if (score > best) {
              best = score;
              next = i;
            }
          }
          if (next < 0) throw const FormatException('No OCR candidate.');
          if (next == 2) {
            ended = true;
            break;
          }
          ids.add(next);
          current = next;
        } finally {
          await logits.dispose();
        }
      }
      if (!ended)
        throw const FormatException('The selected equation is too long.');
      final raw = vocabulary.decode(ids).trim();
      if (raw.isEmpty)
        throw const FormatException('No equation was recognized.');
      return raw;
    } finally {
      for (final tensor in retained.reversed) {
        await tensor.dispose();
      }
      await decoder?.close();
      await encoder?.close();
    }
  }
}
