import 'package:flutter/material.dart';

import 'formula_engine.dart';
import 'formula_comparison.dart';
import 'study_visual_frame.dart';

String _fmt(double v) {
  if (v == 0) return '0';
  if (v.abs() < .0001 || v.abs() >= 1e7) return v.toStringAsExponential(5);
  return double.parse(v.toStringAsPrecision(8)).toString();
}

String _label(double? v, String unit) =>
    v == null ? 'Undefined' : '${_fmt(v)}${unit.isEmpty ? '' : ' $unit'}';

class FormulaComparisonScreen extends StatefulWidget {
  const FormulaComparisonScreen({
    super.key,
    required this.model,
    required this.axis,
    required this.values,
    required this.domainMin,
    required this.domainMax,
  });
  final FormulaModel model;
  final String axis;
  final Map<String, double> values;
  final double domainMin, domainMax;
  @override
  State<FormulaComparisonScreen> createState() =>
      _FormulaComparisonScreenState();
}

class _FormulaComparisonScreenState extends State<FormulaComparisonScreen> {
  late final Map<String, double> _first;
  late FormulaModel _second;
  late Map<String, double> _secondValues;
  late final TextEditingController _equation, _probe;
  final _fixed = <String, TextEditingController>{};
  final _errors = <String, String>{};
  String? _formulaError;
  bool _draft = false;
  SharedFormulaPlot? _plot;
  FormulaComparison get _comparison => FormulaComparison(
    primary: widget.model,
    secondary: _second,
    axis: widget.axis,
    firstValues: _first,
    secondValues: _secondValues,
    requestedMin: widget.domainMin,
    requestedMax: widget.domainMax,
  );

  @override
  void initState() {
    super.initState();
    _first = Map.unmodifiable(widget.values);
    _second = widget.model;
    _secondValues = Map.of(_first);
    _equation = TextEditingController(text: _second.equation);
    final current = _first[widget.axis]!;
    final initial = current
        .clamp(widget.domainMin, widget.domainMax)
        .toDouble();
    _probe = TextEditingController(text: initial.toString());
    _resetFields();
    _replot();
  }

  void _resetFields() {
    // Old fields are disposed after their widgets have detached.
    final old = _fixed.values.toList();
    _fixed.clear();
    _errors.clear();
    for (final v in _second.variables.where((v) => v.symbol != widget.axis)) {
      _fixed[v.symbol] = TextEditingController(
        text: _secondValues[v.symbol]!.toString(),
      );
    }
    if (old.isNotEmpty)
      WidgetsBinding.instance.addPostFrameCallback((_) {
        for (final c in old) {
          c.dispose();
        }
      });
  }

  void _replot() {
    _plot = _formulaError == null && !_draft && _errors.isEmpty
        ? _comparison.plot()
        : null;
  }

  void _apply() {
    final result = FormulaParser().parse(_equation.text);
    setState(() {
      _draft = false;
      if (result.model == null) {
        _formulaError = result.error ?? 'Unsupported formula.';
        _plot = null;
        return;
      }
      _second = result.model!;
      _secondValues = Map.of(_second.samples);
      _resetFields();
      _formulaError = _comparison.issue;
      _replot();
    });
  }

  void _change(FormulaVariable variable, String raw) {
    final value = double.tryParse(raw.trim());
    setState(() {
      if (value == null ||
          !value.isFinite ||
          value < variable.min ||
          value > variable.max) {
        _errors[variable.symbol] =
            'Use ${_fmt(variable.min)} to ${_fmt(variable.max)}';
      } else {
        _errors.remove(variable.symbol);
        _secondValues[variable.symbol] = value;
      }
      _replot();
    });
  }

