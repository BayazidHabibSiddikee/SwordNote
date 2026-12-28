import 'package:flutter/material.dart';
import 'stoichiometry.dart';
import 'visualization_request.dart';

String moleDisplay(double value) {
  if (value != 0 && (value.abs() < .001 || value.abs() >= 10000))
    return value.toStringAsExponential(4);
  return value.toStringAsFixed(4).replaceFirst(RegExp(r'\.?0+$'), '');
}

class StoichiometryScreen extends StatefulWidget {
  const StoichiometryScreen({super.key, required this.reaction});
  final BalancedReaction reaction;
  @override
  State<StoichiometryScreen> createState() => _StoichiometryScreenState();
}

class _StoichiometryScreenState extends State<StoichiometryScreen> {
  Stoichiometry? _model;
  String? _unsupported;
  late final Map<String, TextEditingController> _controllers;
  @override
  void initState() {
    super.initState();
    try {
      _model = Stoichiometry(widget.reaction);
    } on FormatException catch (error) {
      _unsupported = error.message;
    }
    _controllers = {
      if (_model != null)
        for (final s in widget.reaction.reactants)
          s.formula: TextEditingController(text: '1'),
    };
  }

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final input = <String, double>{};
    final invalid = <String>{};
    for (final e in _controllers.entries) {
      final n = double.tryParse(e.value.text.trim());
      if (n == null || !n.isFinite || n < 0 || n > Stoichiometry.maxMoles) {
        invalid.add(e.key);
      } else {
        input[e.key] = n;
      }
    }
    final result = invalid.isEmpty ? _model?.calculate(input) : null;
    return Scaffold(
      appBar: AppBar(title: const Text('Stoichiometry')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  widget.reaction.equation,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Theoretical mole ratios from a balanced equation. Assumes complete conversion of the limiting reactant and no competing reactions. Not a real yield, mechanism or experimental procedure.',
                ),
                const SizedBox(height: 12),
                if (_unsupported != null)
                  Text(_unsupported!)
                else ...[
                  const Text(
                    'Enter starting amounts in mol. The starting values are examples.',
                  ),
                  const SizedBox(height: 12),
                  for (final species in widget.reaction.reactants) ...[
                    TextField(
                      key: ValueKey('reactant-${species.formula}'),
                      controller: _controllers[species.formula],
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText: '${species.formula} starting amount',
                        suffixText: 'mol',
                        errorText: invalid.contains(species.formula)
                            ? 'Enter 0–10000 mol'
                            : null,
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (result == null)
                    const Text('Fix the reactant amounts to calculate.')
                  else ...[
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              result.extent == 0
                                  ? 'No product predicted from these amounts'
                                  : 'Limiting: ${result.limiting.join(', ')}',
                              key: const ValueKey('limiting-reactants'),
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            Text(
                              'Reaction extent: ${moleDisplay(result.extent)} mol',
                            ),
                            const SizedBox(height: 12),
                            const Text(
                              'Reactants — remaining amount and fraction',
                            ),
                            for (final species
                                in widget.reaction.reactants) ...[
                              const SizedBox(height: 8),
                              Text(
                                '${species.formula}: ${moleDisplay(result.remaining[species.formula]!)} mol remaining',
                                key: ValueKey('remaining-${species.formula}'),
                              ),
                              LinearProgressIndicator(
                                value: input[species.formula] == 0
                                    ? 0
                                    : (result.remaining[species.formula]! /
                                              input[species.formula]!)
                                          .clamp(0.0, 1.0)
                                          .toDouble(),
                                semanticsLabel:
                                    'Fraction of starting ${species.formula} remaining',
                              ),
                            ],
                            const SizedBox(height: 16),
                            const Text('Theoretical products (mol)'),
                            for (final product in result.products.entries)
                              ListTile(
                                contentPadding: EdgeInsets.zero,
                                title: Text(product.key),
                                trailing: Text(
                                  '${moleDisplay(product.value)} mol',
                                  key: ValueKey('product-${product.key}'),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
