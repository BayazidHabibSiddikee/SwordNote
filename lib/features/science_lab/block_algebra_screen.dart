import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'block_algebra_study.dart';
import 'experiment_snapshot.dart';
import 'experiment_save_action.dart';
import 'transfer_response_screen.dart';
import 'routh_stability_study.dart';
import 'frequency_response_study.dart';
import 'routh_stability_screen.dart';
import 'frequency_response_screen.dart';

class BlockAlgebraScreen extends StatefulWidget {
  const BlockAlgebraScreen({
    super.key,
    required this.source,
    required this.initial,
    this.onSave,
  });
  final String source;
  final BlockAlgebraStudy initial;
  final Future<void> Function(ExperimentSnapshot)? onSave;
  @override
  State<BlockAlgebraScreen> createState() => _BlockAlgebraScreenState();
}

class _BlockAlgebraScreenState extends State<BlockAlgebraScreen> {
  late final _g = TextEditingController(text: widget.initial.g.literal);
  late final _h = TextEditingController(text: widget.initial.h.literal);
  late final _probe = TextEditingController(
    text: widget.initial.probe.toString(),
  );
  late BlockConnection _mode = widget.initial.connection;
  BlockAlgebraStudy? _study;
  ExperimentSnapshot? _snapshot;
  String? _error;
  bool _dirty = false;
  @override
  void initState() {
    super.initState();
    _calculate();
  }

  @override
  void dispose() {
    _g.dispose();
    _h.dispose();
    _probe.dispose();
    super.dispose();
  }

  void _invalidate() {
    _study = null;
    _snapshot = null;
    _error = null;
    _dirty = true;
  }

  void _calculate() {
    _invalidate();
    _dirty = false;
    try {
      final s = BlockAlgebraStudy.parse(
        'Block: ${_mode.name} ${_g.text}; ${_h.text}; probe=${_probe.text}',
      );
      s.reducedDenominator;
      s.reducedNumerator;
      _study = s;
      if (widget.onSave != null)
        _snapshot = ExperimentSnapshot.blockAlgebra(
          source: widget.source,
          study: s,
        );
    } on FormatException catch (e) {
      _error = e.message;
    }
  }

