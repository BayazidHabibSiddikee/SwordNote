import 'package:flutter/material.dart';

import 'energy_transfer_study.dart';

class EnergyTransferStudyScreen extends StatefulWidget {
  const EnergyTransferStudyScreen({super.key, this.initial});

  final EnergyTransferStudy? initial;

  @override
  State<EnergyTransferStudyScreen> createState() =>
      _EnergyTransferStudyScreenState();
}

class _EnergyTransferStudyScreenState extends State<EnergyTransferStudyScreen> {
  late double _energy = widget.initial?.energyKj ?? 8000;
  late double _percent = widget.initial?.transferPercent ?? 10;

  String _number(double value) => value == value.roundToDouble()
      ? value.toStringAsFixed(0)
      : value.toStringAsFixed(1);

  @override
  Widget build(BuildContext context) {
    final passedOn = _energy * _percent / 100;
    final notPassedOn = _energy - passedOn;
    return Scaffold(
      appBar: AppBar(title: const Text('Food chain energy')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  'Estimate energy passed on',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 8),
                const Text(
                  'This simple model multiplies energy at one trophic level by an estimated transfer percentage. The often-used 10% is a rough classroom approximation, not a fixed rule for real ecosystems.',
                ),
                const SizedBox(height: 20),
                Text('Energy at this level: ${_number(_energy)} kJ'),
                Slider(
                  key: const ValueKey('energy-transfer-input'),
                  value: _energy,
                  min: 0,
                  max: 20000,
                  divisions: 200,
                  label: '${_number(_energy)} kJ',
                  onChanged: (value) => setState(() => _energy = value),
                ),
                Text('Estimated transfer: ${_number(_percent)}%'),
                Slider(
                  key: const ValueKey('energy-transfer-percent'),
                  value: _percent,
                  min: 0,
                  max: 50,
                  divisions: 50,
                  label: '${_number(_percent)}%',
                  onChanged: (value) => setState(() => _percent = value),
                ),
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          '${_number(passedOn)} kJ estimated for the next level',
                          key: const ValueKey('energy-transfer-result'),
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        Text(
                          '${_number(_energy)} × ${_number(_percent)} ÷ 100 = ${_number(passedOn)} kJ',
                        ),
                        const SizedBox(height: 8),
                        LinearProgressIndicator(
                          value: _energy == 0 ? 0 : passedOn / _energy,
                          semanticsLabel: 'Estimated fraction passed to next level',
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '${_number(notPassedOn)} kJ is not counted as transfer to the next level in this estimate.',
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'In a real food chain, energy may be used in life processes, released as heat, or remain in material that the next level does not eat or digest. This estimate does not track those pathways separately.',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
