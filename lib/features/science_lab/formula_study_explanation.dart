import 'formula_engine.dart';

/// Short offline explanations grounded in the actual parsed relationship.
/// Do not infer units, a physical model, or a curve type from arbitrary text.
String formulaStudyExplanation(FormulaModel model, String axis) {
  if (model.scene == FormulaScene.weight) {
    return 'Weight is the downward force of gravity on a mass. '
        'Doubling mass at fixed gravity doubles weight.';
  }
  if (model.scene != FormulaScene.generic) return model.description;

  final polynomial = model.exactQuadratic(axis);
  final String relationship;
  if (polynomial != null) {
    final c = polynomial.scaled;
    if (c[2] != 0) {
      relationship =
          'This is a quadratic relationship: the graph is a parabola '
          'opening ${c[2] > 0 ? 'upward' : 'downward'}.';
    } else if (c[1] != 0) {
      relationship =
          'This is a linear relationship: the graph is a straight line '
          'that ${c[1] > 0 ? 'rises' : 'falls'} as $axis increases.';
    } else {
      relationship = 'The output is constant as $axis changes.';
    }
  } else {
    relationship =
        'Each plotted point gives the output for one value of $axis.';
  }
  return '$relationship Units or physical meaning are not inferred.';
}
