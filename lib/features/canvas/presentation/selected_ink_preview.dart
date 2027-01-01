import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:swordnote/features/canvas/domain/ink_region_capture.dart';

/// Read-only, high-contrast reference of the exact recognized stroke geometry.
/// The reference is drawn from memory; no image capture or service is needed.
class SelectedInkPreview extends StatelessWidget {
  const SelectedInkPreview({super.key, required this.capture});

  final InkRegionCapture capture;

  Widget _drawing(BuildContext context, double height) => Semantics(
    image: true,
    label: 'Selected handwriting reference, ${capture.strokes.length} strokes',
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border.all(color: Theme.of(context).colorScheme.outline),
        borderRadius: BorderRadius.circular(10),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: CustomPaint(
          key: const ValueKey('selected-ink-drawing'),
          size: Size(double.infinity, height),
          painter: _InkReferencePainter(
            capture,
            Theme.of(context).colorScheme.onSurface,
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          const Expanded(child: Text('Selected handwriting')),
          IconButton(
            tooltip: 'Enlarge handwriting',
            icon: const Icon(Icons.zoom_in),
            onPressed: () => showDialog<void>(
              context: context,
              builder: (dialogContext) => AlertDialog(
                insetPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 24,
                ),
                title: const Text('Selected handwriting'),
                content: SizedBox(
                  width: math.max(
                    0.0,
                    math.min(
                      480.0,
                      MediaQuery.sizeOf(dialogContext).width - 80,
                    ),
                  ),
                  child: InteractiveViewer(
                    maxScale: 5,
                    child: _drawing(dialogContext, 220),
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(dialogContext),
                    child: const Text('Close'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      _drawing(context, 96),
      const SizedBox(height: 6),
      const Text(
        'Compare the ink with your text. Changes here do not edit the note.',
      ),
      const SizedBox(height: 10),
    ],
  );
}

class _InkReferencePainter extends CustomPainter {
  const _InkReferencePainter(this.capture, this.color);

  final InkRegionCapture capture;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || capture.writingArea.isEmpty) return;
    final scale = math.min(
      (size.width - 12) / capture.writingArea.width,
      (size.height - 12) / capture.writingArea.height,
    );
    if (!scale.isFinite || scale <= 0) return;
    final offset = Offset(
      (size.width - capture.writingArea.width * scale) / 2,
      (size.height - capture.writingArea.height * scale) / 2,
    );
    Offset point(double x, double y) => offset + Offset(x * scale, y * scale);
    final brush = Paint()
      ..color = color
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    final dot = Paint()..color = color;
    for (final samples in capture.strokes) {
      if (samples.isEmpty) continue;
      final first = point(samples.first.x, samples.first.y);
      if (samples.length == 1) {
        canvas.drawCircle(first, 1.6, dot);
        continue;
      }
      final path = Path()..moveTo(first.dx, first.dy);
      for (final sample in samples.skip(1)) {
        final next = point(sample.x, sample.y);
        path.lineTo(next.dx, next.dy);
      }
      canvas.drawPath(path, brush);
    }
  }

  @override
  bool shouldRepaint(covariant _InkReferencePainter oldDelegate) =>
      oldDelegate.capture != capture || oldDelegate.color != color;
}
