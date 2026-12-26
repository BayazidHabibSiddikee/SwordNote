import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'difference_equation_study.dart';
import 'unit_circle_study.dart';
import 'unit_circle_screen.dart';
import 'vector_span_study.dart';
import 'z_transform_study.dart' show zNumber;
import 'experiment_snapshot.dart';
import 'experiment_save_action.dart';

class DifferenceEquationScreen extends StatefulWidget {
  const DifferenceEquationScreen({
    super.key,
    required this.source,
    required this.initial,
    this.onSave,
  });
  final String source;
  final DifferenceEquationStudy initial;
  final Future<void> Function(ExperimentSnapshot)? onSave;
  @override
  State<DifferenceEquationScreen> createState() => _DifferenceState();
}

class _DifferenceState extends State<DifferenceEquationScreen> {
  late final _input = TextEditingController(text: widget.initial.request);
  DifferenceEquationStudy? _study;
  ExperimentSnapshot? _snapshot;
  String? _error;
  int _series = 0;
  @override
  void initState() {
    super.initState();
    _calculate();
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _calculate() {
    _study = null;
    _snapshot = null;
    _error = null;
    try {
      final s = DifferenceEquationStudy.parse(_input.text);
      _study = s;
      if (widget.onSave != null)
        _snapshot = ExperimentSnapshot.differenceEquation(
          source: widget.source,
          study: s,
        );
    } on FormatException catch (e) {
      _study = null;
      _error = e.message;
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = _study, theme = Theme.of(context), colors = theme.colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Difference equations')),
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
            'Discrete recurrence and superposition',
            style: theme.textTheme.titleLarge,
          ),
          const Text(
            'Abstract causal scalar recurrence. a is the list of feedback coefficients in the equation, b the input coefficients starting at b₀. History is y[−1], y[−2], …; input before k=0 is zero. Edit coefficients and history, then verify exact samples.',
          ),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('difference-input'),
            controller: _input,
            minLines: 3,
            maxLines: 6,
            decoration: const InputDecoration(
              labelText: 'Difference equation request',
              border: OutlineInputBorder(),
            ),
            onChanged: (_) => setState(() {
              _study = null;
              _snapshot = null;
              _error = null;
            }),
          ),
          FilledButton(
            key: const ValueKey('difference-calculate'),
            onPressed: () => setState(_calculate),
            child: const Text('Calculate response'),
          ),
          if (_error != null)
            Text(_error!, style: TextStyle(color: colors.error)),
          if (s == null) const Text('Recalculate before saving.'),
          if (s != null) ...[
            Text(s.summary),
            SelectableText(s.equation),
            SelectableText('Characteristic polynomial: ${s.characteristic}'),
            OutlinedButton(
              key: const ValueKey('difference-unit-circle'),
              onPressed: () {
                try {
                  final u = UnitCircleStudy([
                    SpanFraction.one,
                    ...s.a.map((v) => SpanFraction.zero - v),
                  ]);
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => UnitCircleScreen(
                        source: u.request,
                        initial: u,
                        onSave: widget.onSave,
                      ),
                    ),
                  );
                } on FormatException catch (e) {
                  setState(() => _error = e.message);
                }
              },
              child: const Text('Classify characteristic roots'),
            ),

