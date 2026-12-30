import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'experiment_save_action.dart';
import 'experiment_snapshot.dart';
import 'matrix_study.dart';
import 'matrix_elimination.dart';
import 'matrix_elimination_screen.dart';
import 'control_state_study.dart';
import 'control_state_screen.dart';
import 'vector_span_study.dart';

class MatrixStudyScreen extends StatefulWidget {
  const MatrixStudyScreen({
    super.key,
    required this.initial,
    required this.source,
    this.onSave,
  });
  final MatrixStudy initial;
  final String source;
  final Future<void> Function(ExperimentSnapshot)? onSave;

  @override
  State<MatrixStudyScreen> createState() => _MatrixStudyScreenState();
}

class _MatrixStudyScreenState extends State<MatrixStudyScreen> {
  late final _a = TextEditingController(text: widget.initial.a.literal);
  late final _b = TextEditingController(
    text: widget.initial.b == null
        ? '[[1,0],[0,1]]'
        : widget.initial.operation == MatrixOperation.vector
        ? widget.initial.b!.vectorLiteral
        : widget.initial.b!.literal,
  );
  late final _scalar = TextEditingController(
    text: (widget.initial.scalar ?? 2).toString(),
  );
  late MatrixOperation _op = widget.initial.operation;
  MatrixStudy? _study;
  ExperimentSnapshot? _snapshot;
  String? _error;
  int _row = 0, _column = 0;
  bool _dirty = false;

  @override
  void initState() {
    super.initState();
    _calculate();
  }

  @override
  void dispose() {
    _a.dispose();
    _b.dispose();
    _scalar.dispose();
    super.dispose();
  }

  void _invalidate() {
    _study = null;
    _snapshot = null;
    _error = null;
    _dirty = true;
  }

  void _calculate() {
    _snapshot = null;
    _study = null;
    _error = null;
    _dirty = false;
    try {
      final tail = _op == MatrixOperation.scale
          ? ' ${_scalar.text}'
          : _op.needsB
          ? ' ${_b.text}'
          : '';
      final study = MatrixStudy.parse('Matrix: ${_a.text} ${_op.token}$tail');
      if (study.operation != _op) {
        throw const FormatException(
          'Use a column vector for A × x, or a nested matrix for A × B.',
        );
      }
      study.result;
      _study = study;
      _row = 0;
      _column = 0;
      if (widget.onSave != null) {
        _snapshot = ExperimentSnapshot.matrix(
          source: widget.source,
          study: study,
        );
      }
    } on FormatException catch (e) {
      _error = e.message;
    }
  }

