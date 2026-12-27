import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'formula_engine.dart';
import 'formula_balance_graph.dart';
import 'formula_balance_graph_view.dart';
import 'written_solve_problem.dart';
import 'formula_solve.dart';
import 'formula_solve_graph.dart';
import 'formula_solve_probe.dart';
import 'study_result_section.dart';
import 'study_visual_frame.dart';

String _level(double value) => value.toStringAsPrecision(6);
(String, String) _range(double min, double max) {
  final a = _level(min), b = _level(max);
  return a == b ? (min.toString(), max.toString()) : (a, b);
}

String _unit(String unit) => unit.isEmpty ? '' : ' ($unit)';

class FormulaSolveGraphView extends StatefulWidget {
  const FormulaSolveGraphView({
    super.key,
    required this.graph,
    required this.model,
    required this.values,
    required this.variable,
    required this.output,
    required this.unit,
    required this.onToggleFit,
    required this.studySummary,
    this.balance,
  });
  final FormulaSolveGraph graph;
  final FormulaModel model;
  final Map<String, double> values;
  final FormulaVariable variable;
  final String output, unit;
  final VoidCallback onToggleFit;
  final Widget studySummary;
  final WrittenSolveProblem? balance;

  @override
  State<FormulaSolveGraphView> createState() => _FormulaSolveGraphViewState();
}

