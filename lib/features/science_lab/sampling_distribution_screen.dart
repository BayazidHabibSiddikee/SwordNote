import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'sampling_distribution_study.dart';
import 'joint_probability_study.dart' show probabilityNumber;
import 'experiment_snapshot.dart';
import 'experiment_save_action.dart';

class SamplingDistributionScreen extends StatefulWidget {
  const SamplingDistributionScreen({
    super.key,
    required this.source,
    required this.initial,
    this.onSave,
  });
  final String source;
  final SamplingDistributionStudy initial;
  final Future<void> Function(ExperimentSnapshot)? onSave;
  @override
  State<SamplingDistributionScreen> createState() => _SamplingState();
}

class _SamplingState extends State<SamplingDistributionScreen> {
  late final _input = TextEditingController(text: widget.initial.request);
  SamplingDistributionStudy? _study;
  ExperimentSnapshot? _snapshot;
  String? _error;
  int _page = 0;
  static const pageSize = 16;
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
    _snapshot = null;
    _error = null;
    _page = 0;
    try {
      final s = SamplingDistributionStudy.parse(_input.text);
      _study = s;
      _page = s.thresholdIndex ~/ pageSize;
      if (widget.onSave != null)
        _snapshot = ExperimentSnapshot.samplingDistribution(
          source: widget.source,
          study: s,
        );
    } on FormatException catch (e) {
      _study = null;
      _error = e.message;
    }
  }

  void _changeSize(SamplingDistributionStudy s, int n) {
    try {
      _input.text = s.withView(n: n).request;
      _calculate();
    } on FormatException catch (e) {
      _error =
          "Requested sample size unavailable; previous study retained. ${e.message}";
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = _study, theme = Theme.of(context), colors = theme.colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Sampling distributions')),
      bottomNavigationBar: widget.onSave == null
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
                child: ExperimentSaveAction(
                  snapshot: _snapshot,
                  onSave: widget.onSave!,
                ),
              ),
            ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Distribution of the sample mean',
            style: theme.textTheme.titleLarge,
          ),
          const Text(
            'A specified finite population distribution. Draw n independent observations with replacement from the same probabilities. We combine equal sums exactly, not a random simulation, and do not claim normality for small samples. Counts define population proportions only in this worksheet.',
          ),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('sampling-dist-input'),
            controller: _input,
            minLines: 3,
            maxLines: 6,
            decoration: const InputDecoration(
              labelText: 'Sample mean request',
              border: OutlineInputBorder(),
            ),
            onChanged: (_) => setState(() {
              _study = null;
              _snapshot = null;
              _error = null;
            }),
          ),
          FilledButton(
            key: const ValueKey('sampling-dist-calculate'),
            onPressed: () => setState(_calculate),
            child: const Text('Compute sampling distribution'),
          ),
          if (_error != null)
            Text(_error!, style: TextStyle(color: colors.error)),
          if (s == null) const Text('Recalculate before saving.'),
          if (s != null) ...[
            Text(s.summary),
            if (s.kind == SamplingWeightKind.counts)
              Text('Original population count: ${s.total}'),
            SelectableText(
              'Population E[X] = ${s.populationMean}; Var(X) = ${s.populationVariance}',
              key: const ValueKey('sampling-dist-population'),
            ),
            Text(
              'Population support and masses',
              style: theme.textTheme.titleMedium,
            ),
            for (var i = 0; i < s.values.length; i++)
              Text('X = ${s.values[i]}: probability ${s.probabilities[i]}'),
            SelectableText(
              'Sample size n = ${s.n}',
              key: const ValueKey('sampling-dist-n'),
            ),
            Slider(
              key: const ValueKey('sampling-dist-size'),
              value: s.n.toDouble(),
              min: 1,
              max: 12,
              divisions: 11,
              label: s.n.toString(),
              onChanged: (v) => setState(() => _changeSize(s, v.round())),
            ),
            SelectableText(
              'E[X̄] = ${s.distributionMean}; Var(X̄) = ${s.distributionVariance}',
              key: const ValueKey('sampling-dist-moments'),
            ),
            Text(
              'Var(X)/n = ${s.expectedMeanVariance}; standard error ≈ ${s.standardError.toStringAsPrecision(8)}',
            ),
            const Text(
              'Every stem represents an actual attainable sample mean at its numeric position. Close means may overlap visually; the exact table is authoritative. No smooth normal curve is assumed.',
            ),
            Semantics(
              label:
                  'Sample mean probability mass function, ${s.distribution.length} attainable means, threshold ${s.threshold}.',
              child: SizedBox(
                height: 230,
                child: CustomPaint(
                  painter: _SamplingDistributionPainter(s, colors),
                ),
              ),
            ),
            Text(
              'Probability at or around a threshold',
              style: theme.textTheme.titleMedium,
            ),
            SelectableText(
              'Threshold = ${s.threshold}',
              key: const ValueKey('sampling-dist-threshold'),
            ),
            if (s.atThreshold.isZero)
              const Text(
                'This threshold is not attainable. The slider selects actual attainable means.',
              ),
            if (s.distribution.length > 1)
              Slider(
                key: const ValueKey('sampling-dist-outcome'),
                value: s.thresholdIndex.toDouble(),
                min: 0,
                max: (s.distribution.length - 1).toDouble(),
                divisions: s.distribution.length - 1,
                label: s.distribution[s.thresholdIndex].mean.toString(),
                onChanged: (v) => setState(() {
                  _input.text = s
                      .withView(threshold: s.distribution[v.round()].mean)
                      .request;
                  _calculate();
                }),
              ),
            SelectableText(
              'P(X̄ = threshold) = ${s.atThreshold}',
              key: const ValueKey('sampling-dist-mass'),
            ),
            SelectableText(
              'P(X̄ ≤ threshold) = ${s.atMost}',
              key: const ValueKey('sampling-dist-cdf'),
            ),
            SelectableText(
              'P(X̄ ≥ threshold) = ${s.atLeast}',
              key: const ValueKey('sampling-dist-tail'),
            ),
            Text('Exact probability table', style: theme.textTheme.titleMedium),
            Text(
              'Outcomes ${_page * pageSize + 1}–${math.min((_page + 1) * pageSize, s.distribution.length)} of ${s.distribution.length}',
            ),
            for (final p
                in s.distribution.skip(_page * pageSize).take(pageSize))
              ListTile(
                dense: true,
                key: ValueKey('sampling-outcome-${p.mean}'),
                title: Text('Mean ${p.mean}'),
                subtitle: Text('Mass ${p.mass}'),
                selected: p.mean == s.threshold,
                onTap: () => setState(() {
                  _input.text = s.withView(threshold: p.mean).request;
                  _calculate();
                }),
              ),
            Wrap(
              spacing: 8,
              children: [
                OutlinedButton(
                  onPressed: _page == 0 ? null : () => setState(() => _page--),
                  child: const Text('Previous outcomes'),
                ),
                OutlinedButton(
                  onPressed: (_page + 1) * pageSize >= s.distribution.length
                      ? null
                      : () => setState(() => _page++),
                  child: const Text('Next outcomes'),
                ),
              ],
            ),
            const Text(
              'The exact mean and variance identities require independent identical draws. Sampling without replacement, correlated observations, estimation from an unknown population, and confidence intervals are separate topics.',
            ),
          ],
        ],
      ),
    );
  }
}

