import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'experiment_save_action.dart';
import 'experiment_snapshot.dart';
import 'matrix_elimination.dart';
import 'matrix_study.dart';

class MatrixEliminationScreen extends StatefulWidget {
  const MatrixEliminationScreen({
    super.key,
    required this.source,
    required this.initial,
    this.onSave,
  });
  final String source;
  final MatrixElimination initial;
  final Future<void> Function(ExperimentSnapshot)? onSave;
  @override
  State<MatrixEliminationScreen> createState() =>
      _MatrixEliminationScreenState();
}

class _MatrixEliminationScreenState extends State<MatrixEliminationScreen> {
  late final _a = TextEditingController(text: widget.initial.a.literal);
  late final _b = TextEditingController(
    text:
        widget.initial.rhs?.vectorLiteral ??
        '[${List.filled(widget.initial.a.height, '0').join(',')}]',
  );
  late bool _system = widget.initial.rhs != null;
  MatrixElimination? _study;
  ExperimentSnapshot? _snapshot;
  String? _error;
  bool _dirty = false;
  int _step = 0;

  @override
  void initState() {
    super.initState();
    _calculate();
  }

  @override
  void dispose() {
    _a.dispose();
    _b.dispose();
    super.dispose();
  }

  void _invalidate() {
    _study = null;
    _snapshot = null;
    _dirty = true;
    _error = null;
    _step = 0;
  }

  void _calculate() {
    _invalidate();
    _dirty = false;
    try {
      final s = MatrixElimination.parse(
        'Eliminate: ${_a.text}${_system ? ' -> ${_b.text}' : ''}',
      );
      s.analysis;
      _study = s;
      if (widget.onSave != null)
        _snapshot = ExperimentSnapshot.elimination(
          source: widget.source,
          study: s,
        );
    } on FormatException catch (e) {
      _error = e.message;
    }
  }