            Slider(
              key: const ValueKey('difference-slider'),
              value: s.index.toDouble(),
              min: 0,
              max: s.horizon.toDouble(),
              divisions: s.horizon,
              label: s.index.toString(),
              onChanged: (value) => setState(() {
                _input.text = s.withIndex(value.round()).request;
                _calculate();
              }),
            ),
            SelectableText(
              'k = ${s.index} · u = ${s.selected.input}',
              key: const ValueKey('difference-index'),
            ),
            SelectableText(
              'Total y = ${s.selected.total}',
              key: const ValueKey('difference-total'),
            ),
            SelectableText(
              'Zero-input = ${s.selected.zeroInput}; zero-state = ${s.selected.zeroState}',
              key: const ValueKey('difference-parts'),
            ),
            SelectableText(
              'Unit impulse response h[${s.index}] = ${s.selected.impulse}',
            ),
            const Text(
              'Superposition and zero-state convolution independently verified at every displayed index.',
            ),
            Wrap(
              spacing: 8,
              children: [
                for (final (i, label) in [
                  'Total',
                  'Zero-input',
                  'Zero-state',
                  'Unit impulse',
                  'Input',
                ].indexed)
                  ChoiceChip(
                    label: Text(label),
                    selected: _series == i,
                    onSelected: (_) => setState(() => _series = i),
                  ),
              ],
            ),
            const Text(
              'Stem heights are normalized to the maximum absolute value of the selected series; no interpolation between sample indices.',
            ),
            Semantics(
              label:
                  'Selected discrete series ${['Total', 'Zero-input', 'Zero-state', 'Unit impulse', 'Input'][_series]}, k=0…${s.horizon}.',
              child: SizedBox(
                height: 230,
                child: CustomPaint(
                  painter: _ResponsePainter(s, _series, colors),
                ),
              ),
            ),
            ExpansionTile(
              title: const Text('Exact response table'),
              children: [
                for (final p in s.steps)
                  SelectableText(
                    'k=${p.k} · u=${p.input}\nh=${p.impulse} · zero-input=${p.zeroInput}\nzero-state=${p.zeroState} · y=${p.total}',
                  ),
              ],
            ),
            Text(
              'Connection to the unilateral z-transform',
              style: theme.textTheme.titleMedium,
            ),
            const Text(
              'Let q=z⁻¹. The unilateral transform relation explicitly includes initial-history terms. The zero-state transfer is distinct from the total response.',
            ),
            SelectableText(
              s.transformRelation,
              key: const ValueKey('difference-transform'),
            ),
            SelectableText(s.transfer),
            if (s.canceled) ...[
              SelectableText(
                'Reduced zero-state expression: ${s.reducedTransfer}',
                key: const ValueKey('difference-canceled'),
              ),
              const Text(
                'Common factors can disappear from the zero-state expression without erasing a nonzero initial-condition response.',
              ),
            ],
            const Text(
              'These are formal power-series identities for causal sequences, not a bilateral convergence claim. Finite displayed samples alone do not establish infinite-time stability.',
            ),
          ],
        ],
      ),
    );
  }
}

class _ResponsePainter extends CustomPainter {
  const _ResponsePainter(this.s, this.series, this.colors);
  final DifferenceEquationStudy s;
  final int series;
  final ColorScheme colors;
  @override
  void paint(Canvas canvas, Size size) {
    final vals = s.steps
        .map(
          (p) => zNumber(switch (series) {
            1 => p.zeroInput,
            2 => p.zeroState,
            3 => p.impulse,
            4 => p.input,
            _ => p.total,
          }),
        )
        .toList();
    final largest = vals.fold(0.0, (a, b) => math.max(a, b.abs())),
        center = size.height / 2,
        dx = (size.width - 28) / s.horizon;
    final axis = Paint()
      ..color = colors.outline
      ..strokeWidth = 1;
    canvas.drawLine(Offset(8, center), Offset(size.width - 8, center), axis);
    if (!largest.isFinite) return;
    for (var i = 0; i < vals.length; i++) {
      final x = 14 + i * dx,
          y = largest == 0
              ? center
              : center - vals[i] / largest * (center - 25);
      final paint = Paint()
        ..color = (i == s.index ? colors.tertiary : colors.primary)
        ..strokeWidth = (i == s.index ? 3 : 1.5);
      canvas.drawLine(Offset(x, center), Offset(x, y), paint);
      canvas.drawCircle(Offset(x, y), i == s.index ? 4 : 2.5, paint);
    }
    void label(String text, Offset p) {
      final t = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(color: colors.onSurface, fontSize: 11),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      t.paint(
        canvas,
        Offset(p.dx.clamp(0.0, math.max(0, size.width - t.width)), p.dy),
      );
    }

    label('0', Offset(8, center + 6));
    label('${s.horizon}', Offset(size.width - 25, center + 6));
    label(
      'max |sample| ≈ ${largest.toStringAsPrecision(4)}',
      const Offset(8, 4),
    );
  }

  @override
  bool shouldRepaint(covariant _ResponsePainter old) =>
      old.s != s || old.series != series || old.colors != colors;
}