class _FormulaSolveGraphViewState extends State<FormulaSolveGraphView>
    with AutomaticKeepAliveClientMixin<FormulaSolveGraphView> {
  @override
  bool get wantKeepAlive => true;
  FormulaSolveGraph get graph => widget.graph;
  FormulaVariable get variable => widget.variable;
  String get output => widget.output;
  String get unit => widget.unit;
  late final TextEditingController _probe = TextEditingController(
    text: _midpoint.toString(),
  );
  double get _midpoint => graph.lower + (graph.upper - graph.lower) / 2;
  bool _showSides = true;
  FormulaBalanceGraph? _makeBalance() => widget.balance == null
      ? null
      : FormulaBalanceGraph.evaluate(widget.balance!, graph);
  late FormulaBalanceGraph? _balanceGraph = _makeBalance();
  @override
  void didUpdateWidget(covariant FormulaSolveGraphView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.graph != widget.graph ||
        oldWidget.balance != widget.balance) {
      _balanceGraph = _makeBalance();
    }
    if (oldWidget.variable.symbol != variable.symbol ||
        oldWidget.graph.lower != graph.lower ||
        oldWidget.graph.upper != graph.upper) {
      _probe.text = _midpoint.toString();
    }
  }

  @override
  void dispose() {
    _probe.dispose();
    super.dispose();
  }

  void _select(double x) => setState(() => _probe.text = x.toString());

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final plot = graph.plot, colors = Theme.of(context).colorScheme;
    final probe = SolveProbe.evaluate(
      graph: graph,
      model: widget.model,
      axis: variable.symbol,
      values: widget.values,
      input: _probe.text,
    );
    final balance = _balanceGraph;
    final pair = probe.x == null ? null : balance?.probe(probe.x!);
    final showSides = balance != null && _showSides;
    final horizontal = plot == null ? ('', '') : _range(plot.minX, plot.maxX);
    final vertical = plot == null ? ('', '') : _range(plot.minY, plot.maxY);
    final description = plot == null
        ? 'Graph unavailable at this interval or numerical scale. The numerical result still applies.'
        : '${graph.visibleRoots.length} of ${graph.result.solutions.length} verified roots visible. '
              '${graph.targetVisible ? 'Target line visible.' : 'Target line outside the visible range.'}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StudyResultSection(
          key: const ValueKey('solve-graph-section'),
          title: 'Graph intersections',
          children: [
            if (balance != null) ...[
              Wrap(
                spacing: 8,
                children: [
                  ChoiceChip(
                    key: const ValueKey('balance-show-sides'),
                    label: const Text('Both sides'),
                    selected: _showSides,
                    onSelected: (_) => setState(() => _showSides = true),
                  ),
                  ChoiceChip(
                    key: const ValueKey('balance-show-residual'),
                    label: const Text('Difference'),
                    selected: !_showSides,
                    onSelected: (_) => setState(() => _showSides = false),
                  ),
                ],
              ),
            ],
            if (showSides)
              FormulaBalanceGraphView(graph: balance, probe: pair)
            else ...[
              Text(
                'Horizontal: ${variable.symbol}${_unit(variable.unit)} · Vertical: $output${_unit(unit)}',
              ),
              if (plot != null) ...[
                const SizedBox(height: 8),
                Text(
                  '$output${_unit(unit)}: ${vertical.$1} to ${vertical.$2}',
                  key: const ValueKey('solve-graph-vertical-range'),
                ),
                StudyVisualFrame(
                  aspectRatio: 1.45,
                  child: Semantics(
                    label:
                        'Sampled function, dashed target reference, rings for verified numerical roots, square for a probe. $description',
                    child: CustomPaint(
                      key: const ValueKey('solve-graph-paint'),
                      painter: FormulaSolveGraphPainter(
                        graph,
                        colors,
                        probe: probe,
                      ),
                    ),
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(child: Text(horizontal.$1)),
                    Flexible(
                      child: Text(horizontal.$2, textAlign: TextAlign.end),
                    ),
                  ],
                ),
                Text(
                  '${variable.symbol}${_unit(variable.unit)} · sampled curve (solid), target (dashed), verified roots (rings), probe (square).',
                ),
                if (plot.hasGaps)
                  const Text(
                    'Curve gaps retain undefined, clipped or unresolved samples. The dashed target is a reference, not the function.',
                  ),
              ],
              Text(description, key: const ValueKey('solve-graph-description')),
              if (graph.hiddenRootCount > 0 && plot != null)
                Text(
                  '${graph.hiddenRootCount} verified root(s) outside the visible plot; use the exact values in the result.',
                  key: const ValueKey('solve-graph-hidden'),
                ),
              if (graph.canFit)
                OutlinedButton(
                  key: const ValueKey('solve-graph-fit'),
                  onPressed: widget.onToggleFit,
                  child: Text(
                    graph.fitted
                        ? 'Restore readable vertical scale'
                        : 'Fit target and verified roots',
                  ),
                ),
              if (graph.fitted)
                const Text(
                  'Only the graph scale changed. Solver interval and saved values are unchanged.',
                ),
            ],
          ],
        ),
        const SizedBox(height: 10),
        widget.studySummary,
        const SizedBox(height: 10),
        StudyResultSection(
          key: const ValueKey('solve-probe-section'),
          title: 'Explore any input',
          children: [
            Text(
              balance == null
                  ? 'The square probe is an evaluation, not a verified solution. Compare the output with the target.'
                  : 'Evaluate both original sides at the same input. Their difference is zero at a balanced equation; the probe alone does not verify a solution.',
            ),
            TextField(
              key: const ValueKey('solve-probe-input'),
              controller: _probe,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
                signed: true,
              ),
              decoration: InputDecoration(
                labelText: 'Probe ${variable.symbol}${_unit(variable.unit)}',
                errorText: probe.status == SolveProbeStatus.invalid
                    ? 'Enter a finite input within the solving interval.'
                    : null,
              ),
              onChanged: (_) => setState(() {}),
            ),
            if (probe.x != null && graph.upper - graph.lower >= 1e-6)
              Slider(
                key: const ValueKey('solve-probe-slider'),
                min: graph.lower,
                max: graph.upper,
                value: probe.x!,
                onChanged: _select,
              ),
            Wrap(
              spacing: 8,
              children: [
                OutlinedButton(
                  key: const ValueKey('solve-probe-midpoint'),
                  onPressed: () => _select(_midpoint),
                  child: const Text('Midpoint'),
                ),
                for (final (i, r) in graph.result.solutions.indexed)
                  OutlinedButton(
                    key: ValueKey('solve-probe-root-$i'),
                    onPressed: () => _select(r.value),
                    child: Text('Root ${i + 1}'),
                  ),
              ],
            ),
            if (probe.status == SolveProbeStatus.undefined)
              const Text(
                'Output undefined at this input; no difference or marker.',
                key: ValueKey('solve-probe-undefined'),
              ),
            if (pair != null) ...[
              SelectableText(
                'Left side = ${pair.left}',
                key: const ValueKey('balance-probe-left'),
              ),
              SelectableText(
                'Right side = ${pair.right}',
                key: const ValueKey('balance-probe-right'),
              ),
            ],
            if (probe.status == SolveProbeStatus.finite) ...[
              SelectableText(
                '$output = ${probe.output}${_unit(unit)}',
                key: const ValueKey('solve-probe-output'),
              ),
              SelectableText(
                probe.difference == null
                    ? 'Output − target: outside finite precision'
                    : 'Output − target = ${probe.difference}${_unit(unit)}',
                key: const ValueKey('solve-probe-difference'),
              ),
              if (probe.verifiedRoot)
                const Text(
                  'This exact input is a verified numerical root.',
                  key: ValueKey('solve-probe-verified'),
                ),
              if (!probe.verifiedRoot && probe.difference == 0)
                const Text(
                  'Rounded output equals the target here; this probe alone does not verify a root.',
                ),
              if (showSides
                  ? !balance.drawable ||
                        pair == null ||
                        pair.left < balance.minY! ||
                        pair.left > balance.maxY! ||
                        pair.right < balance.minY! ||
                        pair.right > balance.maxY!
                  : !probe.visibleIn(plot))
                const Text(
                  'Probe is outside the visible graph or the graph is unavailable.',
                  key: ValueKey('solve-probe-hidden'),
                ),
            ],
            if (graph.result.status == FormulaSolveStatus.identity &&
                !showSides)
              Text(
                balance == null
                    ? 'Identity: the curve coincides with the target only where the original formula is defined; there is no isolated root marker.'
                    : 'Exact algebra gives a zero difference throughout the interval. Tiny displayed residuals may come from rounding; there is no isolated root marker.',
              ),
            if (graph.result.status == FormulaSolveStatus.uncertain ||
                graph.result.status == FormulaSolveStatus.unsupported)
              const Text(
                'This sampled curve does not verify any solution. No markers are inferred from apparent crossings.',
              ),
          ],
        ),
      ],
    );
  }
}

