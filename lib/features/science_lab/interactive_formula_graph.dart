import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;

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
            final minX = painter.plot.minX;
            final maxX = painter.plot.maxX;
            final step = (maxX - minX) / 100;

            void probe(Offset position) {
              if (rect.width <= 0 || !rect.contains(position)) return;
              final fraction = (position.dx - rect.left) / rect.width;
              onProbe(minX + fraction * (maxX - minX));
            }

            void nudge(int direction) {
              final current = painter.x.clamp(minX, maxX).toDouble();
              onProbe((current + direction * step).clamp(minX, maxX).toDouble());
            }

            return FocusableActionDetector(
              shortcuts: const {
                SingleActivator(LogicalKeyboardKey.arrowLeft):
                    _GraphProbeIntent(-1),
                SingleActivator(LogicalKeyboardKey.arrowRight):
                    _GraphProbeIntent(1),
              },
              actions: {
                _GraphProbeIntent: CallbackAction<_GraphProbeIntent>(
                  onInvoke: (intent) {
                    nudge(intent.direction);
                    return null;
                  },
                ),
              },
              child: Semantics(
                label: '$label. Tap or drag horizontally to explore.',
                value:
                    'x ${painter.x.toStringAsPrecision(4)}, y ${painter.result?.toStringAsPrecision(4) ?? 'undefined'}',
                hint: 'Use left and right arrow keys to move in one percent steps.',
                onIncrease: () => nudge(1),
                onDecrease: () => nudge(-1),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapUp: (details) => probe(details.localPosition),
                  onHorizontalDragUpdate: (details) =>
                      probe(details.localPosition),
                  child: CustomPaint(key: paintKey, painter: painter),
                ),
              ),
            );
          },
        ),
      );
    },
  );
}

class _GraphProbeIntent extends Intent {
  const _GraphProbeIntent(this.direction);
  final int direction;
}
