import 'package:flutter/material.dart';

import 'mitosis_study.dart';

class MitosisStudyScreen extends StatefulWidget {
  const MitosisStudyScreen({super.key, this.initial});

  final MitosisStudy? initial;

  @override
  State<MitosisStudyScreen> createState() => _MitosisStudyScreenState();
}

class _MitosisStudyScreenState extends State<MitosisStudyScreen> {
  late int _chromosomes = widget.initial?.parentChromosomes ?? 12;

  @override
  Widget build(BuildContext context) {
    final study = MitosisStudy(parentChromosomes: _chromosomes);
    return Scaffold(
      appBar: AppBar(title: const Text('Mitosis practice')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  'One cell divides into two',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 8),
                const Text(
                  'After chromosome copies separate, each daughter cell receives one matching set.',
                ),
                const SizedBox(height: 16),
                Text('Chromosomes in parent cell: $_chromosomes'),
                Slider(
                  key: const ValueKey('mitosis-parent-chromosomes'),
                  value: _chromosomes.toDouble(),
                  min: 2,
                  max: 100,
                  divisions: 98,
                  label: '$_chromosomes chromosomes',
                  onChanged: (value) =>
                      setState(() => _chromosomes = value.round()),
                ),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        _cellDiagram(
                          context,
                          label: 'Parent cell',
                          chromosomes: study.parentChromosomes,
                        ),
                        const Icon(Icons.arrow_downward),
                        Row(
                          children: [
                            Expanded(
                              child: _cellDiagram(
                                context,
                                label: 'Daughter 1',
                                chromosomes: study.chromosomesPerDaughter,
                              ),
                            ),
                            Expanded(
                              child: _cellDiagram(
                                context,
                                label: 'Daughter 2',
                                chromosomes: study.chromosomesPerDaughter,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          '1 parent cell → ${study.daughterCellCount} daughter cells; '
                          'each has ${study.chromosomesPerDaughter} chromosomes.',
                          key: const ValueKey('mitosis-result'),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'This simplified count model does not show chromosome shape, DNA replication timing or cell-cycle stages.',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _cellDiagram(
    BuildContext context, {
    required String label,
    required int chromosomes,
  }) => Column(
    children: [
      Container(
        width: 88,
        height: 88,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Theme.of(context).colorScheme.secondaryContainer,
          border: Border.all(color: Theme.of(context).colorScheme.primary),
        ),
        alignment: Alignment.center,
        child: Text(
          '$chromosomes',
          style: Theme.of(context).textTheme.titleLarge,
        ),
      ),
      const SizedBox(height: 4),
      Text(label),
    ],
  );
}
