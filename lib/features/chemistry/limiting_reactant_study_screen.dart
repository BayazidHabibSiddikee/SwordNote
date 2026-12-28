import 'package:flutter/material.dart';

import 'limiting_reactant_study.dart';

class LimitingReactantStudyScreen extends StatefulWidget {
  const LimitingReactantStudyScreen({super.key, this.initial});

  final LimitingReactantStudy? initial;

  @override
  State<LimitingReactantStudyScreen> createState() =>
      _LimitingReactantStudyScreenState();
}

class _LimitingReactantStudyScreenState
    extends State<LimitingReactantStudyScreen> {
  late double _hydrogen = widget.initial?.hydrogen ?? 5;
  late double _oxygen = widget.initial?.oxygen ?? 2;

  @override
  Widget build(BuildContext context) {
    final study = LimitingReactantStudy(hydrogen: _hydrogen, oxygen: _oxygen);
    return Scaffold(
      appBar: AppBar(title: const Text('Limiting reactant practice')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text('Make water from hydrogen and oxygen',
                    style: Theme.of(context).textTheme.headlineSmall),
                const SizedBox(height: 8),
                const Text('2H₂ + O₂ → 2H₂O  ·  2 mol H₂ reacts with 1 mol O₂'),
                const SizedBox(height: 16),
                _amountSlider(
                  label: 'Hydrogen (H₂)', value: _hydrogen,
                  onChanged: (v) => setState(() => _hydrogen = v),
                ),
                _amountSlider(
                  label: 'Oxygen (O₂)', value: _oxygen,
                  onChanged: (v) => setState(() => _oxygen = v),
                ),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Limiting reactant: ${study.limitingReactant}',
                            style: Theme.of(context).textTheme.titleMedium),
                        const SizedBox(height: 12),
                        Text('Theoretical water: ${study.water.toStringAsFixed(2)} mol',
                            key: const ValueKey('limiting-reactant-water')),
                        Text('Hydrogen left: ${study.hydrogenLeft.toStringAsFixed(2)} mol'),
                        Text('Oxygen left: ${study.oxygenLeft.toStringAsFixed(2)} mol'),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                const Text('Assumes the reaction goes to completion with no side reaction. Real reactions may produce less product.'),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _amountSlider({
    required String label,
    required double value,
    required ValueChanged<double> onChanged,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text('$label: ${value.toStringAsFixed(1)} mol'),
      Slider(
        key: ValueKey('stoichiometry-${label.toLowerCase()}'),
        value: value,
        min: 0,
        max: 20,
        divisions: 200,
        label: '${value.toStringAsFixed(1)} mol',
        onChanged: onChanged,
      ),
    ],
  );
}
