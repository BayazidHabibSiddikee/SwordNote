import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'locus_geometry_study.dart';
import 'experiment_snapshot.dart';
import 'experiment_save_action.dart';
import 'routh_stability_screen.dart';
import 'nyquist_criterion_screen.dart';
import 'frequency_response_study.dart';

class LocusGeometryScreen extends StatefulWidget {
  const LocusGeometryScreen({
    super.key,
    required this.source,
    required this.initial,
    this.onSave,
  });
  final String source;
  final LocusGeometryStudy initial;
  final Future<void> Function(ExperimentSnapshot)? onSave;
  @override
  State<LocusGeometryScreen> createState() => _LocusGeometryState();
}

class _LocusGeometryState extends State<LocusGeometryScreen> {
  late final _input = TextEditingController(text: widget.initial.request);
  LocusGeometryStudy? _study;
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
      final s = LocusGeometryStudy.parse(_input.text);
      _study = s;
      if (widget.onSave != null)
        _snapshot = ExperimentSnapshot.locusGeometry(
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
      appBar: AppBar(title: const Text('Root-locus geometry')),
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
            'Real-axis rules and asymptotes',
            style: theme.textTheme.titleLarge,
          ),
          const Text(
            'Abstract rational polynomials with explicitly supplied real factor roots (up to five poles, fewer zeros). Edit the factors, signed scale, gain or real-axis probe. The figure shows verified real segments and limiting directions, not a full complex trajectory.',
          ),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('geometry-locus-input'),
            controller: _input,
            minLines: 3,
            maxLines: 6,
            decoration: const InputDecoration(
              labelText: 'Locus geometry request',
              border: OutlineInputBorder(),
            ),
            onChanged: (_) => setState(() {
              _study = null;
              _snapshot = null;
              _error = null;
            }),
          ),
          FilledButton(
            key: const ValueKey('geometry-locus-calculate'),
            onPressed: () => setState(_calculate),
            child: const Text('Calculate geometry'),
          ),
          if (_error != null)
            Text(_error!, style: TextStyle(color: colors.error)),
          if (s == null) const Text('Recalculate before saving.'),
          if (s != null) ...[
            SelectableText('Reduced L₀(s) = (${s.n.text}) / (${s.d.text})'),
            Text(
              'Reduced poles: ${s.reducedPoles.join(", ")}; zeros: ${s.reducedZeros.isEmpty ? "none" : s.reducedZeros.join(", ")}',
            ),
            if (s.canceled.isNotEmpty)
              Text(
                'Common factors at ${s.canceled.join(", ")} removed from the reduced locus. These fixed roots remain in the original characteristic.',
                key: const ValueKey('geometry-locus-cancel'),
              ),
            Text(
              'Asymptote centroid: ${s.centroid}',
              key: const ValueKey('geometry-locus-centroid'),
            ),
            Text(
              'Angles: ${s.angles.map((a) => "$a°").join(", ")}',
              key: const ValueKey('geometry-locus-angles'),
            ),
            const Text(
              'Solid real segments: positive gain. Dashed rays: asymptotes only, not actual curves. × pole, ○ zero, diamond stationary point, dot probe. Coincident markers may overlap.',
            ),
            Semantics(
              label:
                  'Real-axis locus and asymptote figure, centroid ${s.centroid}, angles ${s.angles.join(", ")} degrees.',
              child: SizedBox(
                height: 250,
                child: CustomPaint(painter: _GeometryPainter(s, colors)),
              ),
            ),
            Text(
              'Positive-gain real-axis intervals',
              style: theme.textTheme.titleMedium,
            ),
            Text(
              s.scale.n.sign > 0
                  ? 'Positive scale: odd number of real poles and zeros to the right, with multiplicity.'
                  : 'Negative scale: even number of real poles and zeros to the right, with multiplicity.',
            ),
            for (final i in s.intervals)
              Text(
                '${i.label} · ${i.rightCount} to right · ${i.positiveGain ? "included" : "excluded"}',
              ),
            Text(
              'Stationary positive-gain points',
              style: theme.textTheme.titleMedium,
            ),
            SelectableText("D′N − DN′ = ${s.stationaryPolynomial.text}"),
            Text(
              '${s.stationary.length} isolated positive-gain stationary point(s)',
              key: const ValueKey('geometry-locus-stationary'),
            ),
            for (final p in s.stationary) ...[
              SelectableText('${p.location} · ${p.gainLabel} · ${p.kind}'),
              if (!p.exact)
                SelectableText(
                  'Exact isolating bracket: ${p.lower} < s < ${p.upper}',
                ),
            ],
            const Text(
              'Extrema refer to the scalar real-axis gain function; no branch identity or nonreal trajectory is inferred.',
            ),
            Text(
              'Real-axis probe s = ${s.probe}',
              style: theme.textTheme.titleMedium,
            ),
            SelectableText(
              s.probeLabel,
              key: const ValueKey('geometry-locus-probe'),
            ),
            if (s.probeOriginalUndefined)
              const Text(
                'Original denominator is zero at this probe; the reduced expression does not restore original definition.',
              ),
            Text(
              'Selected characteristic at K = ${s.gain}',
              style: theme.textTheme.titleMedium,
            ),
            SelectableText(s.rawCharacteristic.expression),
            Text(
              'Original left: ${s.originalCounts.left} · axis: ${s.originalCounts.axis} · right: ${s.originalCounts.right}',
              key: const ValueKey('geometry-locus-counts'),
            ),
            Text(
              'Reduced left: ${s.reducedCounts.left} · axis: ${s.reducedCounts.axis} · right: ${s.reducedCounts.right}',
            ),
            if (s.gain.isZero)
              const Text(
                'K=0 has zero external numerator; original characteristic roots are retained.',
              ),
            OutlinedButton(
              onPressed: () {
                final r = s.rawCharacteristic;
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
              child: const Text('Verify with Routh table'),
            ),
            OutlinedButton(
              onPressed: () {
                try {
                  final n = FrequencyResponseStudy.parse(s.nyquistRequest);
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => NyquistCriterionScreen(
                        source: s.nyquistRequest,
                        initial: n,
                        onSave: widget.onSave,
                      ),
                    ),
                  );
                } on FormatException catch (e) {
                  setState(() => _error = e.message);
                }
              },
              child: const Text('Compare Nyquist criterion'),
            ),
          ],
        ],
      ),
    );
  }
}

