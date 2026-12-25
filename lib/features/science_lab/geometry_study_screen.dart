import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'experiment_snapshot.dart';
import 'experiment_save_action.dart';
import 'geometry_study.dart';
import 'bangla_numerals.dart';

class GeometryStudyScreen extends StatefulWidget {
  const GeometryStudyScreen({
    super.key,
    required this.initial,
    this.source,
    this.onSave,
  });
  final GeometryStudy initial;
  final String? source;
  final Future<void> Function(ExperimentSnapshot)? onSave;
  @override
  State<GeometryStudyScreen> createState() => _GeometryStudyScreenState();
}

class _GeometryStudyScreenState extends State<GeometryStudyScreen> {
  late GeometryKind _kind = widget.initial.kind;
  late final _a = TextEditingController(text: widget.initial.a.toString());
  late final _b = TextEditingController(
    text: (widget.initial.b ?? 4).toString(),
  );
  @override
  void dispose() {
    _a.dispose();
    _b.dispose();
    super.dispose();
  }

  double _read(TextEditingController c) {
    final text = normalizeBanglaNumerals(c.text).trim();
    if (!RegExp(r'^\d{1,4}(?:\.\d{1,6})?$').hasMatch(text))
      throw const FormatException('Enter a nonnegative decimal number.');
    return double.parse(text);
  }

