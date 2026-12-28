import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'gradient_descent_study.dart';
import 'vector_span_study.dart';
import 'joint_probability_study.dart' show probabilityNumber;
import 'z_transform_study.dart' show briefExact;
import 'experiment_snapshot.dart';
import 'experiment_save_action.dart';

class GradientDescentScreen extends StatefulWidget {
  const GradientDescentScreen({
    super.key,
    required this.source,
    required this.initial,
    this.onSave,
  });
  final String source;
  final GradientDescentStudy initial;
  final Future<void> Function(ExperimentSnapshot)? onSave;
  @override
  State<GradientDescentScreen> createState() => _GradientState();
}

class _GradientState extends State<GradientDescentScreen> {
  late final _input = TextEditingController(text: widget.initial.request);
  GradientDescentStudy? _study;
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
      _study = GradientDescentStudy.parse(_input.text);
    } on FormatException catch (e) {
      _error = e.message;
    }
  }

  String exact(SpanFraction v) => v.toString();
  String vector(Iterable<SpanFraction> v) => '[${v.map(exact).join(", ")}]';
  void _change(GradientDescentStudy s) {
    _study = s;
    _input.text = s.request;
    _error = null;
  }

  void _preset(GradientDescentStudy s, SpanFraction rate) {
    try {
      _change(s.withView(rate: rate));
    } on FormatException catch (e) {
      _error =
          'Requested rate is outside the bounded lesson; previous study retained. ${e.message}';
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = _study, c = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Gradient descent lab')),
      bottomNavigationBar: widget.onSave == null
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
                child: ExperimentSaveAction(
                  snapshot: null,
                  capture: s == null
                      ? null
                      : () => ExperimentSnapshot.gradientDescent(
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
            'Minimize the separable convex quadratic L(x)=½ Σ aᵢ(xᵢ−cᵢ)². Its gradient is aᵢ(xᵢ−cᵢ). At each iteration use x′=x−α∇L(x), where α is the learning rate. No model training or floating-point optimizer is needed for these exact classroom updates.',
          ),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('gradient-descent-input'),
            controller: _input,
            minLines: 3,
            maxLines: 6,
            decoration: const InputDecoration(
              labelText: 'Gradient descent request',
              border: OutlineInputBorder(),
            ),
            onChanged: (_) => setState(() {
              _study = null;
              _error = null;
            }),
          ),
          FilledButton(
            key: const ValueKey('gradient-descent-calculate'),
            onPressed: () => setState(_calculate),
            child: const Text('Compute iterations'),
          ),
          if (_error != null) Text(_error!, style: TextStyle(color: c.error)),
          if (s == null) const Text('Recalculate before saving.'),
          if (s != null) ...[
            Text(s.summary),
            Text('Learning rate α = ${s.rate}'),
            SelectableText(
              'One minimum reachable along nonflat axes: ${vector(s.minimizer)}',
            ),
            if (s.globalRateLimit != null) ...[
              SelectableText(
                'For contraction on every positive-curvature axis: 0 < α < ${s.globalRateLimit}',
                key: const ValueKey('gradient-descent-limit'),
              ),
              Wrap(
                spacing: 8,
                children: [
                  OutlinedButton(
                    onPressed: () => setState(
                      () => _preset(
                        s,
                        s.globalRateLimit! /
                            SpanFraction(BigInt.from(4), BigInt.one),
                      ),
                    ),
                    child: const Text('Quarter limit'),
                  ),
                  OutlinedButton(
                    onPressed: () =>
                        setState(() => _preset(s, s.globalRateLimit!)),
                    child: const Text('Critical limit'),
                  ),
                  OutlinedButton(
                    onPressed: () => setState(
                      () => _preset(
                        s,
                        s.globalRateLimit! *
                            SpanFraction(BigInt.from(3), BigInt.two),
                      ),
                    ),
                    child: const Text('Beyond limit'),
                  ),
                ],
              ),
            ] else
              const Text('All axes flat; every point is a minimum.'),
            for (var i = 0; i < s.dimension; i++)
              Text(
                'Axis ${i + 1}: 1−αa = ${s.factors[i]}; ${gradientBehaviorLabel(s.behaviors[i])}',
              ),
            SelectableText(
              s.outcome,
              key: const ValueKey('gradient-descent-outcome'),
            ),
            const Text(
              'Classification follows the exact factors and initial error, not the appearance of a finite plot. A flat coordinate stays at its starting value.',
            ),
            Text(
              s.dimension == 1
                  ? 'Position versus iteration'
                  : 'Path in parameter space',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const Text(
              'Dot: selected iterate. Cross or horizontal line: reachable minimum; axes autoscale. Coordinates are approximate for the plot.',
            ),
            Semantics(
              label:
                  'Gradient descent trajectory, selected iteration ${s.selected}',
              child: SizedBox(
                height: 220,
                child: CustomPaint(painter: _GradientPainter(s, c, false)),
              ),
            ),
            Text(
              'Objective loss vs iteration',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            Semantics(
              label: 'Loss versus iteration, linear scale',
              child: SizedBox(
                height: 180,
                child: CustomPaint(painter: _GradientPainter(s, c, true)),
              ),
            ),
            SelectableText(
              'Iteration ${s.selected} of ${s.steps}',
              key: const ValueKey('gradient-descent-selected'),
            ),
            Slider(
              key: const ValueKey('gradient-descent-iteration'),
              min: 0,
              max: s.steps.toDouble(),
              divisions: s.steps,
              value: s.selected.toDouble(),
              label: '${s.selected}',
              onChanged: (v) =>
                  setState(() => _change(s.withView(selected: v.round()))),
            ),
            SelectableText(
              'x = ${vector(s.current.position)}',
              key: const ValueKey('gradient-descent-position'),
            ),
            SelectableText('∇L = ${vector(s.current.gradient)}'),
            SelectableText(
              'L = ${exact(s.current.loss)}',
              key: const ValueKey('gradient-descent-loss'),
            ),
            if (s.selected < s.steps)
              SelectableText(
                'Next x = ${vector(s.trajectory[s.selected + 1].position)}',
              ),
            Text(
              'Exact iteration table (long values abbreviated; select a row for full values)',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            for (final row in s.trajectory)
              ListTile(
                dense: true,
                selected: row.index == s.selected,
                title: Text(
                  'k=${row.index}: x=[${row.position.map((v) => briefExact(v.toString(), 60)).join(", ")}]',
                ),
                subtitle: Text('Loss ${briefExact(row.loss.toString(), 80)}'),
                onTap: () =>
                    setState(() => _change(s.withView(selected: row.index))),
              ),
            const Text(
              'This is an explicitly diagonal quadratic with a fixed step rule, not a guarantee for arbitrary nonlinear objectives, stochastic training or adaptive optimizers.',
            ),
          ],
        ],
      ),
    );
  }
}