  Widget _field(TextEditingController c, String label, String key) => TextField(
    key: ValueKey(key),
    controller: c,
    minLines: 1,
    maxLines: 4,
    decoration: InputDecoration(
      labelText: label,
      border: const OutlineInputBorder(),
    ),
    onChanged: (_) => setState(_invalidate),
  );
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme,
        title = Theme.of(context).textTheme.titleMedium;
    final s = _study, lesson = s?.responseLesson;
    return Scaffold(
      appBar: AppBar(title: const Text('Block-diagram algebra')),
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
            'Combine two transfer blocks',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const Text(
            'Proper rational transfer blocks G(s), H(s), order 0–4, descending coefficient lists. The result may be order 8. Static gains use [gain]/[1]; no physical controller is connected.',
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<BlockConnection>(
            key: const ValueKey('block-mode'),
            initialValue: _mode,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Connection'),
            items: BlockConnection.values
                .map((m) => DropdownMenuItem(value: m, child: Text(m.label)))
                .toList(),
            onChanged: (v) {
              if (v != null)
                setState(() {
                  _mode = v;
                  _invalidate();
                });
            },
          ),
          const SizedBox(height: 12),
          _field(_g, 'Block G: numerator / denominator', 'block-g'),
          const SizedBox(height: 12),
          _field(_h, 'Block H: numerator / denominator', 'block-h'),
          const SizedBox(height: 12),
          _field(_probe, 'Exact real probe s', 'block-probe'),
          const SizedBox(height: 12),
          FilledButton.icon(
            key: const ValueKey('block-calculate'),
            onPressed: () {
              FocusScope.of(context).unfocus();
              setState(_calculate);
            },
            icon: const Icon(Icons.calculate_outlined),
            label: const Text('Combine blocks'),
          ),
          if (_dirty)
            const Text(
              'Inputs changed. Combine again to update the algebra and save.',
            ),
          if (_error != null) Text(_error!, style: TextStyle(color: c.error)),
          const SizedBox(height: 12),
          Text(_mode.label, style: title),
          Semantics(
            label: '${_mode.label} topology: ${_mode.formula}',
            child: SizedBox(
              height: 185,
              child: CustomPaint(
                key: const ValueKey('block-diagram'),
                painter: _BlockPainter(_mode, c),
                child: const SizedBox.expand(),
              ),
            ),
          ),
          if (s != null) ...[
            const SizedBox(height: 16),
            OutlinedButton.icon(
              key: const ValueKey('open-block-bode'),
              icon: const Icon(Icons.show_chart),
              label: const Text('Bode plots of original transfer'),
              onPressed: () {
                try {
                  final study = FrequencyResponseStudy.parse(
                    'Bode: ${s.rawNumerator.literal} / ${s.rawDenominator.literal}; min=0.01; max=100; probe=1',
                  );
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => FrequencyResponseScreen(
                        source: study.request,
                        initial: study,
                        onSave: widget.onSave,
                      ),
                    ),
                  );
                } on FormatException catch (e) {
                  ScaffoldMessenger.of(context)
                      .showSnackBar(SnackBar(content: Text(e.message)));
                }
              },
            ),
            OutlinedButton.icon(
              key: const ValueKey('open-original-routh'),
              icon: const Icon(Icons.table_chart_outlined),
              label: const Text('Routh table of original denominator'),
              onPressed: s.rawDenominator.degree < 1
                  ? null
                  : () {
                      try {
                        final study = RouthStabilityStudy.fromPolynomial(
                          s.rawDenominator,
                        );
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => RouthStabilityScreen(
                              source: study.request,
                              initial: study,
                              onSave: widget.onSave,
                            ),
                          ),
                        );
                      } on FormatException catch (e) {
                        ScaffoldMessenger.of(context)
                            .showSnackBar(SnackBar(content: Text(e.message)));
                      }
                    },
            ),
            if (s.canceled && s.reducedDenominator.degree > 0)
              OutlinedButton.icon(
                key: const ValueKey('open-reduced-routh'),
                icon: const Icon(Icons.table_chart_outlined),
                label: const Text(
                  'Routh table of reduced external denominator',
                ),
                onPressed: () {
                  try {
                    final study = RouthStabilityStudy.fromPolynomial(
                      s.reducedDenominator,
                    );
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => RouthStabilityScreen(
                          source: study.request,
                          initial: study,
                          onSave: widget.onSave,
                        ),
                      ),
                    );
                  } on FormatException catch (e) {
                    ScaffoldMessenger.of(context)
                        .showSnackBar(SnackBar(content: Text(e.message)));
                  }
                },
              ),
            Text('Exact signal and polynomial algebra', style: title),
            SelectableText('G(s) = ${s.g.text}\nH(s) = ${s.h.text}'),
            SelectableText(
              s.signalEquation,
              key: const ValueKey('block-signal'),
            ),
            SelectableText(
              'Y/R = ${s.connection.formula} = ${s.substitution}',
              key: const ValueKey('block-formula'),
            ),
            SelectableText('D_G D_H = ${s.productDen.text}'),
            if (s.connection == BlockConnection.series || s.connection.feedback)
              SelectableText('N_G N_H = ${s.productNum.text}'),
            if (s.connection != BlockConnection.series)
              SelectableText('N_G D_H = ${s.crossG.text}'),
            if (s.connection == BlockConnection.parallel)
              SelectableText('N_H D_G = ${s.crossH.text}'),
            Text(
              s.connection.feedback
                  ? 'Unreduced characteristic polynomial'
                  : 'Unreduced combined denominator',
              style: title,
            ),
            SelectableText(
              s.rawDenominator.text,
              key: const ValueKey('block-characteristic'),
            ),
            SelectableText(
              'Unreduced: ${s.rawTransfer}',
              key: const ValueKey('block-raw'),
            ),
            if (s.canceled)
              SelectableText(
                'Exact common factor: ${s.common.text}',
                key: const ValueKey('block-cancellation'),
              ),
            SelectableText(
              'Monic reduced: ${s.reducedTransfer}',
              key: const ValueKey('block-reduced'),
            ),
            SelectableText(
              'Order: ${s.rawDenominator.degree} → ${s.reducedDenominator.degree}; DC gain: ${s.dcGain ?? "undefined"}',
            ),
            if (s.canceled)
              const Text(
                'The reduced external transfer removes exact common factors. Hidden internal modes may remain. Stability of the reduced transfer is not proof of internal stability.',
              ),
            const SizedBox(height: 12),
            Text('Pole checks (orders 0–2 only)', style: title),
            if (s.originalPoles != null)
              SelectableText(
                'Unreduced roots: ${s.originalPoles!.poles.isEmpty ? "none" : s.originalPoles!.poles.map((p) => p.expression).join(", ")} · ${s.originalPoles!.stabilityLabel}',
              )
            else
              const Text('Unreduced order > 2: stability not determined here.'),
            if (s.externalPoles != null)
              SelectableText(
                'External poles: ${s.externalPoles!.poles.isEmpty ? "none" : s.externalPoles!.poles.map((p) => p.expression).join(", ")} · ${s.externalPoles!.stabilityLabel == "Asymptotically stable" ? "BIBO stable" : "not BIBO stable"}',
              )
            else
              const Text(
                'Reduced order > 2: external stability not determined here.',
              ),
            const Text(
              'Unreduced denominator roots are candidate modes of the given-denominator model; no claim about unshown physical realizations.',
            ),
            const SizedBox(height: 12),
            Text('Exact substitution check at s = ${s.probe}', style: title),
            SelectableText(
              'G(s) = ${s.gAt ?? "undefined"}; H(s) = ${s.hAt ?? "undefined"}',
            ),
            SelectableText(
              'Direct composition = ${s.directAt ?? "undefined"}; reduced expression = ${s.reducedAt ?? "undefined"}',
              key: const ValueKey('block-probe-result'),
            ),
            Text(
              s.probeVerified
                  ? 'Exact values agree.'
                  : s.directAt == null && s.reducedAt != null
                  ? 'Direct block substitution undefined; the equivalent rational expression has a finite value at this point.'
                  : 'No direct comparison at this singular point.',
            ),
            if (lesson != null)
              OutlinedButton.icon(
                key: const ValueKey('open-block-response'),
                icon: const Icon(Icons.show_chart),
                label: const Text('Open equivalent transfer response'),
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => TransferResponseScreen(
                        source: lesson.request,
                        initial: lesson,
                        onSave: widget.onSave,
                      ),
                    ),
                  );
                },
              )
            else
              const Text(
                'The response workbench currently accepts only exact representable strictly proper original order 1–2. No higher-order or reduced-only substitution is made.',
              ),
          ],
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