  Widget _field(String key, String label, TextEditingController controller) =>
      TextField(
        key: ValueKey('geometry-$key'),
        controller: controller,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
        ),
        onChanged: (_) => setState(() {}),
      );
  String _n(double value) =>
      double.parse(value.toStringAsPrecision(7))
          .toString()
          .replaceFirst(RegExp(r'\.0$'), '');
  @override
  Widget build(BuildContext context) {
    GeometryStudy? study;
    String? error;
    try {
      study = GeometryStudy(
        kind: _kind,
        a: _read(_a),
        b:
            _kind == GeometryKind.rectangle ||
                _kind == GeometryKind.rightTriangle
            ? _read(_b)
            : null,
      );
    } on FormatException catch (e) {
      error = e.message;
    }
    final s = study;
    return Scaffold(
      appBar: AppBar(title: const Text('Plane geometry')),
      bottomNavigationBar: widget.source == null || widget.onSave == null
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: ExperimentSaveAction(
                  snapshot: null,
                  capture: s == null
                      ? null
                      : () => ExperimentSnapshot.geometry(
                          source: widget.source!,
                          study: s,
                        ),
                  onSave: widget.onSave!,
                ),
              ),
            ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  'Explore shapes and measurements',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const Text(
                  'Edit the measurements and compare the scaled diagram with the calculated properties.',
                ),
                const SizedBox(height: 12),
                InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Shape',
                    border: OutlineInputBorder(),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<GeometryKind>(
                      key: const ValueKey('geometry-kind'),
                      isExpanded: true,
                      value: _kind,
                      items: [
                        for (final k in GeometryKind.values)
                          DropdownMenuItem(value: k, child: Text(k.label)),
                      ],
                      onChanged: (value) {
                        if (value != null) setState(() => _kind = value);
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                _field('a', switch (_kind) {
                  GeometryKind.rectangle => 'Length (cm)',
                  GeometryKind.rightTriangle => 'First leg (cm)',
                  GeometryKind.circle => 'Radius (cm)',
                  GeometryKind.angle => 'Angle (degrees)',
                }, _a),
                if (_kind == GeometryKind.rectangle ||
                    _kind == GeometryKind.rightTriangle) ...[
                  const SizedBox(height: 8),
                  _field(
                    'b',
                    _kind == GeometryKind.rectangle
                        ? 'Width (cm)'
                        : 'Second leg (cm)',
                    _b,
                  ),
                ],
                const SizedBox(height: 12),
                if (s == null)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(
                        error ?? 'No valid shape.',
                        key: const ValueKey('geometry-invalid'),
                      ),
                    ),
                  )
                else ...[
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            s.kind.label,
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          if (s.kind == GeometryKind.angle)
                            Text(
                              '${_a.text.trim()}° · ${s.angleType}',
                              key: const ValueKey('geometry-angle-result'),
                            )
                          else ...[
                            Text(
                              'Area ≈ ${_n(s.area!)} cm²',
                              key: const ValueKey('geometry-area'),
                            ),
                            Text(
                              '${s.kind == GeometryKind.circle ? 'Circumference' : 'Perimeter'} ≈ ${_n(s.perimeter!)} cm',
                              key: const ValueKey('geometry-perimeter'),
                            ),
                            if (s.hypotenuse != null)
                              Text(
                                'Hypotenuse ≈ ${_n(s.hypotenuse!)} cm',
                                key: const ValueKey('geometry-hypotenuse'),
                              ),
                            if (s.kind == GeometryKind.rectangle)
                              Text(
                                'A = ${_n(s.a)} × ${_n(s.b!)}; P = 2(${_n(s.a)} + ${_n(s.b!)})',
                              ),
                            if (s.kind == GeometryKind.rightTriangle)
                              Text('c² = ${_n(s.a)}² + ${_n(s.b!)}²; A = ab/2'),
                            if (s.kind == GeometryKind.circle)
                              Text('A = π × ${_n(s.a)}²; C = 2π × ${_n(s.a)}'),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Semantics(
                    label:
                        'Scaled ${s.kind.label} diagram for the entered measurements',
                    child: SizedBox(
                      key: const ValueKey('geometry-diagram'),
                      height: 230,
                      width: double.infinity,
                      child: CustomPaint(
                        painter: _GeometryPainter(
                          s,
                          Theme.of(context).colorScheme,
                        ),
                      ),
                    ),
                  ),
                  const Text(
                    'Diagram preserves relative proportions within one shape and fits the available space. It is not a physical ruler. Numerical results are rounded for display.',
                  ),
                ],
                if (widget.source == null || widget.onSave == null)
                  const Text('Open from a notebook to save this study.'),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GeometryPainter extends CustomPainter {
  const _GeometryPainter(this.study, this.colors);
  final GeometryStudy study;
  final ColorScheme colors;
  @override
  void paint(Canvas canvas, Size size) {
    final padding = 16.0;
    final w = math.max(0.0, size.width - padding * 2),
        h = math.max(0.0, size.height - padding * 2);
    if (w <= 0 || h <= 0) return;
    final center = Offset(size.width / 2, size.height / 2);
    final fill = Paint()..color = colors.primaryContainer;
    final line = Paint()
      ..color = colors.primary
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final a = study.a, b = study.b;
    if (study.kind == GeometryKind.rectangle ||
        study.kind == GeometryKind.rightTriangle) {
      final scale = math.min(w / a, h / b!);
      final dx = a * scale, dy = b * scale;
      final rect = Rect.fromCenter(center: center, width: dx, height: dy);
      if (study.kind == GeometryKind.rectangle) {
        canvas.drawRect(rect, fill);
        canvas.drawRect(rect, line);
      } else {
        final p = Path()
          ..moveTo(rect.left, rect.bottom)
          ..lineTo(rect.right, rect.bottom)
          ..lineTo(rect.left, rect.top)
          ..close();
        canvas.drawPath(p, fill);
        canvas.drawPath(p, line);
        final mark = math.min(12.0, math.min(dx, dy) / 3);
        final r = Rect.fromLTWH(rect.left, rect.bottom - mark, mark, mark);
        canvas.drawRect(r, line);
      }
    } else if (study.kind == GeometryKind.circle) {
      final r = math.min(w, h) / 2;
      canvas.drawCircle(center, r, fill);
      canvas.drawCircle(center, r, line);
      canvas.drawLine(center, center + Offset(r, 0), line);
      canvas.drawCircle(center, 3, Paint()..color = colors.primary);
    } else {
      final r = math.min(w, h) / 2;
      final theta = study.a * math.pi / 180;
      final rect = Rect.fromCircle(center: center, radius: r * .55);
      canvas.drawArc(rect, 0, -theta, true, fill);
      canvas.drawArc(rect, 0, -theta, false, line);
      canvas.drawLine(center, center + Offset(r, 0), line);
      canvas.drawLine(
        center,
        center + Offset(r * math.cos(theta), -r * math.sin(theta)),
        line,
      );
      canvas.drawCircle(center, 3, Paint()..color = colors.primary);
    }
  }

  @override
  bool shouldRepaint(covariant _GeometryPainter old) =>
      old.study != study || old.colors != colors;
}
