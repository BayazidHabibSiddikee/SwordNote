import 'package:flutter/material.dart';

import 'moles_study.dart';

class MolesStudyScreen extends StatefulWidget {
  const MolesStudyScreen({super.key, this.initial});

  final MolesStudy? initial;

  @override
  State<MolesStudyScreen> createState() => _MolesStudyScreenState();
}

class _MolesStudyScreenState extends State<MolesStudyScreen> {
  late double _mass = widget.initial?.massGrams ?? 36;
  late double _molarMass = widget.initial?.molarMass ?? 18;

  @override
  Widget build(BuildContext context) {
    final study = MolesStudy(massGrams: _mass, molarMass: _molarMass);
    return Scaffold(
      appBar: AppBar(title: const Text('Mass to moles practice')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  'How much substance is there?',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Moles let us count tiny particles using a measurable sample mass.',
                ),
                const SizedBox(height: 16),
                _slider(
                  key: 'moles-mass',
                  label: 'Sample mass',
                  value: _mass,
                  unit: 'g',
                  max: 100,
                  divisions: 198,
                  onChanged: (value) => setState(() => _mass = value),
                ),
                _slider(
                  key: 'moles-molar-mass',
                  label: 'Molar mass',
                  value: _molarMass,
                  unit: 'g/mol',
                  max: 100,
                  divisions: 198,
                  onChanged: (value) => setState(() => _molarMass = value),
                ),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('n = m ÷ M',
                            style: Theme.of(context).textTheme.titleLarge),
                        const SizedBox(height: 8),
                        Text(
                          '${_number(_mass)} g ÷ ${_number(_molarMass)} g/mol '
                          '= ${_number(study.amountMoles)} mol',
                          key: const ValueKey('moles-result'),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'The grams cancel: g ÷ (g/mol) leaves mol.',
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _slider({
    required String key,
    required String label,
    required double value,
    required String unit,
    required double max,
    required int divisions,
    required ValueChanged<double> onChanged,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text('$label: ${_number(value)} $unit'),
      Slider(
        key: ValueKey(key),
        value: value,
        min: 1,
        max: max,
        divisions: divisions,
        label: '${_number(value)} $unit',
        onChanged: onChanged,
      ),
    ],
  );

  String _number(double value) => value.toStringAsFixed(2);
}