class _GeometryPainter extends CustomPainter {
  const _GeometryPainter(this.s, this.c);
  final LocusGeometryStudy s;
  final ColorScheme c;
  @override
  void paint(Canvas canvas, Size size) {
    if (size.width < 40 || size.height < 40) return;
    final vals = [
      0.0,
      locusNumber(s.centroid),
      locusNumber(s.probe),
      ...s.reducedPoles.map(locusNumber),
      ...s.reducedZeros.map(locusNumber),
      ...s.stationary.map((p) => locusNumber(p.midpoint)),
    ];
    final min = vals.reduce(math.min),
        max = vals.reduce(math.max),
        center = (min + max) / 2;
    final spread = math.max(max - min, 1e-8),
        scale = (size.width - 40) / spread * .8;
    final y = size.height / 2;
    double px(double x) => size.width / 2 + (x - center) * scale;
    final axis = Paint()
      ..color = c.outline
      ..strokeWidth = 1;
    final area = Rect.fromLTWH(8, 8, size.width - 16, size.height - 16);
    canvas.save();
    canvas.clipRect(area);
    canvas.drawLine(Offset(0, y), Offset(size.width, y), axis);
    canvas.drawLine(Offset(px(0), 0), Offset(px(0), size.height), axis);
    final segment = Paint()
      ..color = c.primary
      ..strokeWidth = 4;
    for (final i in s.intervals.where((i) => i.positiveGain)) {
      canvas.drawLine(
        Offset(i.lower == null ? 0 : px(locusNumber(i.lower!)), y),
        Offset(i.upper == null ? size.width : px(locusNumber(i.upper!)), y),
        segment,
      );
    }
    final pivot = Offset(px(locusNumber(s.centroid)), y);
    final ray = Paint()
      ..color = c.tertiary
      ..strokeWidth = 1.6;
    for (final a in s.angles) {
      final rad = locusNumber(a) * math.pi / 180,
          dir = Offset(math.cos(rad), -math.sin(rad));
      for (double t = 0; t < size.longestSide * 2; t += 12) {
        canvas.drawLine(pivot + dir * t, pivot + dir * (t + 6), ray);
      }
    }
    final mark = Paint()
      ..color = c.onSurface
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    for (final x in s.reducedPoles) {
      final p = Offset(px(locusNumber(x)), y);
      canvas.drawLine(p - const Offset(5, 5), p + const Offset(5, 5), mark);
      canvas.drawLine(p + const Offset(-5, 5), p + const Offset(5, -5), mark);
    }
    for (final x in s.reducedZeros) {
      canvas.drawCircle(Offset(px(locusNumber(x)), y), 5, mark);
    }
    for (final x in s.stationary) {
      final p = Offset(px(locusNumber(x.midpoint)), y);
      canvas.drawPath(
        Path()
          ..moveTo(p.dx, p.dy - 6)
          ..lineTo(p.dx + 6, p.dy)
          ..lineTo(p.dx, p.dy + 6)
          ..lineTo(p.dx - 6, p.dy)
          ..close(),
        mark,
      );
    }
    canvas.drawCircle(
      Offset(px(locusNumber(s.probe)), y + 10),
      3,
      Paint()..color = c.error,
    );
    canvas.restore();
    void label(String text, Offset p) {
      final t = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(color: c.onSurface, fontSize: 11),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      t.paint(
        canvas,
        Offset(p.dx.clamp(0.0, math.max(0, size.width - t.width)), p.dy),
      );
    }

    label('Re', Offset(size.width - 20, y + 14));
    label('Im', Offset(px(0) + 3, 10));
    label('0', Offset(px(0) + 3, y + 14));
  }

  @override
  bool shouldRepaint(covariant _GeometryPainter old) =>
      old.s != s || old.c != c;
}
