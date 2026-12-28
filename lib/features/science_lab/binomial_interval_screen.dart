import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'binomial_interval_study.dart';
import 'vector_span_study.dart';
import 'joint_probability_study.dart' show probabilityNumber;
import 'experiment_snapshot.dart';
import 'experiment_save_action.dart';

class BinomialIntervalScreen extends StatefulWidget {
  const BinomialIntervalScreen({
    super.key,
    required this.source,
    required this.initial,
    this.onSave,
  });
  final String source;
  final BinomialIntervalStudy initial;
  final Future<void> Function(ExperimentSnapshot)? onSave;
  @override
  State<BinomialIntervalScreen> createState() => _IntervalState();
}

class _IntervalState extends State<BinomialIntervalScreen> {
  late final _input = TextEditingController(text: widget.initial.request);
  BinomialIntervalStudy? _study;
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
      final s = BinomialIntervalStudy.parse(_input.text);
      s.coverage;
      s.lower;
      s.upper;
      _study = s;
    } on FormatException catch (e) {
      _error = e.message;
    }
  }

  void _change(BinomialIntervalStudy s) {
    _input.text = s.request;
    _calculate();
  }

  @override
  Widget build(BuildContext context) {
    final s = _study, colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Binomial confidence intervals')),
      bottomNavigationBar: widget.onSave == null
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
                child: ExperimentSaveAction(
                  snapshot: null,
                  capture: s == null
                      ? null
                      : () => ExperimentSnapshot.binomialInterval(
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
            'Exact equal-tailed Clopper–Pearson interval for a fixed number of independent, identical Bernoulli trials. Confidence means coverage of the procedure over repeated samples, not the probability that a fixed unknown parameter lies in this observed interval.',
          ),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('binomial-interval-input'),
            controller: _input,
            minLines: 2,
            maxLines: 5,
            decoration: const InputDecoration(
              labelText: 'Binomial interval request',
              border: OutlineInputBorder(),
            ),
            onChanged: (_) => setState(() {
              _study = null;
              _error = null;
            }),
          ),
          FilledButton(
            key: const ValueKey('binomial-interval-calculate'),
            onPressed: () => setState(_calculate),
            child: const Text('Compute confidence interval'),
          ),
          if (_error != null)
            Text(_error!, style: TextStyle(color: colors.error)),
          if (s == null) const Text('Recalculate before saving.'),
          if (s != null) ...[
            Text(s.summary),
            SelectableText('Observed proportion = ${s.estimate}'),
            Slider(
              key: const ValueKey('binomial-interval-k'),
              min: 0,
              max: s.n.toDouble(),
              divisions: s.n,
              value: s.k.toDouble(),
              label: '${s.k}',
              onChanged: (v) =>
                  setState(() => _change(s.withView(k: v.round()))),
            ),
            SelectableText(
              'Confidence interval ≈ [${s.lower.approximate.toStringAsFixed(10)}, ${s.upper.approximate.toStringAsFixed(10)}]',
              key: const ValueKey('binomial-interval-result'),
            ),
            const Text(
              'Endpoint roots are enclosed by exact rational brackets, width at most 2⁻⁴⁰; decimals are approximate.',
            ),
            SelectableText('Lower bracket: ${s.lower.bracket}'),
            SelectableText('Upper bracket: ${s.upper.bracket}'),
            SelectableText('Equal-tail cutoff = ${s.tailCutoff}'),
            const Text(
              'Vary a hypothetical true success probability below. It is not estimated by the probe.',
            ),
            SelectableText('Hypothetical p = ${s.probe}'),
            Slider(
              key: const ValueKey('binomial-interval-probe'),
              min: 0,
              max: 1,
              divisions: 100,
              value: probabilityNumber(s.probe),
              label: probabilityNumber(s.probe).toStringAsFixed(3),
              onChanged: (v) => setState(
                () => _change(
                  s.withView(
                    probe: SpanFraction(
                      BigInt.from((v * 100).round()),
                      BigInt.from(100),
                    ),
                  ),
                ),
              ),
            ),
            Semantics(
              label: 'Observed confidence interval on zero to one, with hypothetical probability marker',
              child: SizedBox(
                height: 90,
                child: CustomPaint(painter: _IntervalPainter(s, colors)),
              ),
            ),
            SelectableText(
              s.includesProbe
                  ? 'Observed interval includes hypothetical p.'
                  : 'Observed interval excludes hypothetical p.',
              key: const ValueKey('binomial-interval-inclusion'),
            ),
            SelectableText(
              'P(X≤k) = ${s.lowerTailAtProbe}; P(X≥k) = ${s.upperTailAtProbe}',
            ),
            const Text(
              'Exact inclusive tail comparisons determine inclusion, even when rounded endpoints look identical.',
            ),
            Text(
              'Repeated-sampling coverage',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            SelectableText(
              'Coverage = ${s.coverage} (≈ ${probabilityNumber(s.coverage).toStringAsPrecision(8)})',
              key: const ValueKey('binomial-interval-coverage'),
            ),
            Text(
              'Nominal level = ${s.confidence}. Included outcome intervals: ${s.points.where((p) => p.includesProbe).length} / ${s.n + 1}.',
            ),
            const Text(
              'The plot shows the probability of each possible count under the hypothetical p. Filled bars are intervals that contain that same p; outlined bars are excluded. Coverage is the sum of included masses.',
            ),
            Semantics(
              label: 'Binomial count mass plot, exact coverage ${s.coverage}',
              child: SizedBox(
                height: 220,
                child: CustomPaint(painter: _CoveragePainter(s, colors)),
              ),
            ),
            for (final p in s.points)
              Text(
                'k=${p.successes}: mass ${p.mass}; ${p.includesProbe ? 'included' : 'excluded'}',
              ),
            const Text(
              'This guarantee assumes fixed n, independent Bernoulli trials and one constant probability. Dependence, adaptive stopping and unknown sampling mechanisms are not modeled.',
            ),
          ],
        ],
      ),
    );
  }
}

