import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'vector_study.dart';
import 'vector_snapshot.dart';
import 'experiment_snapshot.dart';
import 'vector_span_study.dart';
import 'vector_span_screen.dart';
import 'study_visual_frame.dart';

class VectorStudyScreen extends StatefulWidget {
  const VectorStudyScreen({
    super.key,
    required this.initial,
    this.source,
    this.onSave,
    this.onSaveSpan,
  });
  final String? source;
  final Future<void> Function(VectorSnapshot)? onSave;
  final Future<void> Function(ExperimentSnapshot)? onSaveSpan;
  final VectorStudy initial;
  @override
  State<VectorStudyScreen> createState() => _VectorStudyScreenState();
}

class _VectorStudyScreenState extends State<VectorStudyScreen> {
  late final List<TextEditingController> _inputs;
  late final TextEditingController _scalar;
  final _axisX = TextEditingController(text: '1'),
      _axisY = TextEditingController(text: '2');
  final _probe = TextEditingController(text: '1');
  late VectorOperation _operation = widget.initial.operation;
  late bool _isometric = widget.initial.dimensions == 3;
  bool _saving = false;
  bool get _arrayMode => widget.initial.dimensions > 3;
  List<String> get _original => _arrayMode
      ? [widget.initial.a.values.join(', '), widget.initial.b.values.join(', ')]
      : [
          ...widget.initial.a.values,
          ...widget.initial.b.values,
        ].map((v) => v.toString()).toList();
  @override
  void initState() {
    super.initState();
    _inputs = _original.map((s) => TextEditingController(text: s)).toList();
    _scalar = TextEditingController(text: widget.initial.scalar.toString());
  }

  @override
  void dispose() {
    for (final c in [..._inputs, _scalar, _axisX, _axisY, _probe]) c.dispose();
    super.dispose();
  }

  void _reset() {
    for (final (i, s) in _original.indexed) _inputs[i].text = s;
    _scalar.text = widget.initial.scalar.toString();
    _axisX.text = '1';
    _axisY.text = '2';
    _probe.text = '1';
    setState(() {
      _operation = widget.initial.operation;
      _isometric = widget.initial.dimensions == 3;
    });
  }

  VectorStudy? _model() {
    try {
      final List<double> a, b;
      if (_arrayMode) {
        a = VectorStudy.parseComponents(_inputs[0].text);
        b = VectorStudy.parseComponents(_inputs[1].text);
      } else {
        final n = widget.initial.dimensions;
        a = _inputs
            .take(n)
            .map((c) => VectorStudy.parseComponent(c.text))
            .toList();
        b = _inputs
            .skip(n)
            .map((c) => VectorStudy.parseComponent(c.text))
            .toList();
      }
      return VectorStudy(
        StudyVector.components(a),
        StudyVector.components(b),
        scalar: VectorStudy.parseComponent(_scalar.text),
        operation: _operation,
      );
    } on FormatException {
      return null;
    }
  }

