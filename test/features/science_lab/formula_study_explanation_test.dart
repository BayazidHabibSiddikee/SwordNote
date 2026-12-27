import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/formula_engine.dart';
import 'package:swordnote/features/science_lab/formula_study_explanation.dart';

void main() {
  String explain(String input) {
    final model = FormulaParser().parse(input).model!;
    return formulaStudyExplanation(model, model.variables.first.symbol);
  }

  test('explains the parsed shape, not a preset or a guessed subject', () {
    expect(explain('y=x²'), contains('parabola opening upward'));
    expect(explain('y=-x²'), contains('parabola opening downward'));
    expect(explain('y=2x+1'), contains('straight line that rises'));
    expect(explain('y=1-2x'), contains('straight line that falls'));
    expect(explain('y=1/x'), isNot(contains('straight line')));
    expect(
      explain('y=1/x'),
      contains('Units or physical meaning are not inferred'),
    );
  });
  test('physics explanation preserves the conditional work-energy meaning', () {
    expect(explain('F=mg'), contains('Doubling mass at fixed gravity'));
    expect(explain('W=½mv²'), contains('initial speed is zero'));
  });
}
