import 'package:flutter/material.dart';

import 'titration_study.dart';

class TitrationStudyScreen extends StatefulWidget {
  const TitrationStudyScreen({super.key, this.initial});

  final TitrationStudy? initial;

  @override
  State<TitrationStudyScreen> createState() => _TitrationStudyScreenState();
}

class _TitrationStudyScreenState extends State<TitrationStudyScreen> {
  late double _acidVolume = widget.initial?.acidVolumeMl ?? 25;
  late double _acidConcentration = widget.initial?.acidConcentration ?? 0.1;
  late double _baseConcentration = widget.initial?.baseConcentration ?? 0.1;

  @override
  Widget build(BuildContext context) {
    final study = TitrationStudy(
      acidVolumeMl: _acidVolume,
      acidConcentration: _acidConcentration,
      baseConcentration: _baseConcentration,
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Strong-acid titration practice')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  'Find the equivalence volume',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 8),
                const Text(
                  'HCl + NaOH → NaCl + H₂O. One mole of HCl reacts with one mole of NaOH.',
                ),
                const SizedBox(height: 16),
                _slider(
                  key: 'titration-acid-volume',
                  label: 'HCl sample volume',
                  value: _acidVolume,
                  min: 1,
                  max: 100,
                  divisions: 198,
                  unit: 'mL',
                  onChanged: (value) => setState(() => _acidVolume = value),
                ),
                _slider(
                  key: 'titration-acid-concentration',
                  label: 'HCl concentration',
                  value: _acidConcentration,
                  min: 0.01,
                  max: 1,
                  divisions: 99,
                  unit: 'mol/L',
                  onChanged: (value) =>
                      setState(() => _acidConcentration = value),
                ),
                _slider(
                  key: 'titration-base-concentration',
                  label: 'NaOH concentration',
                  value: _baseConcentration,
                  min: 0.01,
                  max: 1,
                  divisions: 99,
                  unit: 'mol/L',
                  onChanged: (value) =>
                      setState(() => _baseConcentration = value),
                ),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('At equivalence, acid and base moles match.',
                            style: Theme.of(context).textTheme.titleMedium),
                        const SizedBox(height: 8),
                        Text(
                          'HCl amount: ${_scientific(study.acidMoles)} mol',
                        ),
                        Text(
                          'NaOH volume = moles ÷ concentration',
                        ),
                        Text(
                          '${_scientific(study.acidMoles)} mol ÷ '
                          '${_number(_baseConcentration)} mol/L = '
                          '${_number(study.baseVolumeAtEquivalenceMl)} mL',
                          key: const ValueKey('titration-equivalence-volume'),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Ideal calculation for strong, monoprotic acid and base with a 1:1 reaction. It does not model indicator color, mixing, or a real laboratory procedure.',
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
    required double min,
    required double max,
    required int divisions,
    required String unit,
    required ValueChanged<double> onChanged,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text('$label: ${_number(value)} $unit'),
      Slider(
        key: ValueKey(key),
        value: value,
        min: min,
        max: max,
        divisions: divisions,
        label: '${_number(value)} $unit',
        onChanged: onChanged,
      ),
    ],
  );

  String _number(double value) => value.toStringAsFixed(2);
  String _scientific(double value) => value.toStringAsExponential(2);
}