class _SamplingDistributionPainter extends CustomPainter {
  const _SamplingDistributionPainter(this.s, this.colors);
  final SamplingDistributionStudy s;
  final ColorScheme colors;
  @override
  void paint(Canvas canvas, Size size) {
    if (size.width < 40 || size.height < 40) return;
    final points = s.distribution,
        low = points.first.mean,
        high = points.last.mean,
        span = high - low;
    final maxMass = points
        .map((p) => probabilityNumber(p.mass))
        .reduce(math.max);
    final bottom = size.height - 30,
        top = 25.0,
        left = 20.0,
        right = size.width - 20;
    double x(SamplingMeanPoint p) => span.isZero
        ? size.width / 2
        : left + probabilityNumber((p.mean - low) / span) * (right - left);
    final axis = Paint()
      ..color = colors.outline
      ..strokeWidth = 1;
    canvas.drawLine(Offset(left, bottom), Offset(right, bottom), axis);
    for (final p in points) {
      final center = x(p),
          height = maxMass == 0
              ? 0.0
              : probabilityNumber(p.mass) / maxMass * (bottom - top);
      final selected = p.mean == s.threshold,
          paint = Paint()
            ..color = (selected ? colors.tertiary : colors.primary)
            ..strokeWidth = (selected ? 3 : 1.4);
      canvas.drawLine(
        Offset(center, bottom),
        Offset(center, bottom - height),
        paint,
      );
      canvas.drawCircle(
        Offset(center, bottom - height),
        selected ? 4 : 2,
        paint,
      );
    }
    void label(String text, Offset p) {
      final t = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(color: colors.onSurface, fontSize: 11),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
        ellipsis: '…',
      )..layout(maxWidth: size.width * .48);
      t.paint(
        canvas,
        Offset(p.dx.clamp(0.0, math.max(0, size.width - t.width)), p.dy),
      );
    }

    label('Max mass ≈ ${maxMass.toStringAsPrecision(4)}', const Offset(4, 4));
    label('$low', Offset(left, bottom + 6));
    if (!span.isZero) label('$high', Offset(size.width * .52, bottom + 6));
  }

  @override
  bool shouldRepaint(covariant _SamplingDistributionPainter old) =>
      old.s != s || old.colors != colors;
}
