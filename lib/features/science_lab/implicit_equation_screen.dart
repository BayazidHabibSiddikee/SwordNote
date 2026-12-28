import 'package:flutter/material.dart';

import 'formula_engine.dart';
import 'implicit_equation.dart';
import 'study_result_section.dart';
import 'study_visual_frame.dart';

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
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                StudyResultSection(
                  key: const ValueKey('implicit-graph-section'),
                  title: 'Relationship graph',
                  children: [
                    Text(
                      'x and y · −${_extent.toInt()} to +${_extent.toInt()}',
                    ),
                    const SizedBox(height: 8),
                    Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 440),
                        child: Semantics(
                          label:
                              'Sampled x-y relation, both axes from minus $_extent to $_extent',
                          child: StudyVisualFrame(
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
                      ),
                    ),
                    const SizedBox(height: 6),
                    if (_points.isEmpty)
                      const Text(
                        'No sampled points found in this window. This does not prove there are no solutions.',
                      )
                    else
                      Text(
                        '${_points.length} sampled points (may include repeated points).',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                StudyResultSection(
                  key: const ValueKey('implicit-equation-section'),
                  title: 'Equation',
                  children: [
                    SelectableText(
                      widget.equation.source,
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                StudyResultSection(
                  key: const ValueKey('implicit-explanation-section'),
                  title: 'What it means',
                  children: [
                    const Text(
                      'Both x and y are unknown. Each plotted point approximately satisfies the equation. One x value may have more than one y value.',
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Finite sampling can miss isolated points or narrow branches. This preview does not save a study yet.',
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                StudyResultSection(
                  key: const ValueKey('implicit-controls-section'),
                  title: 'Explore further',
                  children: [
                    const Text('Change the visible range'),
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
                    ExpansionTile(
                      title: const Text('Calculation details'),
                      children: [
                        SelectableText(
                          'Interpreted residual: ${widget.equation.residual.equation} = 0',
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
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
    final grid = Paint()
      ..color = colors.outlineVariant
      ..strokeWidth = .75;
    for (var i = 1; i < 8; i++) {
      if (i == 4) continue;
      final x = size.width * i / 8, y = size.height * i / 8;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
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
    void label(String text, Offset offset) {
      final painter = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(color: colors.onSurface, fontSize: 12),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      painter.paint(canvas, offset);
      painter.dispose();
    }

    label('x', Offset(size.width - 14, size.height / 2 + 4));
    label('y', Offset(size.width / 2 + 4, 3));
    label('0', Offset(size.width / 2 + 4, size.height / 2 + 4));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ImplicitPainter oldDelegate) =>
      points != oldDelegate.points ||
      extent != oldDelegate.extent ||
      colors != oldDelegate.colors;
}
