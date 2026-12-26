import 'package:flutter/material.dart';

import 'formula_engine.dart';
import 'implicit_equation.dart';

class ImplicitEquationScreen extends StatefulWidget {
  const ImplicitEquationScreen({super.key, required this.equation});
  final ImplicitEquation equation;

  @override
  State<ImplicitEquationScreen> createState() => _ImplicitEquationScreenState();
}

class _ImplicitEquationScreenState extends State<ImplicitEquationScreen> {
  double _extent = 5;
  late List<FormulaPoint> _points = widget.equation.sample(extent: _extent);

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Implicit equation')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          widget.equation.source,
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const Text(
          'Both x and y are unknown. The points satisfy the equation approximately; this is not a single-valued function.',
        ),
        const SizedBox(height: 12),
        Text('Interpreted residual: ${widget.equation.residual.equation} = 0'),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          children: [
            for (final extent in [2.0, 5.0, 10.0])
              ChoiceChip(
                label: Text('±${extent.toInt()}'),
                selected: _extent == extent,
                onSelected: (_) => setState(() {
                  _extent = extent;
                  _points = widget.equation.sample(extent: extent);
                }),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Semantics(
          label:
              'Sampled x-y relation, both axes from minus $_extent to $_extent',
          child: AspectRatio(
            aspectRatio: 1,
            child: CustomPaint(
              key: const ValueKey('implicit-equation-plot'),
              painter: _ImplicitPainter(
                _points,
                _extent,
                Theme.of(context).colorScheme,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          _points.isEmpty
              ? 'No numerically verified points found in this window. This does not prove there are no solutions.'
              : '${_points.length} sampled points (may include repeated points).',
        ),
        const Text(
          'Finite sampling can miss isolated points or narrow branches. This preview does not save a study yet.',
        ),
      ],
    ),
  );
}

class _ImplicitPainter extends CustomPainter {
  const _ImplicitPainter(this.points, this.extent, this.colors);
  final List<FormulaPoint> points;
  final double extent;
  final ColorScheme colors;

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Offset.zero & size;
    canvas.save();
    canvas.clipRect(bounds);
    canvas.drawRect(bounds, Paint()..color = colors.surfaceContainerHighest);
    final axes = Paint()
      ..color = colors.onSurfaceVariant
      ..strokeWidth = 1;
    canvas.drawLine(
      Offset(0, size.height / 2),
      Offset(size.width, size.height / 2),
      axes,
    );
    canvas.drawLine(
      Offset(size.width / 2, 0),
      Offset(size.width / 2, size.height),
      axes,
    );
    final point = Paint()..color = colors.primary;
    for (final p in points) {
      canvas.drawCircle(
        Offset(
          (p.x + extent) / (2 * extent) * size.width,
          (extent - p.y) / (2 * extent) * size.height,
        ),
        1.4,
        point,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ImplicitPainter oldDelegate) =>
      points != oldDelegate.points ||
      extent != oldDelegate.extent ||
      colors != oldDelegate.colors;
}