class _GradientPainter extends CustomPainter {
  const _GradientPainter(this.s, this.colors, this.loss);
  final GradientDescentStudy s;
  final ColorScheme colors;
  final bool loss;
  @override
  void paint(Canvas c, Size z) {
    if (z.width < 60 || z.height < 60) return;
    final rows = s.trajectory;
    final x = rows
        .map(
          (r) => loss || s.dimension == 1
              ? r.index.toDouble()
              : probabilityNumber(r.position.first),
        )
        .toList();
    final y = rows
        .map(
          (r) => loss
              ? probabilityNumber(r.loss)
              : probabilityNumber(r.position.last),
        )
        .toList();
    final optX = s.dimension == 2 ? probabilityNumber(s.minimizer.first) : 0.0,
        optY = probabilityNumber(s.minimizer.last);
    final axisX = [...x, if (!loss && s.dimension == 2) optX],
        axisY = [...y, if (loss) 0.0 else optY];
    var minX = axisX.reduce(math.min),
        maxX = axisX.reduce(math.max),
        minY = axisY.reduce(math.min),
        maxY = axisY.reduce(math.max);
    if (maxX == minX) {
      minX -= 1;
      maxX += 1;
    }
    if (maxY == minY) {
      minY -= 1;
      maxY += 1;
    }
    const left = 28.0, top = 18.0;
    final right = z.width - 14, bottom = z.height - 30;
    Offset p(double a, double b) => Offset(
      left + (a - minX) / (maxX - minX) * (right - left),
      bottom - (b - minY) / (maxY - minY) * (bottom - top),
    );
    final axis = Paint()..color = colors.outline;
    c.drawLine(Offset(left, bottom), Offset(right, bottom), axis);
    c.drawLine(Offset(left, bottom), Offset(left, top), axis);
    final line = Paint()
      ..color = colors.primary
      ..strokeWidth = 2;
    for (var i = 1; i < x.length; i++)
      c.drawLine(p(x[i - 1], y[i - 1]), p(x[i], y[i]), line);
    for (var i = 0; i < x.length; i++)
      c.drawCircle(
        p(x[i], y[i]),
        i == s.selected ? 5 : 2.5,
        Paint()..color = (i == s.selected ? colors.tertiary : colors.primary),
      );
    if (!loss) {
      final mark = Paint()
        ..color = colors.secondary
        ..strokeWidth = 2;
      if (s.dimension == 2) {
        final a = p(optX, optY);
        c.drawLine(a - const Offset(5, 5), a + const Offset(5, 5), mark);
        c.drawLine(a - const Offset(5, -5), a + const Offset(5, -5), mark);
      } else {
        c.drawLine(p(minX, optY), p(maxX, optY), mark);
      }
    }
    void label(String text, Offset at) {
      final t = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(color: colors.onSurface, fontSize: 11),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
        ellipsis: '…',
      )..layout(maxWidth: z.width * .48);
      t.paint(
        c,
        Offset(at.dx.clamp(0.0, math.max(0, z.width - t.width)), at.dy),
      );
    }

    label(maxY.toStringAsPrecision(4), const Offset(1, 0));
    label(minY.toStringAsPrecision(4), Offset(1, bottom + 2));
    label(minX.toStringAsPrecision(4), Offset(left, bottom + 14));
    label(maxX.toStringAsPrecision(4), Offset(z.width * .60, bottom + 14));
  }

  @override
  bool shouldRepaint(covariant _GradientPainter old) =>
      old.s != s || old.loss != loss || old.colors != colors;
}