class _IntervalPainter extends CustomPainter {
  const _IntervalPainter(this.s, this.colors);
  final BinomialIntervalStudy s;
  final ColorScheme colors;
  @override
  void paint(Canvas c, Size z) {
    if (z.width < 50) return;
    double x(double p) => 16 + p * (z.width - 32);
    c.drawLine(
      Offset(x(0), 44),
      Offset(x(1), 44),
      Paint()..color = colors.outline,
    );
    c.drawLine(
      Offset(x(s.lower.approximate), 44),
      Offset(x(s.upper.approximate), 44),
      Paint()
        ..color = colors.primary
        ..strokeWidth = 8
        ..strokeCap = StrokeCap.round,
    );
    final px = x(probabilityNumber(s.probe));
    c.drawLine(
      Offset(px, 20),
      Offset(px, 64),
      Paint()
        ..color = colors.tertiary
        ..strokeWidth = 3,
    );
    for (final (p, label) in [(0.0, '0'), (1.0, '1')]) {
      final t = TextPainter(
        text: TextSpan(
          text: label,
          style: TextStyle(color: colors.onSurface, fontSize: 12),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      t.paint(c, Offset(x(p) - t.width / 2, 68));
    }
  }

  @override
  bool shouldRepaint(covariant _IntervalPainter old) =>
      old.s != s || old.colors != colors;
}

class _CoveragePainter extends CustomPainter {
  const _CoveragePainter(this.s, this.colors);
  final BinomialIntervalStudy s;
  final ColorScheme colors;
  @override
  void paint(Canvas c, Size z) {
    if (z.width < 50) return;
    final max = s.points.map((p) => probabilityNumber(p.mass)).reduce(math.max);
    final w = (z.width - 32) / (s.n + 1), base = z.height - 24;
    c.drawLine(
      Offset(16, base),
      Offset(z.width - 16, base),
      Paint()..color = colors.outline,
    );
    for (final p in s.points) {
      final h = probabilityNumber(p.mass) / max * (base - 20),
          left = 16 + p.successes * w;
      final r = Rect.fromLTWH(left + w * .15, base - h, w * .7, h);
      c.drawRect(
        r,
        Paint()
          ..color = (p.includesProbe ? colors.primary : colors.error)
          ..style = (p.includesProbe
              ? PaintingStyle.fill
              : PaintingStyle.stroke)
          ..strokeWidth = 1,
      );
      if (p.successes == s.k)
        c.drawCircle(
          Offset(left + w / 2, base + 7),
          3,
          Paint()..color = colors.tertiary,
        );
    }
  }

  @override
  bool shouldRepaint(covariant _CoveragePainter old) =>
      old.s != s || old.colors != colors;
}