  @override
  void dispose() {
    _equation.dispose();
    _probe.dispose();
    for (final c in _fixed.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final comparison = _comparison;
    final issue = _draft
        ? 'Apply the edited formula to compare it.'
        : _formulaError ??
              (_errors.isNotEmpty
                  ? 'Correct scenario B inputs.'
                  : comparison.issue);
    final x = double.tryParse(_probe.text.trim());
    final probe = issue == null && x != null ? comparison.probe(x) : null;
    final plot = _plot;
    final unit = widget.model.unit;
    final axis = widget.model.variables.firstWhere(
      (v) => v.symbol == widget.axis,
    );
    final colors = Theme.of(context).colorScheme;
    final a = probe?.a == null ? null : (x: probe!.x, y: probe.a!);
    final b = probe?.b == null ? null : (x: probe!.x, y: probe.b!);
    return Scaffold(
      appBar: AppBar(title: const Text('Compare curves')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const Text(
                'Compare independent scenarios on one coordinate scale. This does not change your original formula or saved snapshot.',
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Scenario A · original',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      SelectableText(widget.model.equation),
                      Text(widget.model.description),
                      for (final v in widget.model.variables.where(
                        (v) => v.symbol != widget.axis,
                      ))
                        Text('${v.label}: ${_label(_first[v.symbol], v.unit)}'),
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
                        'Scenario B · comparison',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const Text(
                        'Initially matches A. Edit held inputs, or apply a different formula sharing the same axis and units.',
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _equation,
                        key: const ValueKey('comparison-equation'),
                        decoration: const InputDecoration(
                          labelText: 'Second formula',
                        ),
                        onChanged: (_) => setState(() {
                          _draft = true;
                          _plot = null;
                        }),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton(
                        onPressed: _apply,
                        key: const ValueKey('comparison-apply'),
                        child: const Text('Apply formula B'),
                      ),
                      if (!_draft && _formulaError == null) ...[
                        SelectableText(_second.equation),
                        Text(_second.description),
                        for (final v in _second.variables.where(
                          (v) => v.symbol != widget.axis,
                        ))
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: TextField(
                              key: ValueKey('comparison-input-${v.symbol}'),
                              controller: _fixed[v.symbol],
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                    signed: true,
                                  ),
                              decoration: InputDecoration(
                                labelText: '${v.label} · B',
                                suffixText: v.unit.isEmpty ? null : v.unit,
                                errorText: _errors[v.symbol],
                              ),
                              onChanged: (raw) => _change(v, raw),
                            ),
                          ),
                      ],
                    ],
                  ),
                ),
              ),
              if (issue != null)
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(issue, key: const ValueKey('comparison-issue')),
                )
              else ...[
                Text(
                  'Shared ${axis.symbol} domain: ${_label(comparison.min, axis.unit)} to ${_label(comparison.max, axis.unit)}',
                ),
                if (comparison.min != widget.domainMin ||
                    comparison.max != widget.domainMax)
                  const Text(
                    'Comparison domain narrowed to the overlap; original range unchanged.',
                  ),
                if (unit.isEmpty)
                  const Text('Pure mathematics: physical units unspecified.'),
                const SizedBox(height: 8),
                TextField(
                  controller: _probe,
                  key: const ValueKey('comparison-probe'),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                    signed: true,
                  ),
                  decoration: InputDecoration(
                    labelText: 'Shared probe · ${axis.symbol}',
                    suffixText: axis.unit.isEmpty ? null : axis.unit,
                    errorText: probe == null
                        ? 'Choose a finite coordinate in the shared domain'
                        : null,
                  ),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 12),
                if (plot == null)
                  const Text(
                    'Neither model has a finite sampled curve in this domain.',
                  )
                else ...[
                  StudyVisualFrame(
                    aspectRatio: 1.6,
                    child: Semantics(
                      label:
                          'Shared-scale graph; A solid with circle, B dashed with square. A ${plot.a == null ? 'not plotted' : 'plotted'}; B ${plot.b == null ? 'not plotted' : 'plotted'}.',
                      child: CustomPaint(
                        painter: _PairPainter(plot, a, b, colors),
                      ),
                    ),
                  ),
                  Text(
                    'Vertical scale: ${_label(plot.minY, unit)} to ${_label(plot.maxY, unit)}',
                  ),
                  const Text(
                    'A solid / circle · B dashed / square. Both use the same scale. Gap and clipped samples are not joined.',
                  ),
                  if (plot.a == null)
                    const Text('A has no finite sampled curve.'),
                  if (plot.b == null)
                    const Text('B has no finite sampled curve.'),
                  if ((a != null && !plot.contains(a)) ||
                      (b != null && !plot.contains(b)))
                    const Text(
                      'A valid probe point is outside the visible vertical window.',
                    ),
                ],
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Evaluated at the same coordinate',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        Text(
                          'A · ${widget.model.output} = ${_label(probe?.a, unit)}',
                          key: const ValueKey('comparison-value-a'),
                        ),
                        Text(
                          'B · ${_second.output} = ${_label(probe?.b, unit)}',
                          key: const ValueKey('comparison-value-b'),
                        ),
                        Text(
                          'B − A = ${_label(probe?.difference, unit)}',
                          key: const ValueKey('comparison-difference'),
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'A numerical evaluation, not a proof of continuity or equality throughout the domain.',
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _PairPainter extends CustomPainter {
  const _PairPainter(this.plot, this.a, this.b, this.colors);
  final SharedFormulaPlot plot;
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
    void curve(FormulaPlot? data, Color color, bool dashed) {
      if (data == null) return;
      final paint = Paint()
        ..color = color
        ..strokeWidth = 2.3
        ..style = PaintingStyle.stroke;
      for (final segment in data.segments) {
        final path = Path();
        for (final (i, p) in segment.indexed) {
          final o = map(p);
          if (i == 0) {
            path.moveTo(o.dx, o.dy);
          } else {
            path.lineTo(o.dx, o.dy);
          }
        }
        if (!dashed) {
          canvas.drawPath(path, paint);
        } else {
          for (final metric in path.computeMetrics()) {
            for (var pos = 0.0; pos < metric.length; pos += 11) {
              canvas.drawPath(
                metric.extractPath(
                  pos,
                  (pos + 6).clamp(0.0, metric.length).toDouble(),
                ),
                paint,
              );
            }
          }
        }
      }
    }

    curve(plot.a, colors.primary, false);
    curve(plot.b, colors.error, true);
    if (plot.contains(a))
      canvas.drawCircle(map(a!), 6, Paint()..color = colors.primary);
    if (plot.contains(b))
      canvas.drawRect(
        Rect.fromCenter(center: map(b!), width: 10, height: 10),
        Paint()..color = colors.error,
      );
    canvas.restore();
    canvas.drawRect(
      rect,
      Paint()
        ..color = colors.outline
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(covariant _PairPainter old) =>
      old.plot != plot || old.a != a || old.b != b || old.colors != colors;
}
