import 'package:flutter/material.dart';

import 'formula_visualization_screen.dart';

/// Touch moves the existing exact evaluation marker, never reinterprets OCR.
class InteractiveFormulaGraph extends StatelessWidget {
  const InteractiveFormulaGraph({
    super.key,
    required this.painter,
    required this.onProbe,
    required this.label,
    this.height = 200,
    this.paintKey,
  });

  final FormulaGraphPainter painter;
  final ValueChanged<double> onProbe;
  final String label;
  final double height;
  final Key? paintKey;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, parentConstraints) {
      final graphHeight = parentConstraints.hasBoundedHeight
          ? parentConstraints.maxHeight
          : height;
      return SizedBox(
        height: graphHeight,
        child: LayoutBuilder(
          builder: (context, constraints) {
        final rect = FormulaGraphPainter.plotRect(
          Size(constraints.maxWidth, constraints.maxHeight),
        );
        void probe(Offset position) {
          if (rect.width <= 0 || !rect.contains(position)) return;
          final fraction = (position.dx - rect.left) / rect.width;
          onProbe(
            painter.plot.minX +
                fraction * (painter.plot.maxX - painter.plot.minX),
          );
        }

        return Semantics(
          label: '$label. Tap or drag horizontally to explore.',
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (details) => probe(details.localPosition),
            onHorizontalDragUpdate: (details) => probe(details.localPosition),
            child: CustomPaint(key: paintKey, painter: painter),
          ),
        );
          },
        ),
      );
    },
  );
}