  Widget _input(TextEditingController controller, String label, String key) =>
      TextField(
        key: ValueKey(key),
        controller: controller,
        minLines: 1,
        maxLines: 5,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
        ),
        onChanged: (_) => setState(_invalidate),
      );

  @override
  Widget build(BuildContext context) {
    final s = _study;
    final c = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Matrix workbench')),
      bottomNavigationBar: widget.onSave == null
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
                child: ExperimentSaveAction(
                  snapshot: _snapshot,
                  onSave: widget.onSave!,
                ),
              ),
            ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Rectangular matrices · up to 8 × 8',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const Text(
            'Rows are ordered lists. Use [[1,2],[3,4]]; for a column vector use [1,2]. Exact arithmetic uses stored decimal values.',
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<MatrixOperation>(
            key: const ValueKey('matrix-operation'),
            initialValue: _op,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Operation'),
            items: MatrixOperation.values
                .map((op) => DropdownMenuItem(value: op, child: Text(op.label)))
                .toList(),
            onChanged: (op) {
              if (op != null) {
                setState(() {
                  _op = op;
                  _invalidate();
                });
              }
            },
          ),
          const SizedBox(height: 12),
          _input(_a, 'Matrix A (rows)', 'matrix-a'),
          if (_op.needsB) ...[
            const SizedBox(height: 12),
            if (_op == MatrixOperation.scale)
              _input(_scalar, 'Scalar k', 'matrix-scalar')
            else
              _input(
                _b,
                _op == MatrixOperation.vector
                    ? 'Column vector x'
                    : 'Matrix B (rows)',
                'matrix-b',
              ),
          ],
          const SizedBox(height: 12),
          FilledButton.icon(
            key: const ValueKey('matrix-calculate'),
            onPressed: () {
              FocusScope.of(context).unfocus();
              setState(_calculate);
            },
            icon: const Icon(Icons.calculate_outlined),
            label: const Text('Calculate matrices'),
          ),
          if (_dirty)
            const Text(
              'Inputs changed. Calculate again to update the result and save.',
            ),
          if (_error != null) Text(_error!, style: TextStyle(color: c.error)),
          if (s != null) ...[
            const SizedBox(height: 16),
            OutlinedButton.icon(
              key: const ValueKey('open-matrix-elimination'),
              icon: const Icon(Icons.functions),
              label: const Text('Analyze rank, inverse and systems'),
              onPressed: () {
                final e = MatrixElimination(a: s.a);
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => MatrixEliminationScreen(
                      source: e.request,
                      initial: e,
                      onSave: widget.onSave,
                    ),
                  ),
                );
              },
            ),
            if (s.a.height == 2 && s.a.width == 2)
              OutlinedButton.icon(
                key: const ValueKey('open-control-state'),
                icon: const Icon(Icons.show_chart),
                label: const Text('Explore eigenvalues and state stability'),
                onPressed: () {
                  final study = ControlStateStudy(
                    a: s.a,
                    mode: StateMode.continuous,
                    initial: [1, 0],
                    horizon: 5,
                  );
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => ControlStateScreen(
                        source: study.request,
                        initial: study,
                        onSave: widget.onSave,
                      ),
                    ),
                  );
                },
              ),
            Text(
              s.summary,
              key: const ValueKey('matrix-shapes'),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const Text(
              'Shared heatmap scale: blue positive, red negative, neutral zero. Numbers and selected cell equations are exact.',
            ),
            _grid('A', s.a.exact, s.colorScale, row: s.isProduct ? _row : null),
            if (s.b != null)
              _grid(
                s.operation == MatrixOperation.vector ? 'x (column)' : 'B',
                s.b!.exact,
                s.colorScale,
                column: s.isProduct ? _column : null,
              ),
            _grid(
              'Result · ${s.resultShape}',
              s.result,
              s.colorScale,
              select: true,
            ),
            const Text('Tap any result cell to inspect its arithmetic.'),
            SelectableText(
              s.derivation(_row, _column),
              key: const ValueKey('matrix-derivation'),
            ),
            if (s.operation == MatrixOperation.vector)
              SelectableText(
                'Column combination: Ax = ${List.generate(s.a.width, (k) => '(${s.b!.exact[k][0]}) A column ${k + 1}').join(' + ')}',
              ),
            if (s.operation == MatrixOperation.multiply)
              const Text(
                'Matrix multiplication uses rows of A and columns of B, not elementwise multiplication. Reversing the matrices may change the result or be undefined.',
              ),
            if (s.a.height == 2 && s.a.width == 2) ...[
              const SizedBox(height: 16),
              Text(
                'Linear transformation by A',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const Text(
                'Gray: original unit square and coordinate axes. Blue: mapped unit square and basis e₁, e₂. Both use a common scale; a singular map may collapse the square.',
              ),
              if (s.operation == MatrixOperation.vector)
                const Text('Orange: input x. Green: transformed Ax.'),
              Semantics(
                label:
                    'Linear transformation by matrix A. Gray shows the original unit square, blue the transformed square and basis vectors.${s.operation == MatrixOperation.vector ? ' Orange shows input x and green shows transformed Ax.' : ''}',
                child: SizedBox(
                  height: 160,
                  child: CustomPaint(
                    key: const ValueKey('matrix-transform-figure'),
                    painter: _TransformPainter(s, c),
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
              SelectableText(
                'Ae₁ = (${s.a.exact[0][0]}, ${s.a.exact[1][0]})\nAe₂ = (${s.a.exact[0][1]}, ${s.a.exact[1][1]})',
              ),
            ] else
              const Text(
                'Rectangular / higher-dimensional maps are displayed as coordinate grids. A 2D geometry figure would not represent the full map.',
              ),
          ],
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _grid(
    String label,
    List<List<SpanFraction>> cells,
    double scale, {
    int? row,
    int? column,
    bool select = false,
  }) {
    final c = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 4),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Column(
              children: List.generate(
                cells.length,
                (i) => Row(
                  children: List.generate(cells[i].length, (j) {
                    final value = cells[i][j];
                    final active = select
                        ? i == _row && j == _column
                        : i == row || j == column;
                    final n = MatrixStudy.approximate(value);
                    final color = Color.lerp(
                      c.surfaceContainerHighest,
                      n >= 0
                          ? const Color(0xff5392df)
                          : const Color(0xffe16c67),
                      (n.abs() / scale).clamp(0.0, 1.0).toDouble(),
                    )!;
                    final box = Container(
                      width: 88,
                      height: 52,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: color,
                        border: Border.all(
                          color: active ? c.primary : c.outlineVariant,
                          width: active ? 3 : 1,
                        ),
                      ),
                      child: Text(
                        value.toString(),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color:
                              ThemeData.estimateBrightnessForColor(color) ==
                                  Brightness.dark
                              ? Colors.white
                              : Colors.black,
                        ),
                      ),
                    );
                    return select
                        ? Tooltip(
                            message:
                                'Result row ${i + 1}, column ${j + 1}: $value',
                            child: InkWell(
                              key: ValueKey('matrix-cell-$i-$j'),
                              onTap: () => setState(() {
                                _row = i;
                                _column = j;
                              }),
                              child: box,
                            ),
                          )
                        : Tooltip(
                            message: '$label(${i + 1},${j + 1}) = $value',
                            child: box,
                          );
                  }),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TransformPainter extends CustomPainter {
  const _TransformPainter(this.study, this.colors);
  final MatrixStudy study;
  final ColorScheme colors;

  Offset map(Offset p) => Offset(
    study.a.rows[0][0] * p.dx + study.a.rows[0][1] * p.dy,
    study.a.rows[1][0] * p.dx + study.a.rows[1][1] * p.dy,
  );

  @override
  void paint(Canvas canvas, Size size) {
    final square = [
      Offset.zero,
      const Offset(1, 0),
      const Offset(1, 1),
      const Offset(0, 1),
    ];
    final mapped = square.map(map).toList();
    final x = study.operation == MatrixOperation.vector
        ? Offset(study.b!.rows[0][0], study.b!.rows[1][0])
        : null;
    final ax = x == null ? null : map(x);
    var bound = 1.0;
    for (final p in [
      ...square,
      ...mapped,
      if (x != null) x,
      if (ax != null) ax,
    ]) {
      bound = math.max(bound, math.max(p.dx.abs(), p.dy.abs()));
    }
    final scale = math.min(size.width, size.height) * .43 / bound;
    final center = size.center(Offset.zero);
    Offset pt(Offset p) => center + Offset(p.dx * scale, -p.dy * scale);
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = colors.surfaceContainerLow,
    );
    final guide = Paint()
      ..color = colors.outline
      ..strokeWidth = 1;
    canvas.drawLine(
      Offset(8, center.dy),
      Offset(size.width - 8, center.dy),
      guide,
    );
    canvas.drawLine(
      Offset(center.dx, 8),
      Offset(center.dx, size.height - 8),
      guide,
    );
    void polygon(List<Offset> points, Color color) {
      final path = Path()..addPolygon(points.map(pt).toList(), true);
      canvas.drawPath(path, Paint()..color = color.withValues(alpha: .16));
      canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5,
      );
    }

    void arrow(Offset p, Color color) {
      final end = pt(p);
      canvas.drawLine(
        center,
        end,
        Paint()
          ..color = color
          ..strokeWidth = 3,
      );
      canvas.drawCircle(end, 4, Paint()..color = color);
    }

    polygon(square, colors.outline);
    polygon(mapped, const Color(0xff5392df));
    arrow(mapped[1], const Color(0xff5392df));
    arrow(mapped[3], const Color(0xff5392df));
    if (x != null) arrow(x, const Color(0xffef8c24));
    if (ax != null) arrow(ax, const Color(0xff279f62));
    canvas.drawCircle(center, 3, Paint()..color = colors.onSurface);
  }

  @override
  bool shouldRepaint(covariant _TransformPainter oldDelegate) =>
      oldDelegate.study != study || oldDelegate.colors != colors;
}
