import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'experiment_snapshot.dart';
import 'experiment_save_action.dart';
import 'vector_span_study.dart';
import 'vector_study.dart';
import 'study_visual_frame.dart';

class VectorSpanScreen extends StatefulWidget {
  const VectorSpanScreen({
    super.key,
    required this.source,
    required this.initial,
    this.onSave,
  });
  final String source;
  final VectorSpanStudy initial;
  final Future<void> Function(ExperimentSnapshot)? onSave;
  @override
  State<VectorSpanScreen> createState() => _VectorSpanScreenState();
}

class _VectorSpanScreenState extends State<VectorSpanScreen> {
  final _vectors = <TextEditingController>[];
  final _coefficients = <TextEditingController>[];
  final _target = TextEditingController();
  final _axisX = TextEditingController(text: '1'),
      _axisY = TextEditingController(text: '2');
  final _index = TextEditingController(text: '1');
  VectorSpanStudy? _study;
  ExperimentSnapshot? _snapshot;
  String? _saveIssue;
  String? _error;
  bool _dirty = false;

  @override
  void initState() {
    super.initState();
    _restore();
  }

  void _restore() {
    for (final c in [..._vectors, ..._coefficients]) c.dispose();
    _vectors.clear();
    _coefficients.clear();
    for (final v in widget.initial.generators) {
      _vectors.add(TextEditingController(text: v.values.join(', ')));
    }
    for (final c in widget.initial.coefficients) {
      _coefficients.add(TextEditingController(text: c.toString()));
    }
    _target.text = widget.initial.target.values.join(', ');
    _axisX.text = '1';
    _axisY.text = '2';
    _index.text = '1';
    _compute();
  }

  @override
  void dispose() {
    for (final c in [
      ..._vectors,
      ..._coefficients,
      _target,
      _axisX,
      _axisY,
      _index,
    ])
      c.dispose();
    super.dispose();
  }

  void _changed() {
    setState(() {
      _study = null;
      _snapshot = null;
      _saveIssue = null;
      _error = null;
      _dirty = true;
    });
  }

  void _add() {
    if (_vectors.length >= VectorSpanStudy.maxGenerators) return;
    var n = widget.initial.dimensions;
    try {
      n = VectorStudy.parseComponents(_target.text).length;
    } on FormatException {
      /* retain reference dimension */
    }
    setState(() {
      _vectors.add(TextEditingController(text: List.filled(n, '0').join(', ')));
      _coefficients.add(TextEditingController(text: '0'));
      _study = null;
      _snapshot = null;
      _saveIssue = null;
      _error = null;
      _dirty = true;
    });
  }

  void _remove() {
    if (_vectors.length <= 1) return;
    setState(() {
      _vectors.removeLast().dispose();
      _coefficients.removeLast().dispose();
      _study = null;
      _snapshot = null;
      _saveIssue = null;
      _error = null;
      _dirty = true;
    });
  }

  void _compute() {
    _snapshot = null;
    _saveIssue = null;
    try {
      final study = VectorSpanStudy(
        generators: _vectors.map(
          (c) => StudyVector.components(VectorStudy.parseComponents(c.text)),
        ),
        target: StudyVector.components(
          VectorStudy.parseComponents(_target.text),
        ),
        coefficients: _coefficients.map(
          (c) => VectorStudy.parseComponent(c.text),
        ),
      );
      study.analysis;
      study.combinationMatchesTarget;
      _study = study;
      _error = null;
      _dirty = false;
      if (widget.onSave != null) {
        try {
          _snapshot = ExperimentSnapshot.vectorSpan(
            source: widget.source,
            study: study,
          );
        } on FormatException {
          _saveIssue = 'This study could not be saved as a bounded span snapshot. The validated calculation remains available.';
        }
      }
    } on FormatException catch (e) {
      _study = null;
      _error = e.message;
      _dirty = false;
    }
  }