  Future<void> _save(VectorStudy v) async {
    if (_saving || widget.onSave == null || widget.source == null) return;
    setState(() => _saving = true);
    try {
      await widget.onSave!(
        VectorSnapshot.capture(source: widget.source!, model: v),
      );
      if (mounted)
        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(
            const SnackBar(
              content: Text('Vector study saved to notebook on this device.'),
            ),
          );
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(
            const SnackBar(
              content: Text('Could not save vector study. Try again.'),
            ),
          );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  static String _angle(double? x) =>
      x == null ? 'Undefined (zero vector)' : '${vectorNumber(x)}°';
  static String _numeric(double? x) =>
      x == null ? 'Undefined' : vectorNumber(x);

  @override
  Widget build(BuildContext context) {
    final v = _model();
    final colors = Theme.of(context).colorScheme;
    final dimensions = v?.dimensions ?? widget.initial.dimensions;
    final x = dimensions == 2 ? 1 : int.tryParse(_axisX.text);
    final y = dimensions == 2 ? 2 : int.tryParse(_axisY.text);
    final axesOk =
        x != null &&
        y != null &&
        x != y &&
        x >= 1 &&
        y >= 1 &&
        x <= dimensions &&
        y <= dimensions;
    final iso = dimensions == 3 && _isometric;
    final index = int.tryParse(_probe.text);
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
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                children: [
                  Text(
                    '${dimensions}D vector relationships',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const Text(
                    'Equal-length Cartesian components. No physical units are inferred; all results are calculated locally. For ML, components can represent features or weights.',
                  ),
                  const SizedBox(height: 12),
                  if (_arrayMode) ...[
                    for (final (i, label) in [
                      'A · comma-separated components',
                      'B · comma-separated components',
                    ].indexed)
                      TextField(
                        key: ValueKey('vector-array-$i'),
                        controller: _inputs[i],
                        enabled: !_saving,
                        minLines: 3,
                        maxLines: 6,
                        maxLength: VectorStudy.maxSourceLength,
                        maxLengthEnforcement: MaxLengthEnforcement.none,
                        decoration: InputDecoration(labelText: label),
                        onChanged: (_) => setState(() {}),
                      ),
                    const Text(
                      'Enter 2–512 equal-length coordinates per vector. Full arrays are editable and retained; displayed result previews are abbreviated.',
                    ),
                  ] else
                    for (final (i, label) in [
                      for (final name in ['A', 'B'])
                        for (final axis in [
                          'x',
                          'y',
                          if (widget.initial.dimensions == 3) 'z',
                        ])
                          '$name · $axis component',
                    ].indexed) ...[
                      TextField(
                        key: ValueKey('vector-component-$i'),
                        controller: _inputs[i],
                        enabled: !_saving,
                        maxLength: 32,
                        maxLengthEnforcement: MaxLengthEnforcement.none,
                        keyboardType: TextInputType.text,
                        decoration: InputDecoration(
                          labelText: label,
                          counterText: '',
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                      const SizedBox(height: 8),
                    ],
                  TextField(
                    key: const ValueKey('vector-scalar'),
                    controller: _scalar,
                    enabled: !_saving,
                    maxLength: 32,
                    maxLengthEnforcement: MaxLengthEnforcement.none,
                    decoration: const InputDecoration(
                      labelText: 'Scalar k (for kA or A + kB)',
                      counterText: '',
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<VectorOperation>(
                    key: const ValueKey('vector-operation'),
                    initialValue: _operation,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Visualize an operation',
                    ),
                    items: [
                      for (final op in VectorOperation.values)
                        if (op != VectorOperation.cross ||
                            dimensions <= 3 ||
                            _operation == op)
                          DropdownMenuItem(value: op, child: Text(op.label)),
                    ],
                    onChanged: _saving
                        ? null
                        : (op) {
                            if (op != null) setState(() => _operation = op);
                          },
                  ),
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
                  if (v != null)
                    OutlinedButton.icon(
                      key: const ValueKey('open-vector-span'),
                      onPressed: _saving
                          ? null
                          : () {
                              final span = VectorSpanStudy.fromPair(v);
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => VectorSpanScreen(
                                    source: span.request,
                                    initial: span,
                                    onSave: widget.onSaveSpan,
                                  ),
                                ),
                              );
                            },
                      icon: const Icon(Icons.school_outlined),
                      label: const Text(
                        'Explore span and basis from these vectors',
                      ),
                    ),
                  if (v == null)
                    Text(
                      'Enter equal-length, finite bounded numeric components (2–512). Cross product is supported only in 2D or 3D.',
                      key: const ValueKey('vector-invalid'),
                      style: TextStyle(color: colors.error),
                    )
                  else ...[
                    if (dimensions == 3)
                      SwitchListTile(
                        key: const ValueKey('vector-isometric'),
                        title: const Text('Isometric view'),
                        value: iso,
                        onChanged: (b) => setState(() => _isometric = b),
                      ),
                    if (dimensions > 2 && !iso) ...[
                      const Text(
                        'Choose two coordinate indices to project the full vectors. This projection does not preserve all distances or angles.',
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              key: const ValueKey('vector-axis-x'),
                              controller: _axisX,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Horizontal index',
                              ),
                              onChanged: (_) => setState(() {}),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextField(
                              key: const ValueKey('vector-axis-y'),
                              controller: _axisY,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Vertical index',
                              ),
                              onChanged: (_) => setState(() {}),
                            ),
                          ),
                        ],
                      ),
                    ],
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              iso
                                  ? 'Isometric vector view'
                                  : 'Coordinate projection',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            Text(
                              dimensions == 2
                                  ? 'All arrows share a Cartesian scale; translated arrows show addition/subtraction.'
                                  : iso
                                  ? 'Orthographic isometric projection of 3D coordinates. Actual magnitudes and angles are calculated in 3D.'
                                  : 'Only the selected coordinates are displayed. Numerical calculations use all $dimensions dimensions.',
                            ),
                            if (v.operation == VectorOperation.line)
                              const Text(
                                'The segment from A to A + kB is shown; the full affine line is unbounded when B is nonzero.',
                              ),
                            if (v.operation == VectorOperation.cross)
                              const Text(
                                'Cross direction is scaled for visibility, not its magnitude. A planar cross is perpendicular to the screen.',
                              ),
                            if (dimensions == 2 &&
                                v.operation == VectorOperation.add)
                              Text(
                                'Scale marks: ±${vectorNumber(v.diagramRange)} on both axes.',
                              ),
                            const SizedBox(height: 12),
                            if (axesOk || iso)
                              Semantics(
                                label:
                                    'Vector diagram; A ${vectorText(v.a.values)}, B ${vectorText(v.b.values)}. Selected ${v.operation.label}.',
                                child: StudyVisualFrame(
                                  aspectRatio: 1,
                                  child: CustomPaint(
                                    key: const ValueKey('vector-diagram'),
                                    painter: _VectorPainter(
                                      v,
                                      colors,
                                      iso: iso,
                                      x: iso ? 0 : x! - 1,
                                      y: iso ? 1 : y! - 1,
                                    ),
                                  ),
                                ),
                              )
                            else
                              const Text(
                                'Choose distinct indices between one and the vector dimension.',
                                key: ValueKey('vector-projection-invalid'),
                              ),
                            Wrap(
                              spacing: 12,
                              runSpacing: 6,
                              children: [
                                _legend('A', colors.primary),
                                _legend('B', colors.tertiary),
                                _legend(
                                  _resultLabel(v.operation),
                                  colors.error,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (dimensions > 3) ...[
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                'All coordinates',
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              Text(
                                'Common vertical scale across $dimensions discrete coordinates. Connecting lines guide the eye; they do not imply a continuous function.',
                              ),
                              Text(
                                'Indices 1–$dimensions · vertical scale ±${vectorNumber(_componentScale(v))}',
                                key: const ValueKey('vector-component-scale'),
                              ),
                              Semantics(
                                label:
                                    'Component plot for all $dimensions coordinates of A, B and selected vector result.',
                                child: SizedBox(
                                  height: 220,
                                  child: CustomPaint(
                                    key: const ValueKey(
                                      'vector-component-plot',
                                    ),
                                    painter: _ComponentPainter(v, colors),
                                  ),
                                ),
                              ),
                              Wrap(
                                spacing: 12,
                                children: [
                                  _legend('A', colors.primary),
                                  _legend('B', colors.tertiary),
                                  _legend(
                                    _resultLabel(v.operation),
                                    colors.error,
                                  ),
                                ],
                              ),
                              TextField(
                                key: const ValueKey('vector-probe-index'),
                                controller: _probe,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  labelText: 'Inspect component index',
                                ),
                                onChanged: (_) => setState(() {}),
                              ),
                              if (index != null &&
                                  index >= 1 &&
                                  index <= dimensions)
                                SelectableText(
                                  'Index $index: A=${vectorNumber(v.a.values[index - 1])} · B=${vectorNumber(v.b.values[index - 1])} · A+B=${vectorNumber(v.sum[index - 1])} · A−B=${vectorNumber(v.difference[index - 1])} · kA=${vectorNumber(v.scaledA[index - 1])} · A+kB=${vectorNumber(v.linePoint[index - 1])} · unit A=${_numeric(v.unitA?[index - 1])} · unit B=${_numeric(v.unitB?[index - 1])} · projection=${_numeric(v.projection?[index - 1])} · rejection=${_numeric(v.rejection?[index - 1])}',
                                  key: const ValueKey('vector-probe-result'),
                                )
                              else
                                const Text(
                                  'Enter an index between 1 and the vector dimension.',
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    Text(
                      'Computed relationships',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    _value(
                      'A + B',
                      vectorText(v.sum),
                      'Add corresponding components',
                      'vector-sum',
                    ),
                    _value(
                      'A − B',
                      vectorText(v.difference),
                      'Subtract corresponding components',
                      'vector-difference',
                    ),
                    _value(
                      'kA',
                      vectorText(v.scaledA),
                      'Multiply every component by k = ${vectorNumber(v.scalar)}',
                      'vector-scaled',
                    ),
                    _value(
                      'Parametric line A + kB',
                      vectorText(v.linePoint),
                      'Start at A; advance k times B. If B is zero the line degenerates into one point.',
                      'vector-line',
                    ),
                    _value(
                      '|A|',
                      vectorNumber(v.a.magnitude),
                      'Euclidean norm: √(sum of squared components)',
                      'vector-a-magnitude',
                    ),
                    _value(
                      '|B|',
                      vectorNumber(v.b.magnitude),
                      'Euclidean norm',
                      'vector-b-magnitude',
                    ),
                    _value(
                      'Unit direction of A',
                      vectorText(v.unitA),
                      'Divide A by its nonzero norm',
                      'vector-unit-a',
                    ),
                    _value(
                      'Unit direction of B',
                      vectorText(v.unitB),
                      'Divide B by its nonzero norm',
                      'vector-unit-b',
                    ),
                    if (dimensions == 2) ...[
                      _value(
                        'A direction',
                        _angle(v.a.directionDegrees),
                        'atan2(Aᵧ, Aₓ), degrees from +x',
                        'vector-a-direction',
                      ),
                      _value(
                        'B direction',
                        _angle(v.b.directionDegrees),
                        'atan2(Bᵧ, Bₓ), degrees from +x',
                        'vector-b-direction',
                      ),
                    ],
                    _value(
                      '|A + B|',
                      vectorNumber(v.sumMagnitude),
                      'Norm of the sum',
                      'vector-sum-magnitude',
                    ),
                    _value(
                      'Distance between A and B',
                      vectorNumber(v.distance),
                      'Euclidean distance = |A − B|',
                      'vector-distance',
                    ),
                    if (dimensions == 2)
                      _value(
                        'Resultant direction',
                        _angle(v.sumDirectionDegrees),
                        'atan2(Rᵧ, Rₓ), in degrees',
                        'vector-direction',
                      ),
                    _value(
                      'Dot product A · B',
                      vectorNumber(v.dot),
                      'Sum of products of corresponding components',
                      'vector-dot',
                    ),
                    if (dimensions == 2)
                      _value(
                        'Signed cross product z',
                        vectorNumber(v.crossZ!),
                        'AₓBᵧ − AᵧBₓ; perpendicular to the plane',
                        'vector-cross',
                      )
                    else if (dimensions == 3)
                      _value(
                        'Cross product A × B',
                        vectorText(v.cross),
                        'Right-hand-rule normal; magnitude equals parallelogram area',
                        'vector-cross',
                      )
                    else
                      _value(
                        'Cross product',
                        'Not supported in this dimension',
                        'This worksheet does not invent a general higher-dimensional cross product.',
                        'vector-cross',
                      ),
                    _value(
                      'Angle between A and B',
                      _angle(v.angleBetweenDegrees),
                      '0–180° in full dimension; undefined if either is zero',
                      'vector-angle',
                    ),
                    _value(
                      'Cosine similarity',
                      _numeric(v.cosineSimilarity),
                      'A·B / (|A||B|); common ML similarity measure, undefined for zero norm',
                      'vector-cosine',
                    ),
                    _value(
                      'Scalar projection of A onto B',
                      _numeric(v.scalarProjection),
                      '(A·B)/|B|; signed length',
                      'vector-scalar-projection',
                    ),
                    _value(
                      'Vector projection of A onto B',
                      vectorText(v.projection),
                      '(A·B)/|B|² × B; undefined for zero B',
                      'vector-projection',
                    ),
                    _value(
                      'Orthogonal rejection',
                      vectorText(v.rejection),
                      'A − projection; perpendicular to nonzero B',
                      'vector-rejection',
                    ),
                    const Text(
                      'Values are rounded for display. This bounded educational workbench does not train neural networks or represent a complete high-dimensional space.',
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

String _resultLabel(VectorOperation op) => switch (op) {
  VectorOperation.add => 'A + B',
  VectorOperation.subtract => 'A − B',
  VectorOperation.scale => 'kA',
  VectorOperation.line => 'A + kB',
  VectorOperation.cross => 'Cross direction',
  _ => 'Projection',
};

List<double>? _result(VectorStudy v) => switch (v.operation) {
  VectorOperation.add => v.sum,
  VectorOperation.subtract => v.difference,
  VectorOperation.scale => v.scaledA,
  VectorOperation.line => v.linePoint,
  VectorOperation.dot ||
  VectorOperation.angle ||
  VectorOperation.project => v.projection,
  VectorOperation.cross => null,
};

class _VectorPainter extends CustomPainter {
  _VectorPainter(
    this.v,
    this.colors, {
    required this.iso,
    required this.x,
    required this.y,
  });
  final VectorStudy v;
  final ColorScheme colors;
  final bool iso;
  final int x, y;
  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = math.min(size.width, size.height) / 2 - 28;
    if (radius <= 0) return;
    Offset plane(List<double> c) => iso
        ? Offset(.866025403784 * (c[0] - c[1]), .5 * (c[0] + c[1]) - c[2])
        : Offset(c[x], -c[y]);
    final a = plane(v.a.values), b = plane(v.b.values);
    Offset? r;
    final result = _result(v);
    if (result != null) r = plane(result);
    if (v.operation == VectorOperation.cross && iso && v.cross != null) {
      final c = v.cross!;
      final length = vectorNorm(c);
      if (length > 0) {
        final scale = math.max(v.a.magnitude, v.b.magnitude);
        r = plane(c.map((n) => n / length * scale).toList());
      }
    } else if (v.operation == VectorOperation.cross &&
        v.dimensions == 3 &&
        v.cross != null) {
      final c = v.cross!;
      final length = vectorNorm(c);
      if (length > 0)
        r = plane(
          c
              .map((n) => n / length * math.max(v.a.magnitude, v.b.magnitude))
              .toList(),
        );
    }
    final extent = [
      a.dx.abs(),
      a.dy.abs(),
      b.dx.abs(),
      b.dy.abs(),
      if (r != null) ...[r.dx.abs(), r.dy.abs()],
    ].fold(0.0, math.max);
    final scale = radius / (extent == 0 ? 1 : extent);
    Offset point(Offset p) => center + p * scale;
    void label(String text, Offset p) {
      final tp = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(color: colors.onSurface, fontSize: 12),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(
        canvas,
        Offset(
          p.dx.clamp(0.0, math.max(0.0, size.width - tp.width)),
          p.dy.clamp(0.0, math.max(0.0, size.height - tp.height)),
        ),
      );
    }

    final axis = Paint()
      ..color = colors.outline
      ..strokeWidth = 1;
    if (iso) {
      for (final (name, d) in [
        ('x', const Offset(.866, .5)),
        ('y', const Offset(-.866, .5)),
        ('z', const Offset(0, -1)),
      ]) {
        final p = center + d * radius;
        canvas.drawLine(center - d * radius, p, axis);
        label('+$name', p);
      }
    } else {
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
      label(
        v.dimensions == 2 ? '+x' : '+c${x + 1}',
        Offset(size.width - 38, center.dy + 4),
      );
      label(v.dimensions == 2 ? '+y' : '+c${y + 1}', Offset(center.dx + 4, 4));
    }
    label('0', center + const Offset(4, 4));
    void arrow(Offset from, Offset to, Color color, double width) {
      final delta = to - from;
      if (delta.distance < .5) return;
      final u = delta / delta.distance,
          n = Offset(-u.dy, u.dx),
          head = math.min(12.0, delta.distance * .35);
      final p = Paint()
        ..color = color
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(from, to, p);
      canvas.drawLine(to, to - u * head + n * head * .45, p);
      canvas.drawLine(to, to - u * head - n * head * .45, p);
    }

    if (r != null &&
        (v.operation == VectorOperation.add ||
            v.operation == VectorOperation.subtract ||
            v.operation == VectorOperation.line)) {
      arrow(point(a), point(r), colors.tertiary.withValues(alpha: .7), 1.5);
    }
    if (r != null &&
        (v.operation == VectorOperation.project ||
            v.operation == VectorOperation.dot ||
            v.operation == VectorOperation.angle)) {
      arrow(point(r), point(a), colors.outline, 1.5);
    }
    arrow(center, point(a), colors.primary, 3);
    arrow(center, point(b), colors.tertiary, 3);
    if (r != null) arrow(center, point(r), colors.error, 2);
  }

  @override
  bool shouldRepaint(covariant _VectorPainter old) =>
      old.v != v ||
      old.colors != colors ||
      old.iso != iso ||
      old.x != x ||
      old.y != y;
}

double _componentScale(VectorStudy v) {
  final result = _result(v);
  final high = [
    ...v.a.values,
    ...v.b.values,
    if (result != null) ...result,
  ].map((n) => n.abs()).fold(0.0, math.max);
  return high == 0 ? 1 : high;
}

class _ComponentPainter extends CustomPainter {
  _ComponentPainter(this.v, this.colors);
  final VectorStudy v;
  final ColorScheme colors;
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(
      12,
      12,
      math.max(1, size.width - 24),
      math.max(1, size.height - 24),
    );
    final result = _result(v);
    final scale = _componentScale(v);
    final axis = Paint()
      ..color = colors.outline
      ..strokeWidth = 1;
    canvas.drawLine(
      Offset(rect.left, rect.center.dy),
      Offset(rect.right, rect.center.dy),
      axis,
    );
    canvas.drawLine(rect.topLeft, rect.bottomLeft, axis);
    void line(List<double> values, Color color) {
      final p = Path();
      for (final (i, n) in values.indexed) {
        final x = rect.left + rect.width * i / (values.length - 1),
            y = rect.center.dy - rect.height / 2 * n / scale;
        if (i == 0) {
          p.moveTo(x, y);
        } else {
          p.lineTo(x, y);
        }
      }
      canvas.drawPath(
        p,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
    }

    line(v.a.values, colors.primary);
    line(v.b.values, colors.tertiary);
    if (result != null) line(result, colors.error);
  }

  @override
  bool shouldRepaint(covariant _ComponentPainter old) =>
      old.v != v || old.colors != colors;
}
