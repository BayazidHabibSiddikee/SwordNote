import 'package:flutter/material.dart';

import 'formula_change.dart';
import 'study_visual_frame.dart';
import 'formula_engine.dart';

String _fmt(double value) {
  if (value == 0) return '0';
  if (value.abs() < .0001 || value.abs() >= 1e7) {
    return value.toStringAsExponential(5);
  }
  return double.parse(value.toStringAsPrecision(8)).toString();
}

String _withUnit(double value, String unit) =>
    '${_fmt(value)}${unit.isEmpty ? '' : ' $unit'}';

class FormulaChangeScreen extends StatefulWidget {
  const FormulaChangeScreen({super.key, required this.analyzer});
  final FormulaChangeAnalyzer analyzer;
  @override
  State<FormulaChangeScreen> createState() => _FormulaChangeScreenState();
}

class _FormulaChangeScreenState extends State<FormulaChangeScreen> {
  FormulaChangeAnalyzer get analyzer => widget.analyzer;
  late final TextEditingController _a, _b;
  late final FormulaPlot? _plot;

  @override
  void initState() {
    super.initState();
    final span = analyzer.max - analyzer.min;
    _a = TextEditingController(text: (analyzer.min + span * .35).toString());
    _b = TextEditingController(text: (analyzer.min + span * .65).toString());
    _plot = analyzer.model.plot(
      analyzer.axis,
      analyzer.values,
      domainMin: analyzer.min,
      domainMax: analyzer.max,
      sampleCount: 161,
    );
  }

