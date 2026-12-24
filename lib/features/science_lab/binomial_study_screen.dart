import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'binomial_study.dart';
import 'experiment_save_action.dart';
import 'experiment_snapshot.dart';

class BinomialStudyScreen extends StatefulWidget {
  const BinomialStudyScreen({
    super.key,
    required this.initial,
    this.source,
    this.onSave,
  });
  final BinomialStudy initial;
  final String? source;
  final Future<void> Function(ExperimentSnapshot)? onSave;
  @override
  State<BinomialStudyScreen> createState() => _BinomialStudyScreenState();
}

class _BinomialStudyScreenState extends State<BinomialStudyScreen> {
  late BinomialStudy _study = widget.initial;

  void _set({int? trials, double? probability, int? lower, int? upper}) {
    final n = trials ?? _study.trials;
    final lo = math.min(lower ?? _study.lower, n);
    final hi = math.max(lo, math.min(upper ?? _study.upper, n));
    setState(
      () => _study = BinomialStudy(
        trials: n,
        probability: probability ?? _study.probability,
        lower: lo,
        upper: hi,
      ),
    );
  }

  String _number(double x) => x == 0
      ? '0'
      : x.abs() < .0001
      ? x.toStringAsExponential(4)
      : x.toStringAsFixed(5);
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final peak = _study.probabilities.reduce(math.max);
    return Scaffold(
      appBar: AppBar(title: const Text('Binomial probability')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  'Probability of successes',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const Text(
                  'Count successes in independent trials with the same success probability p. This chart calculates the theoretical distribution, not measured or random samples.',
                ),
                if (widget.source != null && widget.onSave != null)
                  ExperimentSaveAction(
                    snapshot: ExperimentSnapshot.binomial(
                      source: widget.source!,
                      study: _study,
                    ),
                    onSave: widget.onSave!,
                  ),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'P(${_study.lower} ≤ X ≤ ${_study.upper})',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        Text(
                          _number(_study.intervalProbability),
                          key: const ValueKey('binomial-result'),
                          style: Theme.of(context).textTheme.headlineMedium,
                        ),
                        Text('Expected successes: ${_number(_study.mean)}'),
                        Text('Variance: ${_number(_study.variance)}'),
                        Text(
                          'Standard deviation: ${_number(math.sqrt(_study.variance))}',
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Probability mass function',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Text(
                  'Vertical axis: P(X = k), 0 to ${_number(peak)} (rescaled to peak). Selected interval highlighted.',
                ),
                Semantics(
                  label:
                      'Probability bars from zero to ${_study.trials} successes. Selected inclusive interval ${_study.lower} to ${_study.upper}. Peak ${_number(peak)}. Open the probability table for each value.',
                  child: SizedBox(
                    height: 180,
                    child: CustomPaint(
                      key: const ValueKey('binomial-plot'),
                      painter: _ProbabilityPlot(
                        _study,
                        peak,
                        colors.primary,
                        colors.outlineVariant,
                        colors.outline,
                      ),
                    ),
                  ),
                ),
                Row(
                  children: [
                    const Expanded(child: Text('0')),
                    Expanded(
                      child: Text('Successes k', textAlign: TextAlign.center),
                    ),
                    Expanded(
                      child: Text('${_study.trials}', textAlign: TextAlign.end),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text('Trials: ${_study.trials}'),
                Slider(
                  key: const ValueKey('binomial-n'),
                  min: 1,
                  max: BinomialStudy.maxTrials.toDouble(),
                  divisions: BinomialStudy.maxTrials - 1,
                  value: _study.trials.toDouble(),
                  label: '${_study.trials}',
                  onChanged: (v) => _set(trials: v.round()),
                ),
                Text('Success probability: ${_number(_study.probability)}'),
                Slider(
                  key: const ValueKey('binomial-p'),
                  min: 0,
                  max: 1,
                  divisions: 100,
                  value: _study.probability,
                  label: _number(_study.probability),
                  onChanged: (v) => _set(probability: v),
                ),
                Text(
                  'Inclusive interval: ${_study.lower} to ${_study.upper} successes',
                ),
                RangeSlider(
                  key: const ValueKey('binomial-range'),
                  min: 0,
                  max: _study.trials.toDouble(),
                  divisions: _study.trials,
                  values: RangeValues(
                    _study.lower.toDouble(),
                    _study.upper.toDouble(),
                  ),
                  labels: RangeLabels('${_study.lower}', '${_study.upper}'),
                  onChanged: (v) =>
                      _set(lower: v.start.round(), upper: v.end.round()),
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    OutlinedButton(
                      onPressed: () => _set(lower: 0, upper: _study.trials),
                      child: const Text('All outcomes'),
                    ),
                    OutlinedButton(
                      onPressed: () => setState(() => _study = widget.initial),
                      child: const Text('Reset inputs'),
                    ),
                  ],
                ),
                ExpansionTile(
                  title: const Text('Probability table'),
                  subtitle: const Text(
                    'Every possible success count and its probability',
                  ),
                  children: [
                    for (var k = 0; k <= _study.trials; k++)
                      ListTile(
                        dense: true,
                        title: Text('k = $k'),
                        subtitle: Text(_number(_study.probabilities[k])),
                        trailing: k >= _study.lower && k <= _study.upper
                            ? const Icon(
                                Icons.check,
                                semanticLabel: 'In selected interval',
                              )
                            : null,
                      ),
                  ],
                ),
                const Text(
                  'P(X = k) = C(n,k) pᵏ (1−p)ⁿ⁻ᵏ. The inclusive interval sums these terms. Mean = np; variance = np(1−p). Assumes independent Bernoulli trials, constant p and a fixed trial count.',
                ),
                if (widget.source == null || widget.onSave == null)
                  const Text(
                    'This worksheet is temporary. Open from a notebook to save it.',
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ProbabilityPlot extends CustomPainter {
  const _ProbabilityPlot(
    this.study,
    this.peak,
    this.selected,
    this.other,
    this.axis,
  );
  final BinomialStudy study;
  final double peak;
  final Color selected, other, axis;
  @override
  void paint(Canvas canvas, Size size) {
    final plot = Rect.fromLTRB(
      5,
      5,
      math.max(5, size.width - 5),
      math.max(5, size.height - 5),
    );
    final width = plot.width / study.probabilities.length;
    final gap = math.min(2.0, width / 4);
    canvas.drawLine(plot.topLeft, plot.bottomLeft, Paint()..color = axis);
    canvas.drawLine(plot.bottomLeft, plot.bottomRight, Paint()..color = axis);
    for (var k = 0; k <= study.trials; k++) {
      final x = plot.left + width * k;
      final height = plot.height * study.probabilities[k] / peak;
      canvas.drawRect(
        Rect.fromLTRB(
          x + gap,
          plot.bottom - height,
          x + width - gap,
          plot.bottom,
        ),
        Paint()
          ..color = k >= study.lower && k <= study.upper ? selected : other,
      );
    }
  }

  @override
  bool shouldRepaint(_ProbabilityPlot old) =>
      study != old.study ||
      selected != old.selected ||
      other != old.other ||
      axis != old.axis;
}
