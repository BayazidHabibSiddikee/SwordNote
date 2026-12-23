import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'vector_study.dart';
import 'vector_snapshot.dart';

class VectorStudyScreen extends StatefulWidget {
  const VectorStudyScreen({
    super.key,
    required this.initial,
    this.source,
    this.onSave,
  });
  final String? source;
  final Future<void> Function(VectorSnapshot)? onSave;
  final VectorStudy initial;
  @override
  State<VectorStudyScreen> createState() => _VectorStudyScreenState();
}

class _VectorStudyScreenState extends State<VectorStudyScreen> {
  late final List<TextEditingController> _inputs;
  bool _saving = false;
  List<double> get _original => [
    widget.initial.a.x,
    widget.initial.a.y,
    widget.initial.b.x,
    widget.initial.b.y,
  ];
  @override
  void initState() {
    super.initState();
    _inputs = _original
        .map((n) => TextEditingController(text: n.toString()))
        .toList();
  }

  @override
  void dispose() {
    for (final c in _inputs) {
      c.dispose();
    }
    super.dispose();
  }

  void _reset() {
    for (final (i, n) in _original.indexed) {
      _inputs[i].text = n.toString();
    }
    setState(() {});
  }

  VectorStudy? _model() {
    try {
      return VectorStudy.parse(
        'vectors (${_inputs[0].text}, ${_inputs[1].text}) + (${_inputs[2].text}, ${_inputs[3].text})',
      );
    } on FormatException {
      return null;
    }
  }