  @override
  void dispose() {
    _a.dispose();
    _b.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final model = analyzer.model;
    final variable = analyzer.variable;
    if (variable == null || !analyzer.validDomain) {
      return Scaffold(
        appBar: AppBar(title: const Text('Explore change')),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'The selected formula settings are unavailable. Return and check the inputs.',
            ),
          ),
        ),
      );
    }
    final a = double.tryParse(_a.text.trim()),
        b = double.tryParse(_b.text.trim());
    final fa = a == null ? null : analyzer.at(a);
    final fb = b == null ? null : analyzer.at(b);
    final comparison = a == null || b == null ? null : analyzer.compare(a, b);
    final rate = a == null ? null : analyzer.localRate(a);
    final plot = _plot;
    final pointA = a != null && fa != null ? (x: a, y: fa) : null;
    final pointB = b != null && fb != null ? (x: b, y: fb) : null;
    bool visible(FormulaPoint? p) =>
        p != null &&
        plot != null &&
        p.x >= plot.minX &&
        p.x <= plot.maxX &&
        p.y >= plot.minY &&
        p.y <= plot.maxY;
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Explore change')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                model.equation,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 8),
              Text(model.description),
              const SizedBox(height: 8),
              Text(
                'Vary ${variable.label} (${variable.symbol}) within '
                '${_withUnit(analyzer.min, variable.unit)} to ${_withUnit(analyzer.max, variable.unit)}. '
                'Other inputs are held fixed.',
              ),
              for (final v in model.variables.where(
                (v) => v.symbol != analyzer.axis,
              ))
                Text(
                  '${v.label}: ${_withUnit(analyzer.values[v.symbol]!, v.unit)}',
                ),
              const SizedBox(height: 8),
              const Text(
                'A and B start as example coordinates; edit either. This analysis does not change the original formula or its saved snapshot.',
              ),
              const SizedBox(height: 12),
              _input(_a, 'Point A', 'change-point-a', variable, fa != null),
              const SizedBox(height: 10),
              _input(_b, 'Point B', 'change-point-b', variable, fb != null),
              const SizedBox(height: 16),
              if (plot == null)
                const Text('No finite sampled graph in this domain.')
              else ...[
                StudyVisualFrame(
                  aspectRatio: 1.6,
                  child: Semantics(
                    label:
                        'Sampled relationship graph. Point A ${visible(pointA) ? 'visible' : 'not visible'}; point B ${visible(pointB) ? 'visible' : 'not visible'}.',
                    child: CustomPaint(
                      painter: _ChangeGraphPainter(
                        plot,
                        pointA,
                        pointB,
                        colors,
                      ),
                    ),
                  ),
                ),
                Text(
                  '${model.output}: ${_withUnit(plot.minY, model.unit)} to ${_withUnit(plot.maxY, model.unit)} · ${variable.symbol}: ${_withUnit(plot.minX, variable.unit)} to ${_withUnit(plot.maxX, variable.unit)}',
                ),
                const Text(
                  'A: circle · B: square · dashed chord: endpoint comparison only. Sampled curve gaps and clipped values are not connected.',
                ),
                if ((pointA != null && !visible(pointA)) ||
                    (pointB != null && !visible(pointB)))
                  const Text(
                    'One or both valid points are outside the plotted vertical window. Values below remain independently evaluated.',
                  ),
              ],
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Average change (secant)',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${model.output}(A) = ${fa == null ? 'Undefined or outside domain' : _withUnit(fa, model.unit)}',
                        key: const ValueKey('change-fa'),
                      ),
                      Text(
                        '${model.output}(B) = ${fb == null ? 'Undefined or outside domain' : _withUnit(fb, model.unit)}',
                        key: const ValueKey('change-fb'),
                      ),
                      if (comparison == null)
                        const Text(
                          'Choose two distinct, valid coordinates with finite change.',
                        )
                      else ...[
                        Text(
                          'Δ${analyzer.axis} = ${_withUnit(comparison.dx, variable.unit)}',
                        ),
                        Text(
                          'Δ${model.output} = ${_withUnit(comparison.dy, model.unit)}',
                        ),
                        Text(
                          'Δ${model.output}/Δ${analyzer.axis} = ${_withUnit(comparison.slope, analyzer.rateUnit)}',
                          key: const ValueKey('change-secant'),
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ],
                      const SizedBox(height: 8),
                      const Text(
                        'Endpoint average only. It does not establish continuity between A and B.',
                      ),
                    ],
                  ),
                ),
              ),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Local rate at A (estimate)',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 8),
                      if (rate == null)
                        const Text(
                          'Unavailable: the center, nearby samples or slope agreement failed the numerical checks. Domain edges, cusps and unstable rates are not reported.',
                        )
                      else ...[
                        Text(
                          '≈ ${_withUnit(double.parse(rate.estimate.toStringAsPrecision(4)), analyzer.rateUnit)}',
                          key: const ValueKey('change-local-rate'),
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        Text(
                          'Finest step: ${_withUnit(rate.step, variable.unit)}',
                        ),
                        Text(
                          'Observed disagreement: ${_withUnit(rate.disagreement, analyzer.rateUnit)}',
                        ),
                      ],
                      const SizedBox(height: 8),
                      const Text(
                        'Two-sided finite differences at four decreasing steps; compare extrapolated left/right slopes and convergence. Numerical diagnostic only, not symbolic differentiation or a guaranteed error bound.',
                      ),
                      if (analyzer.rateUnit.isEmpty)
                        const Text(
                          'Input/output units are unspecified; no physical units inferred.',
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _input(
    TextEditingController controller,
    String label,
    String key,
    FormulaVariable variable,
    bool valid,
  ) => TextField(
    controller: controller,
    key: ValueKey(key),
    keyboardType: const TextInputType.numberWithOptions(
      decimal: true,
      signed: true,
    ),
    decoration: InputDecoration(
      labelText: '$label · ${variable.symbol}',
      suffixText: variable.unit.isEmpty ? null : variable.unit,
      errorText: valid ? null : 'Enter a finite value in the domain',
    ),
    onChanged: (_) => setState(() {}),
  );
}

class _ChangeGraphPainter extends CustomPainter {
  const _ChangeGraphPainter(this.plot, this.a, this.b, this.colors);
  final FormulaPlot plot;
  final FormulaPoint? a, b;
  final ColorScheme colors;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(8, 8, size.width - 16, size.height - 16);
    if (rect.width <= 0 || rect.height <= 0) return;
    Offset map(FormulaPoint p) => Offset(
      rect.left + (p.x - plot.minX) / (plot.maxX - plot.minX) * rect.width,
      rect.bottom - (p.y - plot.minY) / (plot.maxY - plot.minY) * rect.height,
    );
    canvas.drawRect(rect, Paint()..color = colors.surfaceContainerHighest);
    canvas.save();
    canvas.clipRect(rect);
    final curve = Paint()
      ..color = colors.primary
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    for (final segment in plot.segments) {
      final path = Path();
      for (final (i, p) in segment.indexed) {
        final o = map(p);
        if (i == 0) {
          path.moveTo(o.dx, o.dy);
        } else {
          path.lineTo(o.dx, o.dy);
        }
      }
      canvas.drawPath(path, curve);
    }
    bool visible(FormulaPoint? p) =>
        p != null &&
        p.x >= plot.minX &&
        p.x <= plot.maxX &&
        p.y >= plot.minY &&
        p.y <= plot.maxY;
    if (visible(a) && visible(b)) {
      final start = map(a!), end = map(b!);
      final chord = Paint()
        ..color = colors.onSurfaceVariant
        ..strokeWidth = 1.5;
      for (var i = 0; i < 16; i += 2) {
        canvas.drawLine(
          Offset.lerp(start, end, i / 16)!,
          Offset.lerp(start, end, (i + 1) / 16)!,
          chord,
        );
      }
    }
    if (visible(a)) {
      canvas.drawCircle(map(a!), 6, Paint()..color = colors.tertiary);
    }
    if (visible(b)) {
      canvas.drawRect(
        Rect.fromCenter(center: map(b!), width: 10, height: 10),
        Paint()..color = colors.error,
      );
    }
    canvas.restore();
    canvas.drawRect(
      rect,
      Paint()
        ..color = colors.outline
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(covariant _ChangeGraphPainter old) =>
      old.plot != plot || old.a != a || old.b != b || old.colors != colors;
}