  String _fractionText(List<SpanFraction>? values) => values == null
      ? 'No exact solution'
      : values.isEmpty
      ? '0'
      : values.map((v) => v.toString()).join(', ');

  @override
  Widget build(BuildContext context) {
    final v = _study, a = v?.analysis;
    final colors = Theme.of(context).colorScheme;
    final x = int.tryParse(_axisX.text),
        y = int.tryParse(_axisY.text),
        index = int.tryParse(_index.text);
    final axesOk =
        v != null &&
        x != null &&
        y != null &&
        x != y &&
        x >= 1 &&
        y >= 1 &&
        x <= v.dimensions &&
        y <= v.dimensions;
    return Scaffold(
      appBar: AppBar(title: const Text('Vector spaces')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              padding: const EdgeInsets.all(16),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              children: [
                Text(
                  'Span, independence and basis',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const Text(
                  'Choose one to four generators in the same ambient space (2–512 coordinates) and a target. Explore c₁v₁ + c₂v₂ + … . Exact row reduction uses canonical stored decimals; floating-point orthogonalization is a separate geometric check.',
                ),
                const SizedBox(height: 12),
                for (final (i, c) in _vectors.indexed) ...[
                  TextField(
                    key: ValueKey('span-generator-$i'),
                    controller: c,
                    minLines: 1,
                    maxLines: 3,
                    maxLength: VectorStudy.maxSourceLength,
                    maxLengthEnforcement: MaxLengthEnforcement.none,
                    decoration: InputDecoration(
                      labelText:
                          'Generator v${i + 1} (comma-separated coordinates)',
                      counterText: '',
                    ),
                    onChanged: (_) => _changed(),
                  ),
                  TextField(
                    key: ValueKey('span-coefficient-$i'),
                    controller: _coefficients[i],
                    maxLength: 32,
                    maxLengthEnforcement: MaxLengthEnforcement.none,
                    decoration: InputDecoration(
                      labelText: 'Coefficient c${i + 1}',
                      counterText: '',
                    ),
                    onChanged: (_) => _changed(),
                  ),
                  const SizedBox(height: 8),
                ],
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      key: const ValueKey('span-add-generator'),
                      onPressed: _vectors.length < VectorSpanStudy.maxGenerators
                          ? _add
                          : null,
                      icon: const Icon(Icons.add),
                      label: const Text('Add generator'),
                    ),
                    OutlinedButton.icon(
                      key: const ValueKey('span-remove-generator'),
                      onPressed: _vectors.length > 1 ? _remove : null,
                      icon: const Icon(Icons.remove),
                      label: const Text('Remove last'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  key: const ValueKey('span-target'),
                  controller: _target,
                  minLines: 1,
                  maxLines: 3,
                  maxLength: VectorStudy.maxSourceLength,
                  maxLengthEnforcement: MaxLengthEnforcement.none,
                  decoration: const InputDecoration(
                    labelText: 'Target vector t',
                    counterText: '',
                  ),
                  onChanged: (_) => _changed(),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      key: const ValueKey('span-analyze'),
                      onPressed: () => setState(_compute),
                      icon: const Icon(Icons.calculate),
                      label: const Text('Analyze span'),
                    ),
                    OutlinedButton(
                      key: const ValueKey('span-reset'),
                      onPressed: () => setState(_restore),
                      child: const Text('Reset original study'),
                    ),
                  ],
                ),
                if (_dirty)
                  const Text(
                    'Inputs changed. Analyze again to see new results.',
                    key: ValueKey('span-stale'),
                  ),
                if (_error != null)
                  Text(
                    _error!,
                    key: const ValueKey('span-error'),
                    style: TextStyle(color: colors.error),
                  ),
                if (widget.onSave != null && v != null) ...[
                  ExperimentSaveAction(
                    snapshot: _snapshot,
                    onSave: widget.onSave!,
                  ),
                  if (_saveIssue != null) Text(_saveIssue!),
                ],
                if (v != null && a != null) ...[
                  const SizedBox(height: 12),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Exact span dimension (rank): ${a.rank} of ${v.dimensions}',
                            key: const ValueKey('span-rank'),
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          Text(
                            a.rank == v.count
                                ? 'The generators are linearly independent.'
                                : 'The generators are linearly dependent.',
                            key: const ValueKey('span-independence'),
                          ),
                          Text(
                            a.rank == v.dimensions
                                ? 'The generators span the full ambient space.'
                                : 'They span a proper subspace of the ambient space.',
                          ),
                          Text(
                            a.rank == v.dimensions && a.rank == v.count
                                ? 'These generators form a basis of the ambient space.'
                                : 'Selected pivot generators form a basis of their span (not necessarily of the ambient space).',
                          ),
                          SelectableText(
                            a.basisIndices.isEmpty
                                ? 'Basis: empty (zero span)'
                                : 'Basis: ${a.basisIndices.map((i) => "v${i + 1}").join(", ")}',
                            key: const ValueKey('span-basis'),
                          ),
                          const SizedBox(height: 8),
                          SelectableText(
                            a.inSpan
                                ? 'Target belongs to the span.'
                                : 'Target is outside the span.',
                            key: const ValueKey('span-membership'),
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          if (a.solution != null)
                            SelectableText(
                              'Exact coefficients: (${_fractionText(a.solution)})${a.rank < v.count ? " — one solution; free coefficients set to zero." : " — unique."}',
                              key: const ValueKey('span-solution'),
                            ),
                          if (a.dependencies.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            const Text(
                              'Redundant generators as combinations of pivot basis',
                            ),
                            for (final entry in a.dependencies.entries)
                              SelectableText(
                                'v${entry.key + 1}: (${_fractionText(entry.value)}) in basis order',
                                key: ValueKey('span-dependency-${entry.key}'),
                              ),
                          ],
                          ExpansionTile(
                            title: const Text('Elimination steps'),
                            children: [
                              if (a.steps.isEmpty)
                                const ListTile(
                                  title: Text(
                                    'All generator columns are zero.',
                                  ),
                                ),
                              for (final s in a.steps)
                                ListTile(dense: true, title: Text(s)),
                              const ListTile(
                                title: Text(
                                  'Each coordinate is an equation. The augmented target is inconsistent only if a zero-coefficient row has a nonzero target.',
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Your linear combination',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          SelectableText(
                            vectorText(v.combination),
                            key: const ValueKey('span-combination'),
                          ),
                          Text(
                            v.combinationMatchesTarget
                                ? 'Your coefficients reconstruct the target exactly.'
                                : 'Your coefficients do not reconstruct the target.',
                            key: const ValueKey('span-combination-check'),
                          ),
                          const Text(
                            'Results are rounded in the display; the reconstruction check uses exact stored-decimal arithmetic.',
                          ),
                        ],
                      ),
                    ),
                  ),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Orthonormal basis and projection',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          if (a.orthonormal == null)
                            const Text(
                              'Numerical orthogonalization is unstable for these nearly dependent directions. Exact rank and membership above are still valid; no numerical projection is shown.',
                              key: ValueKey('span-orthogonal-unstable'),
                            )
                          else ...[
                            if (a.orthonormal!.isEmpty)
                              const Text(
                                'Zero span: empty orthonormal basis and zero projection.',
                              ),
                            for (final (i, u) in a.orthonormal!.indexed)
                              SelectableText(
                                'q${i + 1} = ${vectorText(u)}',
                                key: ValueKey('span-orthonormal-$i'),
                              ),
                            SelectableText(
                              'Projection of target: ${vectorText(v.projection)}',
                              key: const ValueKey('span-projection'),
                            ),
                            Text(
                              'Residual norm ≈ ${vectorNumber(v.residualNorm!)}',
                              key: const ValueKey('span-residual'),
                            ),
                            const Text(
                              'Modified Gram–Schmidt with reorthogonalization. Projection and residual are numerical estimates, not tests of exact membership.',
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Geometry in selected coordinates',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const Text(
                    'Projected generators, target, current combination and orthogonal projection use a common plane scale. A shaded patch is only a bounded set of combinations of the first two basis generators, not the entire span. A projection can hide independent directions.',
                  ),
                  if (v.dimensions > 2)
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            key: const ValueKey('span-axis-x'),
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
                            key: const ValueKey('span-axis-y'),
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
                  if (v.dimensions == 2 || axesOk)
                    Semantics(
                      label:
                          'Projection of vector span; dimension ${v.dimensions}, rank ${a.rank}.',
                      child: StudyVisualFrame(
                        aspectRatio: 1,
                        child: CustomPaint(
                          key: const ValueKey('span-diagram'),
                          painter: _SpanPainter(
                            v,
                            colors,
                            v.dimensions == 2 ? 0 : x! - 1,
                            v.dimensions == 2 ? 1 : y! - 1,
                          ),
                        ),
                      ),
                    )
                  else
                    const Text(
                      'Choose two distinct coordinate indices in the ambient dimension.',
                      key: ValueKey('span-axis-invalid'),
                    ),
                  Wrap(
                    spacing: 12,
                    children: [
                      _legend('Generators', colors.primary),
                      _legend('Target', colors.error),
                      _legend('Combination', colors.secondary),
                      _legend('Projection', colors.tertiary),
                    ],
                  ),
                  if (v.dimensions > 3) ...[
                    const Text(
                      'All component indices: target, combination and approximate projection. Lines connect discrete coordinates only.',
                    ),
                    Text(
                      'Common vertical scale ±${vectorNumber(_componentScale(v))}',
                      key: const ValueKey('span-component-scale'),
                    ),
                    Semantics(
                      label:
                          'All ${v.dimensions} coordinates of target and combination.',
                      child: SizedBox(
                        height: 160,
                        child: CustomPaint(
                          key: const ValueKey('span-component-plot'),
                          painter: _ComponentPainter(v, colors),
                        ),
                      ),
                    ),
                    TextField(
                      key: const ValueKey('span-probe'),
                      controller: _index,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Inspect component',
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                    if (index != null && index >= 1 && index <= v.dimensions)
                      SelectableText(
                        'Index $index: target=${vectorNumber(v.target.values[index - 1])} · combination=${vectorNumber(v.combination[index - 1])} · projection=${v.projection == null ? "Unavailable" : vectorNumber(v.projection![index - 1])}',
                        key: const ValueKey('span-probe-result'),
                      ),
                  ],
                  const SizedBox(height: 12),
                  const Text(
                    'A preview of a finite-dimensional span, not a general tensor or research numerical solver. Save exact inputs and recompute later.',
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _legend(String text, Color c) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(Icons.arrow_forward, size: 16, color: c),
      Text(text),
    ],
  );
}

class _SpanPainter extends CustomPainter {
  const _SpanPainter(this.v, this.colors, this.x, this.y);
  final VectorSpanStudy v;
  final ColorScheme colors;
  final int x, y;
  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero),
        radius = math.min(size.width, size.height) / 2 - 24;
    if (radius <= 0) return;
    Offset plane(List<double> values) => Offset(values[x], -values[y]);
    final g = v.generators.map((u) => plane(u.values)).toList();
    final t = plane(v.target.values), c = plane(v.combination);
    final p = v.projection == null ? null : plane(v.projection!);
    final basis = v.analysis.basisIndices.map((i) => g[i]).toList();
    final patch = basis.length >= 2
        ? <Offset>[Offset.zero, basis[0], basis[0] + basis[1], basis[1]]
        : const <Offset>[];
    final extent = [
      ...g,
      t,
      c,
      if (p != null) p,
      ...patch,
    ].map((u) => math.max(u.dx.abs(), u.dy.abs())).fold<double>(0, math.max);
    final scale = radius / (extent == 0 ? 1 : extent);
    Offset at(Offset q) => center + q * scale;
    final axes = Paint()
      ..color = colors.outline
      ..strokeWidth = 1;
    canvas.drawLine(
      Offset(8, center.dy),
      Offset(size.width - 8, center.dy),
      axes,
    );
    canvas.drawLine(
      Offset(center.dx, 8),
      Offset(center.dx, size.height - 8),
      axes,
    );
    void label(String label, Offset q) {
      final tp = TextPainter(
        text: TextSpan(
          text: label,
          style: TextStyle(color: colors.onSurface, fontSize: 11),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(
        canvas,
        Offset(
          q.dx.clamp(0.0, math.max(0.0, size.width - tp.width)),
          q.dy.clamp(0.0, math.max(0.0, size.height - tp.height)),
        ),
      );
    }

    label('+c${x + 1}', Offset(size.width - 28, center.dy + 3));
    label('+c${y + 1}', Offset(center.dx + 3, 3));
    if (patch.isNotEmpty) {
      final path = Path()..moveTo(at(patch.first).dx, at(patch.first).dy);
      for (final q in patch.skip(1)) {
        path.lineTo(at(q).dx, at(q).dy);
      }
      path.close();
      canvas.drawPath(
        path,
        Paint()..color = colors.primary.withValues(alpha: .15),
      );
    } else if (basis.length == 1) {
      canvas.drawLine(
        at(-basis[0]),
        at(basis[0]),
        Paint()
          ..color = colors.primary.withValues(alpha: .3)
          ..strokeWidth = 4,
      );
    }
    void arrow(Offset q, Color color, String name) {
      final end = at(q), delta = end - center;
      if (delta.distance < .7) return;
      final u = delta / delta.distance,
          n = Offset(-u.dy, u.dx),
          head = math.min(9.0, delta.distance * .35);
      final line = Paint()
        ..color = color
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(center, end, line);
      canvas.drawLine(end, end - u * head + n * head * .45, line);
      canvas.drawLine(end, end - u * head - n * head * .45, line);
      label(name, end + const Offset(3, 3));
    }

    for (final (i, q) in g.indexed) arrow(q, colors.primary, 'v${i + 1}');
    arrow(t, colors.error, 't');
    arrow(c, colors.secondary, 'c');
    if (p != null) arrow(p, colors.tertiary, 'p');
  }

  @override
  bool shouldRepaint(covariant _SpanPainter old) =>
      old.v != v || old.x != x || old.y != y || old.colors != colors;
}

double _componentScale(VectorSpanStudy v) {
  final max = [
    ...v.target.values,
    ...v.combination,
    if (v.projection != null) ...v.projection!,
  ].map((n) => n.abs()).fold<double>(0, math.max);
  return max == 0 ? 1 : max;
}

class _ComponentPainter extends CustomPainter {
  const _ComponentPainter(this.v, this.colors);
  final VectorSpanStudy v;
  final ColorScheme colors;
  @override
  void paint(Canvas c, Size size) {
    final rect = Rect.fromLTWH(
      12,
      12,
      math.max(1, size.width - 24),
      math.max(1, size.height - 24),
    );
    final s = _componentScale(v);
    c.drawLine(
      Offset(rect.left, rect.center.dy),
      Offset(rect.right, rect.center.dy),
      Paint()..color = colors.outline,
    );
    void line(List<double> values, Color color) {
      final path = Path();
      for (final (i, n) in values.indexed) {
        final x = rect.left + rect.width * i / (v.dimensions - 1),
            y = rect.center.dy - rect.height / 2 * n / s;
        if (i == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      c.drawPath(
        path,
        Paint()
          ..color = color
          ..strokeWidth = 1.6
          ..style = PaintingStyle.stroke,
      );
    }

    line(v.target.values, colors.error);
    line(v.combination, colors.secondary);
    if (v.projection != null) line(v.projection!, colors.tertiary);
  }

  @override
  bool shouldRepaint(covariant _ComponentPainter old) =>
      old.v != v || old.colors != colors;
}