  Widget _input(TextEditingController c, String label, String key) => TextField(
    key: ValueKey(key),
    controller: c,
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
    final s = _study, an = s?.analysis;
    final colors = Theme.of(context).colorScheme;
    final title = Theme.of(context).textTheme.titleMedium;
    return Scaffold(
      appBar: AppBar(title: const Text('Matrix elimination')),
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
            'Row operations and linear systems',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const Text(
            'Use 1–8 rectangular rows and columns. Exact rational arithmetic uses stored decimal values; no near-zero tolerance changes rank.',
          ),
          const SizedBox(height: 12),
          _input(_a, 'Coefficient matrix A', 'elimination-a'),
          SwitchListTile(
            key: const ValueKey('elimination-system'),
            contentPadding: EdgeInsets.zero,
            title: const Text('Solve Ax = b'),
            value: _system,
            onChanged: (v) => setState(() {
              _system = v;
              _invalidate();
            }),
          ),
          if (_system)
            _input(_b, 'Right-hand side b (column)', 'elimination-b'),
          const SizedBox(height: 12),
          FilledButton.icon(
            key: const ValueKey('elimination-calculate'),
            onPressed: () {
              FocusScope.of(context).unfocus();
              setState(_calculate);
            },
            icon: const Icon(Icons.calculate_outlined),
            label: const Text('Reduce matrix'),
          ),
          if (_dirty)
            const Text(
              'Inputs changed. Reduce again to see the result and save.',
            ),
          if (_error != null)
            Text(_error!, style: TextStyle(color: colors.error)),
          if (s != null && an != null) ...[
            const SizedBox(height: 16),
            Text('Exact analysis', style: title),
            SelectableText(
              'Rank(A) = ${an.rank} · nullity = ${an.nullity}',
              key: const ValueKey('elimination-rank'),
            ),
            if (an.rankAugmented != null)
              SelectableText('Rank([A | b]) = ${an.rankAugmented}'),
            SelectableText(
              s.square
                  ? 'Determinant = ${an.determinant}'
                  : 'Determinant undefined for nonsquare matrices.',
              key: const ValueKey('elimination-det'),
            ),
            if (s.square) SelectableText(an.determinantExplanation),
            if (s.square)
              Text(
                an.inverse == null
                    ? 'Singular: no inverse.'
                    : 'Invertible: full rank.',
              ),
            SelectableText(
              'Pivot columns: ${an.pivots.isEmpty ? 'none' : an.pivots.map((i) => i + 1).join(', ')}; free columns: ${an.free.isEmpty ? 'none' : an.free.map((i) => i + 1).join(', ')}',
            ),
            SelectableText(
              an.solutionText,
              key: const ValueKey('elimination-solution'),
            ),
            if (an.nullBasis.isNotEmpty) ...[
              Text('Null-space basis', style: title),
              for (final (i, v) in an.nullBasis.indexed)
                SelectableText('z${i + 1} = (${v.join(', ')})'),
            ],
            const SizedBox(height: 16),
            Text('Step-by-step reduction', style: title),
            Text(
              s.rhs != null
                  ? '[A | b]: final augmented column is marked.'
                  : s.square
                  ? '[A | I]: reduce coefficient columns; the right block is the inverse only when A becomes I.'
                  : 'Reduce the coefficient columns of A.',
            ),
            Wrap(
              spacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                IconButton(
                  tooltip: 'First step',
                  onPressed: _step > 0 ? () => setState(() => _step = 0) : null,
                  icon: const Icon(Icons.first_page),
                ),
                IconButton(
                  key: const ValueKey('elimination-prev'),
                  tooltip: 'Previous row operation',
                  onPressed: _step > 0 ? () => setState(() => _step--) : null,
                  icon: const Icon(Icons.chevron_left),
                ),
                Text(
                  'Step ${_step + 1} / ${an.steps.length}',
                  key: const ValueKey('elimination-step-number'),
                ),
                IconButton(
                  key: const ValueKey('elimination-next'),
                  tooltip: 'Next row operation',
                  onPressed: _step + 1 < an.steps.length
                      ? () => setState(() => _step++)
                      : null,
                  icon: const Icon(Icons.chevron_right),
                ),
                IconButton(
                  tooltip: 'Last step',
                  onPressed: _step + 1 < an.steps.length
                      ? () => setState(() => _step = an.steps.length - 1)
                      : null,
                  icon: const Icon(Icons.last_page),
                ),
              ],
            ),
            SelectableText(
              an.steps[_step].description,
              key: const ValueKey('elimination-step-description'),
            ),
            _grid(
              an.steps[_step].rows,
              divider: (s.rhs != null || s.square) ? s.a.width : null,
              active: an.steps[_step].activeRow,
              pivot: an.steps[_step].pivotColumn,
            ),
            const SizedBox(height: 14),
            Text('Reduced coefficient matrix (RREF)', style: title),
            _grid(an.rref),
            if (an.inverse != null) ...[
              Text('Exact inverse A⁻¹ (verified A × A⁻¹ = I)', style: title),
              _grid(an.inverse!),
            ],
            if (s.rhs != null && s.a.width == 2) ...[
              const SizedBox(height: 16),
              Text('Two-variable equation geometry', style: title),
              const Text(
                'Each nonzero equation is a line. Coincident or parallel lines can overlap at this scale; exact rank, not the picture, determines the solution.',
              ),
              for (var i = 0; i < s.a.height; i++)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 12,
                      height: 12,
                      margin: const EdgeInsets.only(top: 5, right: 8),
                      color: _lineColors[i],
                    ),
                    Expanded(
                      child: SelectableText(
                        'R${i + 1}: (${s.a.exact[i][0]})x + (${s.a.exact[i][1]})y = ${s.rhs!.exact[i][0]}${s.a.exact[i].every((v) => v.isZero) ? (s.rhs!.exact[i][0].isZero ? ' (all points)' : ' (impossible)') : ''}',
                      ),
                    ),
                  ],
                ),
              Semantics(
                label:
                    'Approximate two-dimensional solution geometry for the displayed linear system. Exact equations and rank results are listed above.',
                child: SizedBox(
                  height: 160,
                  child: CustomPaint(
                    key: const ValueKey('elimination-geometry'),
                    painter: _SystemPainter(s, colors),
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
              if (an.particular != null)
                const Text(
                  'Green point: one exact solution, displayed approximately.',
                ),
            ] else if (s.rhs != null)
              const Text(
                'Other variable counts use exact coordinate matrices and null-space directions, not a fabricated 2D system picture.',
              ),
            const Text(
              'The determinant tracks pivot products and row-swap signs; normalization does not change the reported original determinant.',
            ),
          ],
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _grid(ExactRows rows, {int? divider, int? active, int? pivot}) {
    final c = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Column(
        children: [
          for (final (i, row) in rows.indexed)
            Row(
              children: [
                for (final (j, value) in row.indexed) ...[
                  if (j == divider)
                    Container(width: 3, height: 52, color: c.primary),
                  Tooltip(
                    message: 'Row ${i + 1}, column ${j + 1}: $value',
                    child: Container(
                      width: 92,
                      height: 52,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: i == active && j == pivot
                            ? c.primaryContainer
                            : i == active
                            ? c.secondaryContainer
                            : c.surfaceContainerHighest,
                        border: Border.all(color: c.outlineVariant),
                      ),
                      child: Text(
                        value.toString(),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                ],
              ],
            ),
        ],
      ),
    );
  }
}

const _lineColors = [
  Color(0xff337dcc),
  Color(0xffea7743),
  Color(0xff8f55c7),
  Color(0xffb33a7b),
  Color(0xff008eaa),
  Color(0xffa88a20),
  Color(0xff96752d),
  Color(0xff707a8b),
];

class _SystemPainter extends CustomPainter {
  const _SystemPainter(this.study, this.colors);
  final MatrixElimination study;
  final ColorScheme colors;
  @override
  void paint(Canvas canvas, Size size) {
    final p = study.analysis.particular;
    final point = p == null
        ? null
        : Offset(MatrixStudy.approximate(p[0]), MatrixStudy.approximate(p[1]));
    final lines = <({double a, double b, double c, int index})>[];
    var bound = 1.0;
    if (point != null && point.isFinite)
      bound = math.max(bound, math.max(point.dx.abs(), point.dy.abs()));
    for (var i = 0; i < study.a.height; i++) {
      final a = study.a.rows[i][0],
          b = study.a.rows[i][1],
          c = study.rhs!.rows[i][0];
      final norm = math.sqrt(a * a + b * b);
      if (norm == 0) continue;
      final aa = a / norm, bb = b / norm, cc = c / norm;
      lines.add((a: aa, b: bb, c: cc, index: i));
      bound = math.max(bound, cc.abs());
    }
    bound *= 1.25;
    final center = size.center(Offset.zero);
    final scale = math.min(size.width, size.height) * .46 / bound;
    Offset screen(Offset p) => center + Offset(p.dx * scale, -p.dy * scale);
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = colors.surfaceContainerLow,
    );
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    final axes = Paint()
      ..color = colors.outline
      ..strokeWidth = 1;
    canvas.drawLine(Offset(0, center.dy), Offset(size.width, center.dy), axes);
    canvas.drawLine(Offset(center.dx, 0), Offset(center.dx, size.height), axes);
    // Each line uses its closest point to origin and a unit tangent.
    final reach = math.max(size.width, size.height) / scale * 2;
    for (final l in lines) {
      final origin = Offset(l.a * l.c, l.b * l.c);
      final d = Offset(-l.b, l.a) * reach;
      canvas.drawLine(
        screen(origin - d),
        screen(origin + d),
        Paint()
          ..color = _lineColors[l.index]
          ..strokeWidth = 2.5,
      );
    }
    if (point != null && point.isFinite)
      canvas.drawCircle(
        screen(point),
        5,
        Paint()..color = const Color(0xff279f62),
      );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _SystemPainter old) =>
      old.study != study || old.colors != colors;
}
