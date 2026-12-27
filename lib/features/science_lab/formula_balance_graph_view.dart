import 'package:flutter/material.dart';

import 'formula_balance_graph.dart';
import 'study_visual_frame.dart';
import 'formula_solve.dart';

class FormulaBalanceGraphView extends StatelessWidget {
  const FormulaBalanceGraphView({
    super.key,
    required this.graph,
    required this.probe,
  });
  final FormulaBalanceGraph graph;
  final BalancePoint? probe;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final sides = graph.problem.sides!;
    (String, String) range(double a, double b) {
      final x = a.toStringAsPrecision(7), y = b.toStringAsPrecision(7);
      return x == y ? (a.toString(), b.toString()) : (x, y);
    }

    final horizontal = range(graph.minX, graph.maxX);
    final vertical = graph.drawable
        ? range(graph.minY!, graph.maxY!)
        : ('', '');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Left (solid): ${sides.left.equation.split(' = ').last}',
          key: const ValueKey('balance-left-expression'),
          style: TextStyle(color: colors.primary),
        ),
        Text(
          'Right (dashed): ${sides.right.equation.split(' = ').last}',
          key: const ValueKey('balance-right-expression'),
          style: TextStyle(color: colors.tertiary),
        ),
        if (graph.drawable) ...[
          Text('Shared vertical scale: ${vertical.$1} to ${vertical.$2}'),
          StudyVisualFrame(
            aspectRatio: 1.45,
            child: Semantics(
              label: 'Original left and right expressions on shared axes. Solid left curve, dashed right curve, rings at evaluated verified intersections, squares at the probe.',
              child: CustomPaint(
                key: const ValueKey('balance-graph-paint'),
                painter: FormulaBalanceGraphPainter(graph, colors, probe),
              ),
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(child: Text(horizontal.$1)),
              Flexible(child: Text(horizontal.$2, textAlign: TextAlign.end)),
            ],
          ),
          Text(
            '${graph.problem.unknown} · same horizontal and vertical scales for both sides.',
          ),
        ] else
          const Text(
            'Two-sided chart unavailable at this interval. Exact numerical results remain above.',
          ),
        if (graph.solver.result.status == FormulaSolveStatus.identity)
          const Text(
            'Identity: both sides are algebraically equal. Tiny numerical differences may come from rounding; there are no isolated intersection markers.',
          )
        else
          Text(
            '${graph.drawable ? graph.intersections.length : 0} of ${graph.solver.result.solutions.length} verified intersections shown.',
            key: const ValueKey('balance-intersections-count'),
          ),
        for (final p in graph.intersections)
          SelectableText(
            '${graph.problem.unknown} ≈ ${p.x}; left = ${p.left}, right = ${p.right}',
          ),
        const Text(
          'Only the bounded numerical solver verifies roots. Rings mark actual side evaluations, not crossings guessed from pixels.',
        ),
      ],
    );
  }
}

class FormulaBalanceGraphPainter extends CustomPainter {
  const FormulaBalanceGraphPainter(this.graph, this.colors, this.probe);
  final FormulaBalanceGraph graph;
  final ColorScheme colors;
  final BalancePoint? probe;

  @override
  void paint(Canvas canvas, Size size) {
    if (!graph.drawable || size.width < 20 || size.height < 20) return;
    final rect = Rect.fromLTWH(8, 8, size.width - 16, size.height - 16);
    final low = graph.minY!, high = graph.maxY!;
    Offset map(double x, double y) => Offset(
      rect.left + (x - graph.minX) / (graph.maxX - graph.minX) * rect.width,
      rect.bottom - (y - low) / (high - low) * rect.height,
    );
    canvas.drawRect(rect, Paint()..color = colors.surfaceContainerHighest);
    final grid = Paint()
      ..color = colors.outlineVariant
      ..strokeWidth = .8;
    for (var i = 0; i <= 4; i++) {
      final x = rect.left + rect.width * i / 4;
      final y = rect.top + rect.height * i / 4;
      canvas.drawLine(Offset(x, rect.top), Offset(x, rect.bottom), grid);
      canvas.drawLine(Offset(rect.left, y), Offset(rect.right, y), grid);
    }
    final axes = Paint()
      ..color = colors.outline
      ..strokeWidth = 1.2;
    if (graph.minX <= 0 && graph.maxX >= 0)
      canvas.drawLine(map(0, low), map(0, high), axes);
    if (low <= 0 && high >= 0)
      canvas.drawLine(map(graph.minX, 0), map(graph.maxX, 0), axes);
    canvas.save();
    canvas.clipRect(rect);
    Path series(bool left) {
      final path = Path();
      for (final (i, p) in graph.points.indexed) {
        final offset = map(p.x, left ? p.left : p.right);
        if (i == 0) {
          path.moveTo(offset.dx, offset.dy);
        } else {
          path.lineTo(offset.dx, offset.dy);
        }
      }
      return path;
    }

    Paint line(Color color) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(series(true), line(colors.primary));
    final right = line(colors.tertiary);
    for (final metric in series(false).computeMetrics()) {
      for (var start = 0.0; start < metric.length; start += 10) {
        final end = (start + 6).clamp(0.0, metric.length).toDouble();
        canvas.drawPath(metric.extractPath(start, end), right);
      }
    }
    if (probe case final p?) {
      for (final y in {p.left, p.right}) {
        if (y < low || y > high) continue;
        canvas.drawRect(
          Rect.fromCenter(center: map(p.x, y), width: 14, height: 14),
          Paint()
            ..color = colors.secondary
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
      }
    }
    for (final root in graph.intersections) {
      // At approximate roots the two actual values may differ slightly.
      // Draw each value, never a fabricated common midpoint.
      for (final y in {root.left, root.right}) {
        final p = map(root.x, y);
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
  bool shouldRepaint(covariant FormulaBalanceGraphPainter oldDelegate) =>
      oldDelegate.graph != graph ||
      oldDelegate.colors != colors ||
      oldDelegate.probe != probe;
}
