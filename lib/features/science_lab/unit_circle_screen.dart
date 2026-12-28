import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'unit_circle_study.dart';
import 'routh_stability_screen.dart';
import 'experiment_snapshot.dart';
import 'experiment_save_action.dart';

class UnitCircleScreen extends StatefulWidget {
  const UnitCircleScreen({
    super.key,
    required this.source,
    required this.initial,
    this.onSave,
  });
  final String source;
  final UnitCircleStudy initial;
  final Future<void> Function(ExperimentSnapshot)? onSave;
  @override
  State<UnitCircleScreen> createState() => _UnitCircleState();
}

class _UnitCircleState extends State<UnitCircleScreen> {
  late final _input = TextEditingController(text: widget.initial.request);
  UnitCircleStudy? _study;
  ExperimentSnapshot? _snapshot;
  String? _error;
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
      final s = UnitCircleStudy.parse(_input.text);
      _study = s;
      if (widget.onSave != null)
        _snapshot = ExperimentSnapshot.unitCircle(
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
      appBar: AppBar(title: const Text('Unit-circle stability')),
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
            'Schur stability and exact root counts',
            style: theme.textTheme.titleLarge,
          ),
          const Text(
            'Abstract real polynomial P(z), degree 0–8. Strict Schur means all roots lie inside the unit disk. Counts include multiplicity, not simulated pole locations.',
          ),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('unit-circle-input'),
            controller: _input,
            minLines: 2,
            maxLines: 5,
            decoration: const InputDecoration(
              labelText: 'Schur polynomial request',
              border: OutlineInputBorder(),
            ),
            onChanged: (_) => setState(() {
              _study = null;
              _snapshot = null;
              _error = null;
            }),
          ),
          FilledButton(
            key: const ValueKey('unit-circle-calculate'),
            onPressed: () => setState(_calculate),
            child: const Text('Classify roots'),
          ),
          if (_error != null)
            Text(_error!, style: TextStyle(color: colors.error)),
          if (s == null) const Text('Recalculate before saving.'),
          if (s != null) ...[
            SelectableText(s.expression),
            Text(
              s.counts.classification,
              key: const ValueKey('unit-circle-classification'),
            ),
            Text(
              'Inside: ${s.counts.inside} · on: ${s.counts.boundary} · outside: ${s.counts.outside}',
              key: const ValueKey('unit-circle-counts'),
            ),
            const Text(
              'Shaded disk / ring / exterior identify regions; bars show exact region counts. Only the algebraically verified points −1, 0, +1 are marked, never invented root locations.',
            ),
            Semantics(
              label:
                  'Unit disk: ${s.counts.inside} interior roots, ${s.counts.boundary} circle roots, ${s.counts.outside} exterior roots.',
              child: SizedBox(
                height: 255,
                child: CustomPaint(painter: _UnitCirclePainter(s, colors)),
              ),
            ),
            Text(
              'At z=−1: ${s.counts.minusOne}; z=1: ${s.counts.plusOne}; z=0: ${s.counts.zero} (multiplicities).',
              key: const ValueKey('unit-circle-special'),
            ),
            Text(
              'Exact projective mapping',
              style: theme.textTheme.titleMedium,
            ),
            const Text(
              'Remove (z+1) factors before z=(1+s)/(1−s); z=−1 maps to infinity. For the residual degree m, F(s)=(1−s)^m P_residual((1+s)/(1−s)). Left half-plane maps to interior, imaginary axis to the circle and right half-plane to exterior.',
            ),
            SelectableText(
              'Residual: ${s.negative.residual.coefficients.join(", ")} (descending z coefficients)',
            ),
            SelectableText(
              'F(s) = ${s.mapped.text}',
              key: const ValueKey('unit-circle-mapped'),
            ),
            if (s.routh != null)
              OutlinedButton(
                onPressed: () {
                  final r = s.routh!;
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => RouthStabilityScreen(
                        source: r.request,
                        initial: r,
                        onSave: widget.onSave,
                      ),
                    ),
                  );
                },
                child: const Text('Inspect mapped Routh table'),
              )
            else
              const Text(
                'Mapped polynomial is nonzero constant: no finite mapped roots.',
              ),
            Text(
              'Independent strict Schur reduction',
              style: theme.textTheme.titleMedium,
            ),
            const Text(
              'Normalize to monic. At degree n, require |constant| < |leading|. If it passes, reduce (leading·P − constant·reverse(P))/z, then normalize again. Equality or failure is not by itself a boundary/outside count.',
            ),
            if (s.rows.isEmpty)
              const Text('Nonzero constant: vacuous strict test.'),
            for (final row in s.rows)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SelectableText(
                        'Degree ${row.degree}: [${row.coefficients.join(", ")}]',
                      ),
                      Text(
                        '|${row.constant}| ${row.passes ? "<" : "≥"} |${row.lead}| · ${row.passes ? "pass" : "strict test fails"}',
                      ),
                    ],
                  ),
                ),
              ),
            const Text(
              'Exact Schur and mapped Routh classifications agree. This is polynomial mathematics, not a claim about arbitrary realizations or bilateral sequence convergence.',
            ),
          ],
        ],
      ),
    );
  }
}

class _UnitCirclePainter extends CustomPainter {
  const _UnitCirclePainter(this.s, this.colors);
  final UnitCircleStudy s;
  final ColorScheme colors;
  @override
  void paint(Canvas canvas, Size size) {
    if (size.width < 40) return;
    const chartHeight = 145.0;
    final o = Offset(size.width / 2, chartHeight / 2),
        r = math.min(size.width / 3, chartHeight / 2 - 14);
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, chartHeight),
      Paint()..color = colors.error.withValues(alpha: .07),
    );
    canvas.drawCircle(
      o,
      r,
      Paint()..color = colors.primary.withValues(alpha: .20),
    );
    final axis = Paint()
      ..color = colors.outline
      ..strokeWidth = 1;
    canvas.drawLine(Offset(0, o.dy), Offset(size.width, o.dy), axis);
    canvas.drawLine(Offset(o.dx, 0), Offset(o.dx, chartHeight), axis);
    canvas.drawCircle(
      o,
      r,
      Paint()
        ..color = colors.tertiary
        ..strokeWidth = 2
        ..style = PaintingStyle.stroke,
    );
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

    label('−1', o - Offset(r + 9, -8));
    label('0', o + const Offset(3, 8));
    label('+1', o + Offset(r - 5, 8));
    label('Im', Offset(o.dx + 4, 4));
    label('Re', Offset(size.width - 20, o.dy + 4));
    for (final (x, count) in [
      (-1, s.counts.minusOne),
      (0, s.counts.zero),
      (1, s.counts.plusOne),
    ]) {
      if (count == 0) continue;
      final p = o + Offset(x * r, 0);
      canvas.drawCircle(p, 4, Paint()..color = colors.onSurface);
      label('×$count', p + const Offset(3, -18));
    }
    final bars = [
      ('Inside', s.counts.inside, colors.primary),
      ('On circle', s.counts.boundary, colors.tertiary),
      ('Outside', s.counts.outside, colors.error),
    ];
    for (final (i, (name, count, color)) in bars.indexed) {
      final y = chartHeight + 9 + i * 31.0, w = math.max(0.0, size.width - 90);
      label('$name $count', Offset(2, y));
      canvas.drawRect(
        Rect.fromLTWH(83, y, w * count / math.max(1, s.degree), 12),
        Paint()..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _UnitCirclePainter old) =>
      old.s != s || old.colors != colors;
}