  Future<void> _save(VectorStudy v) async {
    if (_saving || widget.onSave == null || widget.source == null) return;
    setState(() => _saving = true);
    try {
      final snapshot = VectorSnapshot.capture(source: widget.source!, model: v);
      await widget.onSave!(snapshot);
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(
            const SnackBar(
              content: Text('Vector study saved to notebook on this device.'),
            ),
          );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(
            const SnackBar(
              content: Text('Could not save vector study. Try again.'),
            ),
          );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  static String _pair(double x, double y) =>
      '(${vectorNumber(x)}, ${vectorNumber(y)})';
  static String _angle(double? v) =>
      v == null ? 'Undefined (zero vector)' : '${vectorNumber(v)}°';

  @override
  Widget build(BuildContext context) {
    final v = _model();
    final colors = Theme.of(context).colorScheme;
    return PopScope(
      canPop: !_saving,
      child: Scaffold(
        appBar: AppBar(title: const Text('Vector study')),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text(
                    'Add and compare vectors',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const Text(
                    'Cartesian x and y components in the same units. No physical unit or force is inferred. Direction is measured counterclockwise from +x.',
                  ),
                  const SizedBox(height: 12),
                  for (final (index, label) in [
                    'A · x component',
                    'A · y component',
                    'B · x component',
                    'B · y component',
                  ].indexed) ...[
                    TextField(
                      key: ValueKey('vector-component-$index'),
                      controller: _inputs[index],
                      enabled: !_saving,
                      keyboardType: const TextInputType.numberWithOptions(
                        signed: true,
                        decimal: true,
                      ),
                      maxLength: 32,
                      decoration: InputDecoration(
                        labelText: label,
                        counterText: '',
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: 8),
                  ],
                  OutlinedButton.icon(
                    onPressed: _saving ? null : _reset,
                    icon: const Icon(Icons.restart_alt),
                    label: const Text('Reset original components'),
                  ),
                  if (widget.onSave != null && widget.source != null)
                    FilledButton.icon(
                      key: const ValueKey('save-vector-study'),
                      onPressed: v == null || _saving ? null : () => _save(v),
                      icon: const Icon(Icons.bookmark_add_outlined),
                      label: Text(
                        _saving ? 'Saving…' : 'Save vector study to notebook',
                      ),
                    ),
                  if (v == null)
                    Text(
                      'Enter four finite numeric components up to ±1000000. Nonzero values must be at least 0.000000001 in magnitude.',
                      key: const ValueKey('vector-invalid'),
                      style: TextStyle(color: colors.error),
                    )
                  else ...[
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'Vector diagram',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const Text(
                              'All arrows use one common x/y scale; the translated B arrow shows head-to-tail addition. Zero or subpixel vectors may have no visible arrow.',
                            ),
                            Text(
                              'Scale marks: ±${vectorNumber(v.diagramRange)} on both axes.',
                            ),
                            const SizedBox(height: 12),
                            Semantics(
                              label:
                                  'Vector diagram. A ${_pair(v.a.x, v.a.y)}, B ${_pair(v.b.x, v.b.y)}, resultant ${_pair(v.sumX, v.sumY)}.',
                              child: AspectRatio(
                                aspectRatio: 1,
                                child: CustomPaint(
                                  key: const ValueKey('vector-diagram'),
                                  painter: _VectorPainter(v, colors),
                                ),
                              ),
                            ),
                            Wrap(
                              spacing: 12,
                              runSpacing: 6,
                              children: [
                                _legend('A', colors.primary),
                                _legend('B', colors.tertiary),
                                _legend('A + B', colors.error),
                                const Text('Thin B: translated'),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Computed relationships',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    _value(
                      'A + B',
                      _pair(v.sumX, v.sumY),
                      'Add corresponding components',
                      'vector-sum',
                    ),
                    _value(
                      '|A|',
                      vectorNumber(v.a.magnitude),
                      '√(Aₓ² + Aᵧ²)',
                      'vector-a-magnitude',
                    ),
                    _value(
                      '|B|',
                      vectorNumber(v.b.magnitude),
                      '√(Bₓ² + Bᵧ²)',
                      'vector-b-magnitude',
                    ),
                    _value(
                      'A direction',
                      _angle(v.a.directionDegrees),
                      'atan2(Aᵧ, Aₓ)',
                      'vector-a-direction',
                    ),
                    _value(
                      'B direction',
                      _angle(v.b.directionDegrees),
                      'atan2(Bᵧ, Bₓ)',
                      'vector-b-direction',
                    ),
                    _value(
                      '|A + B|',
                      vectorNumber(v.sumMagnitude),
                      '√(Rₓ² + Rᵧ²)',
                      'vector-sum-magnitude',
                    ),
                    _value(
                      'Resultant direction',
                      _angle(v.sumDirectionDegrees),
                      'atan2(Rᵧ, Rₓ), in degrees',
                      'vector-direction',
                    ),
                    _value(
                      'Dot product A · B',
                      vectorNumber(v.dot),
                      'AₓBₓ + AᵧBᵧ',
                      'vector-dot',
                    ),
                    _value(
                      'Signed cross product z',
                      vectorNumber(v.crossZ),
                      'AₓBᵧ − AᵧBₓ',
                      'vector-cross',
                    ),
                    _value(
                      'Angle between A and B',
                      _angle(v.angleBetweenDegrees),
                      '0–180°; undefined if either is zero',
                      'vector-angle',
                    ),
                    const Text(
                      'Numerical results are rounded for display. This is a local mathematical worksheet, not a mechanical simulation.',
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _legend(String text, Color color) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(Icons.arrow_forward, size: 16, color: color),
      const SizedBox(width: 4),
      Text(text),
    ],
  );

  Widget _value(String title, String value, String explanation, String key) =>
      Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title),
              SelectableText(
                value,
                key: ValueKey(key),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              Text(explanation, style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
      );
}

class _VectorPainter extends CustomPainter {
  _VectorPainter(this.v, this.colors);
  final VectorStudy v;
  final ColorScheme colors;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = math.min(size.width, size.height) / 2 - 24;
    if (radius <= 0) return;
    final scale = radius / v.diagramRange;
    Offset point(double x, double y) => center + Offset(x * scale, -y * scale);
    final axis = Paint()
      ..color = colors.outline
      ..strokeWidth = 1;
    canvas.drawLine(
      Offset(8, center.dy),
      Offset(size.width - 8, center.dy),
      axis,
    );
    canvas.drawLine(
      Offset(center.dx, 8),
      Offset(center.dx, size.height - 8),
      axis,
    );
    void label(String text, Offset origin) {
      final tp = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(color: colors.onSurface, fontSize: 12),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, origin);
    }

    label('+x', Offset(size.width - 24, center.dy + 3));
    label('+y', Offset(center.dx + 4, 3));
    label('0', center + const Offset(4, 4));
    for (final sign in [-1, 1]) {
      final x = center.dx + sign * radius;
      final y = center.dy + sign * radius;
      canvas.drawLine(Offset(x, center.dy - 4), Offset(x, center.dy + 4), axis);
      canvas.drawLine(Offset(center.dx - 4, y), Offset(center.dx + 4, y), axis);
    }
    final a = point(v.a.x, v.a.y);
    final b = point(v.b.x, v.b.y);
    final r = point(v.sumX, v.sumY);
    void arrow(Offset from, Offset to, Color color, double width) {
      final delta = to - from;
      final length = delta.distance;
      if (length < .5) return;
      final unit = delta / length;
      final normal = Offset(-unit.dy, unit.dx);
      final head = math.min(12.0, length * .35);
      final paint = Paint()
        ..color = color
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(from, to, paint);
      canvas.drawLine(to, to - unit * head + normal * head * .45, paint);
      canvas.drawLine(to, to - unit * head - normal * head * .45, paint);
    }

    arrow(a, r, colors.tertiary.withValues(alpha: .7), 1.5);
    arrow(center, a, colors.primary, 3);
    arrow(center, b, colors.tertiary, 3);
    arrow(center, r, colors.error, 2);
  }

  @override
  bool shouldRepaint(covariant _VectorPainter oldDelegate) =>
      oldDelegate.v != v || oldDelegate.colors != colors;
}
