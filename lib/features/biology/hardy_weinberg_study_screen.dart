import 'package:flutter/material.dart';

import 'hardy_weinberg_study.dart';

class HardyWeinbergStudyScreen extends StatefulWidget {
  const HardyWeinbergStudyScreen({super.key, this.initial});

  final HardyWeinbergStudy? initial;

  @override
  State<HardyWeinbergStudyScreen> createState() =>
      _HardyWeinbergStudyScreenState();
}

class _HardyWeinbergStudyScreenState extends State<HardyWeinbergStudyScreen> {
  late double _p = widget.initial?.p ?? .70;

  String _percent(double value) => '${(value * 100).toStringAsFixed(1)}%';

  Widget _frequencyRow(String label, double value, Color color) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('$label: ${_percent(value)}'),
        const SizedBox(height: 4),
        LinearProgressIndicator(
          value: value,
          color: color,
          semanticsLabel: '$label expected frequency',
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final study = HardyWeinbergStudy(p: _p);
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Hardy–Weinberg genetics')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  'Explore expected genotype frequencies',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Set allele A frequency p. The other allele has frequency q = 1 − p. Under the Hardy–Weinberg model, expected genotype proportions are p², 2pq and q².',
                ),
                const SizedBox(height: 16),
                Text('Allele frequency: p = ${_p.toStringAsFixed(2)}'),
                Slider(
                  key: const ValueKey('hardy-weinberg-p'),
                  value: _p,
                  min: 0,
                  max: 1,
                  divisions: 100,
                  label: _p.toStringAsFixed(2),
                  onChanged: (value) => setState(() => _p = value),
                ),
                Text('q = 1 − p = ${study.q.toStringAsFixed(2)}'),
                const SizedBox(height: 8),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _frequencyRow('AA (p²)', study.aa, colors.primary),
                        _frequencyRow(
                          'Aa (2pq)',
                          study.heterozygous,
                          colors.tertiary,
                        ),
                        _frequencyRow(
                          'aa (q²)',
                          study.smallAlleleHomozygous,
                          colors.secondary,
                        ),
                        const Divider(),
                        Text(
                          'Total: ${_percent(study.aa + study.heterozygous + study.smallAlleleHomozygous)}',
                          key: const ValueKey('hardy-weinberg-total'),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'These are model expectations, not a prediction for every real population. The simple model assumes a very large population, random mating, and no selection, mutation or migration. Compare observed data separately before drawing a conclusion.',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
