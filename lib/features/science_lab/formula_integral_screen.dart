import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'formula_change.dart';
import 'formula_engine.dart';
import 'formula_integral.dart';
import 'study_visual_frame.dart';
import 'formula_snapshot.dart';
import 'integral_snapshot.dart';
import 'experiment_snapshot.dart';
import 'experiment_save_action.dart';

String _number(double value) {
  if (value == 0) return '0';
  if (value.abs() < .0001 || value.abs() >= 1e7)
    return value.toStringAsExponential(5);
  return double.parse(value.toStringAsPrecision(7)).toString();
}

class FormulaIntegralScreen extends StatefulWidget {
  const FormulaIntegralScreen({
    super.key,
    required this.relationship,
    this.source,
    this.initialStudy,
    this.onSave,
  });
  final FormulaChangeAnalyzer relationship;
  final String? source;
  final IntegralStudySnapshot? initialStudy;
  final Future<void> Function(ExperimentSnapshot)? onSave;
  @override
  State<FormulaIntegralScreen> createState() => _FormulaIntegralScreenState();
}

class _FormulaIntegralScreenState extends State<FormulaIntegralScreen> {
  late final TextEditingController _a, _b;
  late final FormulaIntegralAnalyzer _analyzer;
  late final FormulaChangeAnalyzer _relationship;
  int _subdivisions = 16;
  IntegralEstimate? _estimate;
  FormulaPlot? _plot;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialStudy;
    _relationship = initial?.relationship ?? widget.relationship;
    final r = _relationship;
    _analyzer = FormulaIntegralAnalyzer(r);
    _subdivisions = initial?.rectangles ?? 16;
    _a = TextEditingController(
      text: (initial?.start ?? (r.min + (r.max - r.min) * .25)).toString(),
    );
    _b = TextEditingController(
      text: (initial?.end ?? (r.min + (r.max - r.min) * .75)).toString(),
    );
    _calculate();
  }

  void _calculate() {
    final a = double.tryParse(_a.text.trim()),
        b = double.tryParse(_b.text.trim());
    _estimate = a == null || b == null
        ? null
        : _analyzer.estimate(a, b, rectangles: _subdivisions);
    final e = _estimate;
    _plot = e == null
        ? null
        : _relationship.model.plot(
            _relationship.axis,
            _relationship.values,
            domainMin: math.min(e.start, e.end),
            domainMax: math.max(e.start, e.end),
            sampleCount: 161,
          );
  }

  ExperimentSnapshot _capture() {
    final e = _estimate;
    if (e == null) throw const FormatException('No valid integral to save.');
    final r = _relationship;
    final formula =
        widget.initialStudy?.formula ??
        FormulaSnapshot.capture(
          source: widget.source ?? r.model.equation,
          model: r.model,
          values: r.values,
          axis: r.axis,
          domainMin: r.min,
          domainMax: r.max,
        );
    return ExperimentSnapshot.integral(
      study: IntegralStudySnapshot.capture(
        formula: formula,
        start: e.start,
        end: e.end,
        rectangles: e.rectangles.length,
      ),
    );
  }

  @override
  void dispose() {
    _a.dispose();
    _b.dispose();
    super.dispose();
  }

  String _area(double value) =>
      '${_number(value)}${_analyzer.areaUnit.isEmpty ? '' : ' ${_analyzer.areaUnit}'}';
  Widget _bound(
    TextEditingController controller,
    String label,
    String key,
    FormulaVariable v,
  ) {
    final n = double.tryParse(controller.text.trim());
    final r = _relationship;
    final valid = n != null && n.isFinite && n >= r.min && n <= r.max;
    return TextField(
      controller: controller,
      key: ValueKey(key),
      keyboardType: const TextInputType.numberWithOptions(
        decimal: true,
        signed: true,
      ),
      decoration: InputDecoration(
        labelText: '$label · ${v.symbol}',
        suffixText: v.unit.isEmpty ? null : v.unit,
        errorText: valid
            ? null
            : 'Enter a finite coordinate in the graph domain',
      ),
      onChanged: (_) => setState(_calculate),
    );
  }

  @override
  Widget build(BuildContext context) {
    final r = _relationship, model = r.model, v = r.variable;
    if (v == null || !r.validDomain)
      return Scaffold(
        appBar: AppBar(title: const Text('Explore integrals')),
        body: const Center(
          child: Text('Check the formula inputs and graph domain.'),
        ),
      );
    final e = _estimate, plot = _plot;
    return Scaffold(
      appBar: AppBar(title: const Text('Explore integrals')),
      bottomNavigationBar: widget.onSave == null
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: ExperimentSaveAction(
                  snapshot: null,
                  capture: e == null ? null : _capture,
                  onSave: widget.onSave!,
                ),
              ),
            ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  model.equation,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 8),
                Text(
                  'Integrate ${model.output} with respect to ${r.axis} between editable bounds. Other inputs are fixed.',
                ),
                Text(
                  'Graph domain: ${_number(r.min)} to ${_number(r.max)}${v.unit.isEmpty ? '' : ' ${v.unit}'}',
                ),
                for (final fixed in model.variables.where(
                  (input) => input.symbol != r.axis,
                ))
                  Text(
                    '${fixed.label}: ${_number(r.values[fixed.symbol]!)} ${fixed.unit}',
                  ),
                const SizedBox(height: 12),
                _bound(_a, 'Start A', 'integral-start', v),
                const SizedBox(height: 8),
                _bound(_b, 'End B', 'integral-end', v),
                const SizedBox(height: 12),
                Text(
                  'Midpoint rectangles',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final n in FormulaIntegralAnalyzer.subdivisions)
                      ChoiceChip(
                        key: ValueKey('integral-rectangles-$n'),
                        label: Text('$n'),
                        selected: n == _subdivisions,
                        onSelected: (_) => setState(() {
                          _subdivisions = n;
                          _calculate();
                        }),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                if (e == null)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Text(
                        'Integral unavailable. Choose distinct valid bounds. A sampled point was undefined, too large, or the numerical estimates did not agree. Discontinuities and unresolved variation are not assigned an area.',
                        key: ValueKey('integral-unavailable'),
                      ),
                    ),
                  )
                else ...[
                  if (plot != null) ...[
                    StudyVisualFrame(
                      aspectRatio: 1.6,
                      child: Semantics(
                        label:
                            'Sampled curve and ${e.rectangles.length} midpoint rectangles. Above-axis and below-axis contributions are distinguished.',
                        child: CustomPaint(
                          painter: IntegralGraphPainter(
                            plot,
                            e,
                            Theme.of(context).colorScheme,
                          ),
                        ),
                      ),
                    ),
                    Text(
                      'Horizontal: ${r.axis} · Vertical: ${model.output}. Filled rectangles represent sampled midpoint approximation; the line is a sampled graph.',
                    ),
                  ] else
                    const Text(
                      'A bounded graph could not be drawn; the numerical estimates are shown separately.',
                    ),
                  const SizedBox(height: 12),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Signed integral (numerical estimate)',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          Text(
                            '≈ ${_area(e.signed)}',
                            key: const ValueKey('integral-signed'),
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                          const Text(
                            'Contributions below zero subtract; reversing bounds reverses the sign.',
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Geometric area (numerical estimate)',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          Text(
                            '≈ ${_area(e.geometric)}',
                            key: const ValueKey('integral-geometric'),
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                          const Text(
                            'Area above and below zero is counted positively, regardless of bound order.',
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Observed grid disagreement: ${_area(e.disagreement)}',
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
                            'Your midpoint approximation',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          Text(
                            '${e.rectangles.length} rectangles · Width ${_number(e.width / e.rectangles.length)}${v.unit.isEmpty ? '' : ' ${v.unit}'}',
                          ),
                          Text(
                            'Signed ≈ ${_area(e.midpointSigned)}',
                            key: const ValueKey('integral-midpoint-signed'),
                          ),
                          Text(
                            'Geometric ≈ ${_area(e.midpointGeometric)}',
                            key: const ValueKey('integral-midpoint-geometric'),
                          ),
                          Text(
                            'Signed difference from grid estimate: ${_area((e.midpointSigned - e.signed).abs())}',
                          ),
                          const Text(
                            'Increase rectangles to investigate convergence; it is not guaranteed to improve monotonically.',
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                const Text(
                  'Composite Simpson estimates of the function and its absolute value at 128, 256, 512 and 510 subdivisions, plus a shifted 257-cell Gauss check. Agreement is a numerical check, not a proof of continuity, integrability or a rigorous error bound. No improper or symbolic integration.',
                ),
                Text(
                  _analyzer.areaUnit.isEmpty
                      ? 'Units are unspecified; no physical interpretation is inferred.'
                      : 'Units are the output × input units. No physical meaning is inferred.',
                ),
                const Text(
                  'This exploration leaves the original formula and saved notebook values unchanged.',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class IntegralGraphPainter extends CustomPainter {
  const IntegralGraphPainter(this.plot, this.estimate, this.colors);
  final FormulaPlot plot;
  final IntegralEstimate estimate;
  final ColorScheme colors;
  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Rect.fromLTWH(8, 8, size.width - 16, size.height - 16);
    if (bounds.width <= 0 || bounds.height <= 0) return;
    var minY = math.min(0.0, plot.minY), maxY = math.max(0.0, plot.maxY);
    for (final box in estimate.rectangles) {
      minY = math.min(minY, box.height);
      maxY = math.max(maxY, box.height);
    }
    final margin = math.max((maxY - minY) * .025, .000001);
    minY -= margin;
    maxY += margin;
    Offset map(double x, double y) => Offset(
      bounds.left + (x - plot.minX) / (plot.maxX - plot.minX) * bounds.width,
      bounds.bottom - (y - minY) / (maxY - minY) * bounds.height,
    );
    canvas.drawRect(bounds, Paint()..color = colors.surfaceContainerHighest);
    canvas.save();
    canvas.clipRect(bounds);
    for (final box in estimate.rectangles) {
      final color = box.height >= 0 ? colors.primary : colors.tertiary;
      final rect = Rect.fromPoints(
        map(box.left, 0),
        map(box.right, box.height),
      );
      canvas.drawRect(rect, Paint()..color = color.withValues(alpha: .22));
      canvas.drawRect(
        rect,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
    }
    canvas.drawLine(
      map(plot.minX, 0),
      map(plot.maxX, 0),
      Paint()
        ..color = colors.onSurfaceVariant
        ..strokeWidth = 1.5,
    );
    final curve = Paint()
      ..color = colors.onSurface
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    for (final segment in plot.segments) {
      final path = Path();
      for (final (i, p) in segment.indexed) {
        final point = map(p.x, p.y);
        if (i == 0) {
          path.moveTo(point.dx, point.dy);
        } else {
          path.lineTo(point.dx, point.dy);
        }
      }
      canvas.drawPath(path, curve);
    }
    canvas.restore();
    canvas.drawRect(
      bounds,
      Paint()
        ..color = colors.outline
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(covariant IntegralGraphPainter oldDelegate) =>
      oldDelegate.plot != plot ||
      oldDelegate.estimate != estimate ||
      oldDelegate.colors != colors;
}
