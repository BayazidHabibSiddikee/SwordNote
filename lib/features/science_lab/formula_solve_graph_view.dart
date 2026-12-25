import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'formula_engine.dart';
import 'formula_solve.dart';
import 'formula_solve_graph.dart';

String _level(double value) => value.toStringAsPrecision(6);
(String, String) _range(double min, double max) {
  final a = _level(min), b = _level(max);
  return a == b ? (min.toString(), max.toString()) : (a, b);
}

String _unit(String unit) => unit.isEmpty ? '' : ' ($unit)';

class FormulaSolveGraphView extends StatelessWidget {
  const FormulaSolveGraphView({
    super.key,
    required this.graph,
    required this.variable,
    required this.output,
    required this.unit,
    required this.onToggleFit,
  });
  final FormulaSolveGraph graph;
  final FormulaVariable variable;
  final String output, unit;
  final VoidCallback onToggleFit;

  @override
  Widget build(BuildContext context) {
    final plot = graph.plot, colors = Theme.of(context).colorScheme;
    final horizontal = plot == null ? ('', '') : _range(plot.minX, plot.maxX);
    final vertical = plot == null ? ('', '') : _range(plot.minY, plot.maxY);
    final description = plot == null
        ? 'Graph unavailable at this interval or numerical scale. The numerical result above still applies.'
        : '${graph.visibleRoots.length} of ${graph.result.solutions.length} verified roots visible. '
              '${graph.targetVisible ? 'Target line visible.' : 'Target line outside the visible range.'}';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Graph intersections',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            Text(
              'Horizontal: ${variable.symbol}${_unit(variable.unit)} · Vertical: $output${_unit(unit)}',
            ),
            if (plot != null) ...[
              const SizedBox(height: 8),
              Text(
                '$output${_unit(unit)}: ${vertical.$1} to ${vertical.$2}',
                key: const ValueKey('solve-graph-vertical-range'),
              ),
              AspectRatio(
                aspectRatio: 1.45,
                child: Semantics(
                  label:
                      'Sampled function, dashed target reference, circles for verified numerical roots. $description',
                  child: CustomPaint(
                    key: const ValueKey('solve-graph-paint'),
                    painter: FormulaSolveGraphPainter(graph, colors),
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
                '${variable.symbol}${_unit(variable.unit)} · sampled curve (solid), target (dashed), verified roots (rings).',
              ),
              if (plot.hasGaps)
                const Text(
                  'Curve gaps retain undefined, clipped or unresolved samples. The dashed target is a reference, not the function.',
                ),
            ],
            Text(description, key: const ValueKey('solve-graph-description')),
            if (graph.hiddenRootCount > 0 && plot != null)
              Text(
                '${graph.hiddenRootCount} verified root(s) outside the visible plot; use the exact values above.',
                key: const ValueKey('solve-graph-hidden'),
              ),
            if (graph.canFit)
              OutlinedButton(
                key: const ValueKey('solve-graph-fit'),
                onPressed: onToggleFit,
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
            if (graph.result.status == FormulaSolveStatus.identity)
              const Text(
                'Identity: the curve coincides with the target only where the original formula is defined; there is no isolated root marker.',
              ),
            if (graph.result.status == FormulaSolveStatus.uncertain ||
                graph.result.status == FormulaSolveStatus.unsupported)
              const Text(
                'This sampled curve does not verify any solution. No markers are inferred from apparent crossings.',
              ),
          ],
        ),
      ),
    );
  }
}

/// Draw the true evaluated roots, not a crossing estimated from pixels.
class FormulaSolveGraphPainter extends CustomPainter {
  const FormulaSolveGraphPainter(this.graph, this.colors);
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
      oldDelegate.graph != graph || oldDelegate.colors != colors;
}
