import 'package:flutter/material.dart';

import 'weighted_comparison_study.dart';
import 'vector_span_study.dart';
import 'joint_probability_study.dart' show probabilityNumber;
import 'experiment_snapshot.dart';
import 'experiment_save_action.dart';

class WeightedComparisonScreen extends StatefulWidget {
  const WeightedComparisonScreen({
    super.key,
    required this.source,
    required this.initial,
    this.onSave,
  });
  final String source;
  final WeightedComparisonStudy initial;
  final Future<void> Function(ExperimentSnapshot)? onSave;
  @override
  State<WeightedComparisonScreen> createState() => _WeightedState();
}

class _WeightedState extends State<WeightedComparisonScreen> {
  late final _input = TextEditingController(text: widget.initial.request);
  WeightedComparisonStudy? _study;
  String? _error;
  @override
  void initState() {
    super.initState();
    _calculate();
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _calculate() {
    _study = null;
    _error = null;
    try {
      _study = WeightedComparisonStudy.parse(_input.text);
    } on FormatException catch (e) {
      _error = e.message;
    }
  }

  String rate(SpanFraction? v) => v == null
      ? 'undefined (no observations)'
      : '$v (≈ ${(probabilityNumber(v) * 100).toStringAsFixed(2)}%)';
  Widget bar(String label, SpanFraction? v, Color color) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text('$label: ${rate(v)}'),
      if (v != null)
        LinearProgressIndicator(
          value: probabilityNumber(v),
          color: color,
          minHeight: 10,
        ),
      if (v == null) const Text('No measured rate; not treated as 0%.'),
      const SizedBox(height: 6),
    ],
  );
  @override
  Widget build(BuildContext context) {
    final s = _study, c = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Weighted model comparison')),
      bottomNavigationBar: widget.onSave == null
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
                child: ExperimentSaveAction(
                  snapshot: null,
                  capture: s == null
                      ? null
                      : () => ExperimentSnapshot.weightedComparison(
                          source: widget.source,
                          study: s,
                        ),
                  onSave: widget.onSave!,
                ),
              ),
            ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Compare fictional models A and B using correct/total counts by the same group definition. The pooled score uses each model’s own observed group mix. The standardized score applies one shared hypothetical mix. This is descriptive arithmetic, not evidence of causality or real model accuracy.',
          ),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('weighted-comparison-input'),
            controller: _input,
            minLines: 3,
            maxLines: 6,
            decoration: const InputDecoration(
              labelText: 'Model comparison request',
              border: OutlineInputBorder(),
            ),
            onChanged: (_) => setState(() {
              _study = null;
              _error = null;
            }),
          ),
          FilledButton(
            key: const ValueKey('weighted-comparison-calculate'),
            onPressed: () => setState(_calculate),
            child: const Text('Compare model scores'),
          ),
          if (_error != null) Text(_error!, style: TextStyle(color: c.error)),
          if (s == null) const Text('Recalculate before saving.'),
          if (s != null) ...[
            Text(s.summary),
            Text(
              'Pooled observations',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            SelectableText(
              'A: ${s.pooledA} · B: ${s.pooledB}',
              key: const ValueKey('weighted-comparison-counts'),
            ),
            bar('A pooled', s.pooledA.rate, c.primary),
            bar('B pooled', s.pooledB.rate, c.tertiary),
            SelectableText(
              'Pooled: ${scoreOrderLabel(s.pooledOrder)}',
              key: const ValueKey('weighted-comparison-pooled'),
            ),
            if (s.reversal)
              const Text(
                'Strict Simpson reversal: one model scores higher in every group but lower overall.',
                key: ValueKey('weighted-comparison-reversal'),
              ),
            Text(
              'Group-level scores and each model’s observed mix',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            for (var i = 0; i < s.groups.length; i++) ...[
              const Divider(),
              Text(s.groups[i], style: Theme.of(context).textTheme.titleMedium),
              Text(
                'A count ${s.a[i]}; B count ${s.b[i]}; ${scoreOrderLabel(s.groupOrders[i])}',
              ),
              bar('A subgroup', s.a[i].rate, c.primary),
              bar('B subgroup', s.b[i].rate, c.tertiary),
              Text(
                'Observed mix: A ${s.pooledA.total == 0 ? 'undefined' : SpanFraction(BigInt.from(s.a[i].total), BigInt.from(s.pooledA.total))}; B ${s.pooledB.total == 0 ? 'undefined' : SpanFraction(BigInt.from(s.b[i].total), BigInt.from(s.pooledB.total))}',
              ),
              Text('Shared weight: ${s.weights[i]}'),
            ],
            Text(
              'Standardized to the same mix',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const Text(
              'Shared weights sum to exactly one. For each model sum weight × group rate. A positive-weight missing group makes its standardized rate undefined; zero-weight missing groups are omitted.',
            ),
            if (s.groups.length == 2) ...[
              Text('Shared weight on ${s.groups.first}: ${s.weights.first}'),
              Slider(
                key: const ValueKey('weighted-comparison-mix'),
                value: probabilityNumber(s.weights.first),
                min: 0,
                max: 1,
                divisions: 100,
                label: probabilityNumber(s.weights.first).toStringAsFixed(2),
                onChanged: (v) => setState(() {
                  final w = SpanFraction(
                    BigInt.from((v * 100).round()),
                    BigInt.from(100),
                  );
                  final t = s.withWeights([w, SpanFraction.one - w]);
                  _input.text = t.request;
                  _calculate();
                }),
              ),
            ],
            bar('A standardized', s.standardizedA, c.primary),
            bar('B standardized', s.standardizedB, c.tertiary),
            SelectableText(
              'Standardized: ${scoreOrderLabel(s.standardizedOrder)}',
              key: const ValueKey('weighted-comparison-standardized'),
            ),
            SelectableText(
              'A standardized exact: ${s.standardizedA ?? "undefined"}; B standardized exact: ${s.standardizedB ?? "undefined"}',
              key: const ValueKey('weighted-comparison-exact'),
            ),
            const Text(
              'Standardization uses chosen weights; it cannot repair biased samples, prove statistical significance, or infer how a model performs on unseen data.',
            ),
          ],
        ],
      ),
    );
  }
}
