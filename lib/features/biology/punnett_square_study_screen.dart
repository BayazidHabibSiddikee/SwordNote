import 'package:flutter/material.dart';

import 'punnett_square_study.dart';

class PunnettSquareStudyScreen extends StatefulWidget {
  const PunnettSquareStudyScreen({super.key, this.initial});

  final PunnettSquareStudy? initial;

  @override
  State<PunnettSquareStudyScreen> createState() =>
      _PunnettSquareStudyScreenState();
}

class _PunnettSquareStudyScreenState extends State<PunnettSquareStudyScreen> {
  late String _parent1 = widget.initial?.parent1 ?? 'Aa';
  late String _parent2 = widget.initial?.parent2 ?? 'aa';

  @override
  Widget build(BuildContext context) {
    final study = PunnettSquareStudy(parent1: _parent1, parent2: _parent2);
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Punnett square practice')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  'Predict a single-gene cross',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Each parent passes one allele. A is dominant to a in this simplified model.',
                ),
                const SizedBox(height: 16),
                _parentPicker('Parent 1 genotype', 'punnett-parent-1', _parent1,
                    (value) => setState(() => _parent1 = value)),
                _parentPicker('Parent 2 genotype', 'punnett-parent-2', _parent2,
                    (value) => setState(() => _parent2 = value)),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text('Four equally likely pairings',
                            style: Theme.of(context).textTheme.titleMedium),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            const SizedBox(width: 72),
                            for (final allele in study.parent2Gametes)
                              Expanded(
                                child: Center(
                                  child: Text('Parent 2: $allele'),
                                ),
                              ),
                          ],
                        ),
                        for (var row = 0; row < 2; row++)
                          Row(
                            children: [
                              SizedBox(
                                width: 72,
                                child: Text('Parent 1: ${study.parent1Gametes[row]}'),
                              ),
                              for (var column = 0; column < 2; column++)
                                Expanded(
                                  child: Card(
                                    color: colors.primaryContainer,
                                    child: Padding(
                                      padding: const EdgeInsets.all(12),
                                      child: Center(
                                        child: Text(
                                          study.offspring[row][column],
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleLarge,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        const SizedBox(height: 8),
                        Text(
                          'AA: ${study.count('AA')}/4  ·  '
                          'Aa: ${study.count('Aa')}/4  ·  '
                          'aa: ${study.count('aa')}/4',
                          key: const ValueKey('punnett-genotype-counts'),
                        ),
                        Text(
                          'Dominant trait: ${(study.dominantTraitFraction * 100).toStringAsFixed(0)}%  ·  '
                          'Recessive trait: ${(study.recessiveTraitFraction * 100).toStringAsFixed(0)}%',
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'This is an expected ratio for a simple single-gene model. It does not predict the outcome for each individual child or describe traits controlled by multiple genes.',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _parentPicker(
    String label,
    String key,
    String value,
    ValueChanged<String> onChanged,
  ) => DropdownButtonFormField<String>(
    key: ValueKey(key),
    initialValue: value,
    decoration: InputDecoration(labelText: label),
    items: [
      for (final genotype in PunnettSquareStudy.genotypes)
        DropdownMenuItem(value: genotype, child: Text(genotype)),
    ],
    onChanged: (next) {
      if (next != null) onChanged(next);
    },
  );
}
