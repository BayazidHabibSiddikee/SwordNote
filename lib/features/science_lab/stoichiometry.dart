import 'dart:math' as math;

import 'visualization_request.dart';

/// Textbook coefficient arithmetic only. No temperature, mechanism,
/// equilibrium, rate, real-world conditions, or experimental yield prediction.
class StoichiometryResult {
  const StoichiometryResult({
    required this.extent,
    required this.limiting,
    required this.remaining,
    required this.products,
  });

  final double extent;
  final List<String> limiting;
  final Map<String, double> remaining, products;
}

class Stoichiometry {
  Stoichiometry(this.reaction) {
    final left = reaction.reactants.map((s) => s.formula).toSet();
    final right = reaction.products.map((s) => s.formula).toSet();
    if (left.length != reaction.reactants.length ||
        right.length != reaction.products.length ||
        left.intersection(right).isNotEmpty) {
      throw const FormatException(
        'Use a net balanced equation with each species once; cancel unchanged species first.',
      );
    }
  }

  static const maxMoles = 10000.0;
  final BalancedReaction reaction;

  StoichiometryResult calculate(Map<String, double> initial) {
    if (initial.length != reaction.reactants.length) {
      throw const FormatException('Enter an amount for every reactant.');
    }
    var extent = double.infinity;
    for (final reactant in reaction.reactants) {
      final quantity = initial[reactant.formula];
      if (quantity == null ||
          !quantity.isFinite ||
          quantity < 0 ||
          quantity > maxMoles) {
        throw const FormatException(
          'Use finite nonnegative reactant amounts up to 10000 mol.',
        );
      }
      extent = math.min(extent, quantity / reactant.coefficient);
    }
    final limiting = <String>[];
    final remaining = <String, double>{};
    for (final reactant in reaction.reactants) {
      final input = initial[reactant.formula]!;
      final used = extent * reactant.coefficient;
      final leftover = math.max(0.0, input - used);
      // Relative floating point tolerance; do not mask genuinely tiny excess.
      final tolerance = math.max(input.abs(), used.abs()) * 1e-10;
      if (leftover <= tolerance) limiting.add(reactant.formula);
      remaining[reactant.formula] = leftover <= tolerance ? 0.0 : leftover;
    }
    return StoichiometryResult(
      extent: extent,
      limiting: List.unmodifiable(limiting),
      remaining: Map.unmodifiable(remaining),
      products: Map.unmodifiable({
        for (final product in reaction.products)
          product.formula: extent * product.coefficient,
      }),
    );
  }
}
