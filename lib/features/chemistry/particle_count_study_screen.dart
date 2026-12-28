import 'package:flutter/material.dart';

import 'particle_count_study.dart';

class ParticleCountStudyScreen extends StatefulWidget {
  const ParticleCountStudyScreen({super.key, this.initial});

  final ParticleCountStudy? initial;

  @override
  State<ParticleCountStudyScreen> createState() =>
      _ParticleCountStudyScreenState();
}

class _ParticleCountStudyScreenState extends State<ParticleCountStudyScreen> {
  late double _amount = widget.initial?.amountMoles ?? 0.25;
  late int _atomsPerMolecule = widget.initial?.atomsPerMolecule ?? 3;

  @override
  Widget build(BuildContext context) {
    final study = ParticleCountStudy(
      amountMoles: _amount,
      atomsPerMolecule: _atomsPerMolecule,
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Moles to particles practice')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  'Count molecules in a sample',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 8),
                const Text(
                  'For CO₂, each molecule has one carbon atom and two oxygen atoms.',
                ),
                const SizedBox(height: 16),
                Text('Amount: ${_amount.toStringAsFixed(2)} mol'),
                Slider(
                  key: const ValueKey('particle-count-moles'),
                  value: _amount,
                  min: 0.01,
                  max: 10,
                  divisions: 999,
                  label: '${_amount.toStringAsFixed(2)} mol',
                  onChanged: (value) => setState(() => _amount = value),
                ),
                Text('Atoms in each molecule: $_atomsPerMolecule'),
                Slider(
                  key: const ValueKey('particle-count-atoms-per-molecule'),
                  value: _atomsPerMolecule.toDouble(),
                  min: 1,
                  max: 12,
                  divisions: 11,
                  label: '$_atomsPerMolecule atoms',
                  onChanged: (value) =>
                      setState(() => _atomsPerMolecule = value.round()),
                ),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('molecules = n × Nₐ',
                            style: Theme.of(context).textTheme.titleMedium),
                        Text(
                          '${_amount.toStringAsFixed(2)} × 6.022 × 10²³ '
                          '= ${_scientific(study.molecules)} molecules',
                        ),
                        const SizedBox(height: 12),
                        Text('atoms = molecules × atoms per molecule',
                            style: Theme.of(context).textTheme.titleMedium),
                        Text(
                          '${_scientific(study.molecules)} × $_atomsPerMolecule '
                          '= ${_scientific(study.totalAtoms)} atoms',
                          key: const ValueKey('particle-count-total-atoms'),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'This counts particles mathematically using Avogadro’s constant. It does not identify or render a molecule structure.',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _scientific(double value) => value.toStringAsExponential(2);
}
