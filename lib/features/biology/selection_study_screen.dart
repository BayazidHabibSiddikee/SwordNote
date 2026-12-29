import 'package:flutter/material.dart';

import 'selection_study.dart';

class SelectionStudyScreen extends StatefulWidget {
  const SelectionStudyScreen({super.key, this.initial});

  final SelectionStudy? initial;

  @override
  State<SelectionStudyScreen> createState() => _SelectionStudyScreenState();
}

class _SelectionStudyScreenState extends State<SelectionStudyScreen> {
  late double _frequency = widget.initial?.startingFrequency ?? 0.2;
  late double _carrierSuccess = widget.initial?.carrierSuccess ?? 1.5;
  late double _otherSuccess = widget.initial?.otherSuccess ?? 1;
  late int _generations = widget.initial?.generations ?? 5;

  @override
  Widget build(BuildContext context) {
    final study = SelectionStudy(
      startingFrequency: _frequency,
      carrierSuccess: _carrierSuccess,
      otherSuccess: _otherSuccess,
      generations: _generations,
    );
    final colors = Theme.of(context).colorScheme;
    final values = study.frequencies;
    return Scaffold(
      appBar: AppBar(title: const Text('Natural selection practice')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  'Track an inherited variation',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 8),
                const Text(
                  'If carriers leave more offspring, the variation can become more common. Change the model inputs to explore that pattern.',
                ),
                const SizedBox(height: 16),
                _slider(
                  key: 'selection-frequency',
                  label: 'Starting frequency',
                  value: _frequency,
                  min: 0,
                  max: 1,
                  divisions: 100,
                  display: _frequency.toStringAsFixed(2),
                  onChanged: (value) => setState(() => _frequency = value),
                ),
                _slider(
                  key: 'selection-carrier-success',
                  label: 'Carrier relative reproductive success',
                  value: _carrierSuccess,
                  min: 0.5,
                  max: 2,
                  divisions: 150,
                  display: _carrierSuccess.toStringAsFixed(2),
                  onChanged: (value) =>
                      setState(() => _carrierSuccess = value),
                ),
                _slider(
                  key: 'selection-other-success',
                  label: 'Other relative reproductive success',
                  value: _otherSuccess,
                  min: 0.5,
                  max: 2,
                  divisions: 150,
                  display: _otherSuccess.toStringAsFixed(2),
                  onChanged: (value) => setState(() => _otherSuccess = value),
                ),
                _slider(
                  key: 'selection-generations',
                  label: 'Generations',
                  value: _generations.toDouble(),
                  min: 0,
                  max: 20,
                  divisions: 20,
                  display: '$_generations',
                  onChanged: (value) =>
                      setState(() => _generations = value.round()),
                ),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Variation frequency by generation',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'p(next) = p × carrier success ÷ '
                          '[p × carrier success + (1 − p) × other success]',
                        ),
                        const SizedBox(height: 8),
                        for (var generation = 0;
                            generation < values.length;
                            generation++) ...[
                          Text(
                            'Generation $generation: '
                            '${(values[generation] * 100).toStringAsFixed(1)}%',
                            key: ValueKey('selection-generation-$generation'),
                          ),
                          const SizedBox(height: 4),
                          LinearProgressIndicator(
                            value: values[generation],
                            color: colors.primary,
                            semanticsLabel:
                                'Variation frequency at generation $generation',
                          ),
                          const SizedBox(height: 8),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Deterministic one-variation model with constant reproductive success. It leaves out chance, mutation, migration, population size and changing environments; it is not a prediction for a real species.',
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
    required String display,
    required ValueChanged<double> onChanged,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text('$label: $display'),
      Slider(
        key: ValueKey(key),
        value: value,
        min: min,
        max: max,
        divisions: divisions,
        label: display,
        onChanged: onChanged,
      ),
    ],
  );
}
