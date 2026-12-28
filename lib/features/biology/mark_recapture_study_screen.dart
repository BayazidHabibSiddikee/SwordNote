import 'package:flutter/material.dart';

import 'mark_recapture_study.dart';

class MarkRecaptureStudyScreen extends StatefulWidget {
  const MarkRecaptureStudyScreen({super.key, this.initial});

  final MarkRecaptureStudy? initial;

  @override
  State<MarkRecaptureStudyScreen> createState() =>
      _MarkRecaptureStudyScreenState();
}

class _MarkRecaptureStudyScreenState extends State<MarkRecaptureStudyScreen> {
  late int _marked = widget.initial?.marked ?? 40;
  late int _caught = widget.initial?.caught ?? 50;
  late int _recaptured = widget.initial?.recaptured ?? 10;

  int get _maxRecaptured => _marked < _caught ? _marked : _caught;

  MarkRecaptureStudy get _study => MarkRecaptureStudy(
    marked: _marked,
    caught: _caught,
    recaptured: _recaptured,
  );

  void _setMarked(double value) {
    setState(() {
      _marked = value.round();
      if (_recaptured > _maxRecaptured) _recaptured = _maxRecaptured;
    });
  }

  void _setCaught(double value) {
    setState(() {
      _caught = value.round();
      if (_recaptured > _maxRecaptured) _recaptured = _maxRecaptured;
    });
  }

  Widget _countSlider({
    required String key,
    required String label,
    required int value,
    required ValueChanged<double> onChanged,
    int maximum = 1000,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text('$label: $value'),
      Slider(
        key: ValueKey(key),
        value: value.toDouble(),
        min: 5,
        max: maximum.toDouble(),
        divisions: maximum - 5,
        label: '$value',
        onChanged: onChanged,
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final study = _study;
    final estimate = study.populationEstimate;
    return Scaffold(
      appBar: AppBar(title: const Text('Mark–recapture estimate')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  'Estimate a population from two catches',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 8),
                const Text(
                  'The first catch is marked and released. A second catch estimates how common those marks are in the population.',
                ),
                const SizedBox(height: 16),
                _countSlider(
                  key: 'mark-recapture-marked',
                  label: 'Marked and released in first catch (M)',
                  value: _marked,
                  onChanged: _setMarked,
                ),
                _countSlider(
                  key: 'mark-recapture-caught',
                  label: 'Fish in the second catch (C)',
                  value: _caught,
                  onChanged: _setCaught,
                ),
                Text('Marked fish in the second catch (R): $_recaptured'),
                Slider(
                  key: const ValueKey('mark-recapture-recaptured'),
                  value: _recaptured.toDouble(),
                  min: 1,
                  max: _maxRecaptured.toDouble(),
                  divisions: _maxRecaptured - 1,
                  label: '$_recaptured',
                  onChanged: (value) =>
                      setState(() => _recaptured = value.round()),
                ),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Marked share in second catch: '
                          '${(study.markedFractionInSecondCatch * 100).toStringAsFixed(1)}%',
                        ),
                        const SizedBox(height: 8),
                        LinearProgressIndicator(
                          value: study.markedFractionInSecondCatch,
                          semanticsLabel: 'Marked share in second catch',
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'N ≈ M × C ÷ R',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        Text(
                          '$_marked × $_caught ÷ $_recaptured ≈ '
                          '${estimate.toStringAsFixed(1)} fish',
                          key: const ValueKey('mark-recapture-estimate'),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'This is a simple classroom estimate, not an exact count. It assumes a closed population, marks stay visible, marked fish mix back in, and each fish has a similar chance of capture. Small samples can be biased.',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