/// Draw the true evaluated roots, not a crossing estimated from pixels.
class FormulaSolveGraphPainter extends CustomPainter {
  const FormulaSolveGraphPainter(this.graph, this.colors, {this.probe});
  final SolveProbe? probe;
  final FormulaSolveGraph graph;
  final ColorScheme colors;
  @override
  void paint(Canvas canvas, Size size) {
    final plot = graph.plot;
    if (plot == null || size.width < 20 || size.height < 20) return;
    final rect = Rect.fromLTWH(8, 8, size.width - 16, size.height - 16);
    Offset map(double x, double y) => Offset(
      rect.left + (x - plot.minX) / (plot.maxX - plot.minX) * rect.width,
      rect.bottom - (y - plot.minY) / (plot.maxY - plot.minY) * rect.height,
    );
    canvas.drawRect(rect, Paint()..color = colors.surfaceContainerHighest);
    final grid = Paint()
      ..color = colors.outlineVariant
      ..strokeWidth = .8;
    for (var i = 0; i <= 4; i++) {
      final x = rect.left + rect.width * i / 4,
          y = rect.top + rect.height * i / 4;
      canvas.drawLine(Offset(x, rect.top), Offset(x, rect.bottom), grid);
      canvas.drawLine(Offset(rect.left, y), Offset(rect.right, y), grid);
    }
    final axes = Paint()
      ..color = colors.outline
      ..strokeWidth = 1.2;
    if (plot.minX <= 0 && plot.maxX >= 0)
      canvas.drawLine(map(0, plot.minY), map(0, plot.maxY), axes);
    if (plot.minY <= 0 && plot.maxY >= 0)
      canvas.drawLine(map(plot.minX, 0), map(plot.maxX, 0), axes);
    canvas.save();
    canvas.clipRect(rect);
    final curve = Paint()
      ..color = colors.primary
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round;
    for (final segment in plot.segments) {
      final path = Path();
      for (final (i, p) in segment.indexed) {
        final xy = map(p.x, p.y);
        if (i == 0) {
          path.moveTo(xy.dx, xy.dy);
        } else {
          path.lineTo(xy.dx, xy.dy);
        }
      }
      canvas.drawPath(path, curve);
    }
    if (graph.targetVisible) {
      final y = map(plot.minX, graph.target).dy;
      final ref = Paint()
        ..color = colors.tertiary
        ..strokeWidth = 2;
      for (var x = rect.left; x < rect.right; x += 11) {
        canvas.drawLine(
          Offset(x, y),
          Offset(math.min(x + 6, rect.right), y),
          ref,
        );
      }
    }
    final q = probe;
    if (q != null && q.visibleIn(plot)) {
      final p = map(q.x!, q.output!);
      canvas.drawRect(
        Rect.fromCenter(center: p, width: 14, height: 14),
        Paint()
          ..color = colors.secondary
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
    for (final root in graph.visibleRoots) {
      final p = map(root.value, root.output);
      canvas.drawCircle(p, 5, Paint()..color = colors.surface);
      canvas.drawCircle(
        p,
        5,
        Paint()
          ..color = colors.onSurface
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
      canvas.drawCircle(p, 1.6, Paint()..color = colors.onSurface);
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
  bool shouldRepaint(covariant FormulaSolveGraphPainter oldDelegate) =>
      oldDelegate.graph != graph ||
      oldDelegate.colors != colors ||
      oldDelegate.probe != probe;
}
