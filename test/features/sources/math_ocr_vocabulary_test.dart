import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/sources/domain/math_ocr_vocabulary.dart';
import 'package:swordnote/features/sources/domain/scan_formula_draft.dart';

void main() {
  test('pinned vocabulary decodes a raw equation for explicit review', () {
    final json = jsonDecode(
      File('test/fixtures/pleias_math/vocab.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final vocab = MathOcrVocabulary.fromJson(json);
    final raw = vocab.decode([1, 856, 440, 31, 20, 856, 2]);
    expect(raw, r'$$x=2$$');
    expect(ScanFormulaDraft.tryFromOcr(raw)?.reviewText, 'solve x=2');
    expect(vocab.decode([856, 367, 440, 445, 31, 21, 856]), r'$$\text{x}=3$$');
    expect(vocab.decode([977]), '_{');
    expect(() => vocab.decode([856, 440]), throwsFormatException);
  });

  test('rejects malformed vocabularies and unbounded token output', () {
    expect(
      () => MathOcrVocabulary.fromJson({
        'base_itos': ['a', 'b', 'c', 'd'],
        'itos': ['a', 'b', 'c', 'd', 'e'],
        'merges': [
          [4, 0, 4],
        ],
      }),
      throwsFormatException,
    );
    final vocab = MathOcrVocabulary.fromJson({
      'base_itos': ['pad', 'bos', 'eos', 'unk', 'x'],
      'itos': ['pad', 'bos', 'eos', 'unk', 'x'],
      'merges': [],
    });
    expect(() => vocab.decode([5]), throwsFormatException);
    expect(() => vocab.decode(List.filled(321, 4)), throwsFormatException);
  });
}
