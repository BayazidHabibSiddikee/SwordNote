import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/recognized_candidates.dart';

void main() {
  test('selection candidates retain exact formulas and source line order', () {
    final candidates = recognizedCandidates(
      'Class notes\nF = mg\nW = ½mv²\nN2 + 3H2 -> 2NH3\nF = mg',
    );
    expect(candidates.map((c) => c.text), [
      'F = mg',
      'W = ½mv²',
      'N2 + 3H2 -> 2NH3',
    ]);
    expect(candidates.map((c) => c.lineNumber), [2, 3, 4]);
  });
  test(
    'long prose and over-limit lines are not truncated into candidate equations',
    () {
      final candidates = recognizedCandidates(
        'x = ${'x' * 513}\nordinary prose\ny = 2x',
      );
      expect(candidates.map((c) => c.text), ['y = 2x']);
    },
  );
}