class _BlockPainter extends CustomPainter {
  const _BlockPainter(this.mode, this.c);
  final BlockConnection mode;
  final ColorScheme c;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = c.surfaceContainerLow);
    const w = 320.0, h = 180.0;
    final k = math.min(size.width / w, size.height / h);
    canvas.save();
    canvas.translate((size.width - w * k) / 2, (size.height - h * k) / 2);
    canvas.scale(k);
    final pen = Paint()
      ..color = c.onSurface
      ..strokeWidth = 1.7
      ..style = PaintingStyle.stroke;
    void label(String txt, Offset p, {double font = 13}) {
      final t = TextPainter(
        text: TextSpan(
          text: txt,
          style: TextStyle(fontSize: font, color: c.onSurface),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      t.paint(canvas, p - Offset(t.width / 2, t.height / 2));
    }

    void wire(List<Offset> points, {bool arrow = true}) {
      final path = Path()..moveTo(points.first.dx, points.first.dy);
      for (final p in points.skip(1)) path.lineTo(p.dx, p.dy);
      canvas.drawPath(path, pen);
      if (arrow) {
        final end = points.last,
            prev = points[points.length - 2],
            v = end - prev,
            angle = math.atan2(v.dy, v.dx);
        final a = end - Offset(math.cos(angle - .5), math.sin(angle - .5)) * 7;
        final b = end - Offset(math.cos(angle + .5), math.sin(angle + .5)) * 7;
        canvas.drawPath(
          Path()
            ..moveTo(a.dx, a.dy)
            ..lineTo(end.dx, end.dy)
            ..lineTo(b.dx, b.dy),
          pen,
        );
      }
    }

    void box(Rect r, String name) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(r, const Radius.circular(5)),
        Paint()..color = c.primaryContainer,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(r, const Radius.circular(5)),
        pen,
      );
      label(name, r.center, font: 15);
    }

    void sum(Offset p) {
      canvas.drawCircle(p, 14, Paint()..color = c.surface);
      canvas.drawCircle(p, 14, pen);
      label('Σ', p);
    }

    void node(Offset p) =>
        canvas.drawCircle(p, 3, Paint()..color = c.onSurface);
    if (mode == BlockConnection.series) {
      box(const Rect.fromLTWH(65, 68, 72, 44), 'G(s)');
      box(const Rect.fromLTWH(186, 68, 72, 44), 'H(s)');
      wire(const [Offset(12, 90), Offset(65, 90)]);
      wire(const [Offset(137, 90), Offset(186, 90)]);
      wire(const [Offset(258, 90), Offset(308, 90)]);
      label('R', const Offset(18, 77));
      label('Y', const Offset(301, 77));
    } else if (mode == BlockConnection.parallel) {
      box(const Rect.fromLTWH(92, 23, 80, 44), 'G(s)');
      box(const Rect.fromLTWH(92, 113, 80, 44), 'H(s)');
      wire(const [Offset(12, 90), Offset(45, 90)], arrow: false);
      node(const Offset(45, 90));
      wire(const [Offset(45, 90), Offset(45, 45), Offset(92, 45)]);
      wire(const [Offset(45, 90), Offset(45, 135), Offset(92, 135)]);
      wire(const [Offset(172, 45), Offset(240, 45), Offset(240, 76)]);
      wire(const [Offset(172, 135), Offset(240, 135), Offset(240, 104)]);
      sum(const Offset(240, 90));
      wire(const [Offset(254, 90), Offset(308, 90)]);
      label('+', const Offset(251, 69));
      label('+', const Offset(251, 111));
      label('R', const Offset(18, 77));
      label('Y', const Offset(302, 77));
    } else {
      sum(const Offset(60, 56));
      box(const Rect.fromLTWH(124, 34, 72, 44), 'G(s)');
      box(const Rect.fromLTWH(111, 120, 74, 38), 'H(s)');
      wire(const [Offset(9, 56), Offset(46, 56)]);
      wire(const [Offset(74, 56), Offset(124, 56)]);
      wire(const [Offset(196, 56), Offset(308, 56)]);
      node(const Offset(252, 56));
      wire(const [Offset(252, 56), Offset(252, 139), Offset(185, 139)]);
      wire(const [Offset(111, 139), Offset(60, 139), Offset(60, 70)]);
      label('R', const Offset(15, 42));
      label('E', const Offset(98, 42));
      label('Y', const Offset(300, 42));
      label('+', const Offset(45, 40));
      label(mode == BlockConnection.negative ? '−' : '+', const Offset(74, 80));
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _BlockPainter old) =>
      old.mode != mode || old.c != c;
}
