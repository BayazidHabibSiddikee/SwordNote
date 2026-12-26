import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'experiment_save_action.dart';
import 'experiment_snapshot.dart';
import 'frequency_crossover_study.dart';
import 'frequency_response_study.dart';
import 'frequency_response_screen.dart';
import 'vector_span_study.dart';

String _n(double? x, {int precision = 6}) {
  if (x == null) return 'undefined';
  if (x == double.negativeInfinity) return '−∞';
  if (!x.isFinite) return 'outside numeric display';
  return x == 0 ? '0' : x.toStringAsPrecision(precision);
}

String bandwidthDescription(ResonanceAnalysis a) => switch (a.bandwidthStatus) {
  BandwidthStatus.finite =>
    'First DC-connected downward half-power cutoff: ω ≈ ${a.bandwidth!.interval.omega == 0 ? 'below numeric display' : _n(a.bandwidth!.interval.omega, precision: 12)} rad/s.',
  BandwidthStatus.undefinedDc =>
    'Conventional DC-referenced bandwidth undefined: DC is zero or has a pole.',
  BandwidthStatus.poleInterrupts => 'DC-connected half-power bandwidth withheld: a reduced frequency pole interrupts the passband before a finite downward cutoff.',
  BandwidthStatus.noFiniteCutoff => 'No finite downward half-power cutoff (global exact root classification); not a measured infinite bandwidth.',
};

class ResonanceScreen extends StatefulWidget {
  const ResonanceScreen({
    super.key,
    required this.source,
    required this.initial,
    this.onSave,
  });
  final String source;
  final FrequencyResponseStudy initial;
  final Future<void> Function(ExperimentSnapshot)? onSave;
  @override
  State<ResonanceScreen> createState() => _ResonanceState();
}

class _ResonanceState extends State<ResonanceScreen> {
  late final _input = TextEditingController(
    text: widget.initial.request.replaceFirst('Bode:', 'Resonance:'),
  );
  FrequencyResponseStudy? _study;
  ResonanceAnalysis? _analysis;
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
    _input.dispose();
    super.dispose();
  }

  void _invalidate() {
    _study = null;
    _analysis = null;
    _snapshot = null;
    _error = null;
    _dirty = true;
  }

  void _calculate() {
    _invalidate();
    _dirty = false;
    try {
      final s = FrequencyResponseStudy.parse(_input.text),
          a = ResonanceAnalysis.compute(s);
      s.samples;
      _study = s;
      _analysis = a;
      if (widget.onSave != null)
        _snapshot = ExperimentSnapshot.frequencyResponse(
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
    final s = _study,
        a = _analysis,
        c = Theme.of(context).colorScheme,
        title = Theme.of(context).textTheme.titleMedium;
    return Scaffold(
      appBar: AppBar(title: const Text('Resonance and bandwidth')),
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
            'Frequency extrema and half-power level',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const Text(
            'General proper real rational H(s). Use t = ω² and squared magnitude A(t)/B(t). Classify finite positive-frequency stationary points algebraically. Conventional bandwidth here is the first downward half-power crossing connected to a finite, nonzero DC gain.',
          ),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('resonance-input'),
            controller: _input,
            minLines: 3,
            maxLines: 6,
            decoration: const InputDecoration(
              labelText: 'Resonance request',
              border: OutlineInputBorder(),
            ),
            onChanged: (_) => setState(_invalidate),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            key: const ValueKey('resonance-calculate'),
            onPressed: () {
              FocusScope.of(context).unfocus();
              setState(_calculate);
            },
            icon: const Icon(Icons.calculate_outlined),
            label: const Text('Calculate extrema and bandwidth'),
          ),
          if (_dirty) const Text('Inputs changed. Recalculate before saving.'),
          if (_error != null) Text(_error!, style: TextStyle(color: c.error)),
          if (s != null && a != null) ...[
            const SizedBox(height: 12),
            SelectableText(
              'Reduced H(s)=(${s.reducedNumerator.text})/(${s.reducedDenominator.text})',
            ),
            if (s.canceled)
              const Text(
                'Exact cancellation: the results refer only to the reduced external transfer. Original expression singularities are kept separate.',
              ),
            SelectableText(
              'A(t) = ${a.a.text.replaceAll("s", "t")}\nB(t) = ${a.b.text.replaceAll("s", "t")}',
            ),
            SelectableText(
              'DC |H|² = ${a.dcSquared ?? "undefined (pole)"}; original DC ${s.originalDefinedAt(SpanFraction.zero) ? "defined" : "undefined"}',
              key: const ValueKey('resonance-dc'),
            ),
            SelectableText('High-frequency |H|² limit = ${a.infinitySquared}'),
            Text(
              a.unboundedGain
                  ? 'Unbounded reduced magnitude from a frequency-axis pole (including DC).'
                  : 'No reduced frequency-axis poles. Finite endpoint limits and stationary points are candidates; global maximum is not ranked from samples.',
              key: const ValueKey('resonance-poles'),
            ),
            const SizedBox(height: 10),
            if (s.samples.any((p) => p.response?.decibels.isFinite ?? false))
              Semantics(
                label: 'Log angular frequency gain plot; stationary and half-power markers',
                child: SizedBox(
                  height: 240,
                  width: double.infinity,
                  child: CustomPaint(
                    key: const ValueKey('resonance-plot'),
                    painter: _ResonancePainter(s, a, c),
                    child: const SizedBox.expand(),
                  ),
                ),
              )
            else
              const Text('No finite gain samples to draw.'),
            const Text(
              'Dashed horizontal line: DC-relative half-power level when defined. Isolated colored rings: approximate finite extrema and half-power roots, not extra samples. No line joins across a pole or log-magnitude zero.',
            ),
            const SizedBox(height: 12),
            Text('Stationary points', style: title),
            SelectableText(
              "S(t) = A'B − AB' = ${a.stationaryPolynomial.text.replaceAll('s', 't')}",
            ),
            Text(
              a.flat
                  ? 'Magnitude is constant wherever defined; no isolated stationary point.'
                  : '${a.extrema.length} isolated finite stationary point(s) in range; ${a.globalStationaryCount} globally (positive frequencies).',
              key: const ValueKey('resonance-stationary-count'),
            ),
            for (final (i, p) in a.extrema.indexed)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SelectableText(
                        '${p.kind.name}: ω ≈ ${_n(p.interval.omega, precision: 12)} rad/s; gain ≈ ${_n(p.gainDb)} dB',
                        key: ValueKey('resonance-extremum-$i'),
                      ),
                      if (p.zeroNotch)
                        const Text('Exact zero notch; gain is −∞ dB.'),
                      if (p.originalUndefined)
                        const Text(
                          'Original expression undefined at this root; reduced continuation only.',
                        ),
                      ExpansionTile(
                        title: const Text('Exact isolating interval (t)'),
                        children: [SelectableText(p.interval.label)],
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 10),
            Text('DC-relative half-power bandwidth', style: title),
            if (a.halfPowerPolynomial != null) ...[
              SelectableText(
                '2A(t)B(0) − A(0)B(t) = ${a.halfPowerPolynomial!.text.replaceAll("s", "t")} = 0',
              ),
              Text(
                '${a.halfPower.length} half-power root(s) in range; ${a.globalHalfPowerCount} globally.',
                key: const ValueKey('resonance-half-count'),
              ),
            ],
            SelectableText(
              bandwidthDescription(a),
              key: const ValueKey('resonance-bandwidth'),
              style: title,
            ),
            if (a.bandwidth != null)
              ExpansionTile(
                title: const Text('Certified global cutoff interval (t)'),
                children: [
                  SelectableText(a.bandwidth!.interval.label),
                  if (a.bandwidth!.originalUndefined)
                    const Text(
                      'Original expression undefined at this reduced cutoff.',
                    ),
                ],
              ),
            for (final (i, p) in a.halfPower.indexed)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SelectableText(
                        'ω ≈ ${_n(p.interval.omega, precision: 12)} rad/s · ${p.direction.label}',
                        key: ValueKey('resonance-half-$i'),
                      ),
                      if (p.originalUndefined)
                        const Text(
                          'Original expression undefined; reduced continuation only.',
                        ),
                      ExpansionTile(
                        title: const Text('Certified t interval'),
                        children: [SelectableText(p.interval.label)],
                      ),
                    ],
                  ),
                ),
              ),
            const Text(
              'Half power means exactly |H|² = |H(0)|²/2 (approximately −3.0103 dB relative to DC). A tangency need not terminate the passband. If gain rises again beyond the first downward crossing, the later region is distinct. The first global cutoff may lie outside the plotted range. Local extrema are not a certified global resonance maximum.',
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              key: const ValueKey('resonance-open-bode'),
              icon: const Icon(Icons.show_chart),
              label: const Text('Explore Bode frequency response'),
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => FrequencyResponseScreen(
                      source: s.request,
                      initial: s,
                      onSave: widget.onSave,
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 24),
          ],
        ],
      ),
    );
  }
}

class _ResonancePainter extends CustomPainter {
  _ResonancePainter(this.study, this.analysis, this.colors);
  final FrequencyResponseStudy study;
  final ResonanceAnalysis analysis;
  final ColorScheme colors;
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTRB(64, 12, size.width - 32, size.height - 42);
    if (rect.width <= 0 || rect.height <= 0) return;
    final data = study.samples
        .where((p) => p.response?.decibels.isFinite ?? false)
        .map((p) => p.response!.decibels)
        .toList();
    if (data.isEmpty) return;
    final threshold = analysis.dcSquared == null || analysis.dcSquared!.isZero
        ? null
        : ResonanceAnalysis.db(analysis.dcSquared!) -
              10 * math.log(2) / math.ln10;
    if (threshold != null && threshold.isFinite) data.add(threshold);
    for (final e in analysis.extrema)
      if (e.gainDb?.isFinite ?? false) data.add(e.gainDb!);
    var lo = data.reduce(math.min), hi = data.reduce(math.max);
    if (hi - lo < 1e-6) {
      lo -= 1;
      hi += 1;
    }
    final mn = math.log(study.samples.first.omega),
        mx = math.log(study.samples.last.omega);
    Offset xy(double w, double y) => Offset(
      rect.left + (math.log(w) - mn) / (mx - mn) * rect.width,
      rect.bottom - (y - lo) / (hi - lo) * rect.height,
    );
    void label(String s, Offset off, {bool center = false}) {
      final tp = TextPainter(
        text: TextSpan(
          text: s,
          style: TextStyle(fontSize: 10, color: colors.onSurface),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, center ? off - Offset(tp.width / 2, 0) : off);
    }

    final grid = Paint()
      ..color = colors.outlineVariant
      ..strokeWidth = 1;
    for (var i = 0; i <= 4; i++) {
      final y = lo + (hi - lo) * i / 4, p = xy(study.samples.first.omega, y);
      canvas.drawLine(p, Offset(rect.right, p.dy), grid);
      label(_n(y, precision: 3), Offset(0, p.dy - 5));
      final x = math.exp(mn + (mx - mn) * i / 4), q = xy(x, lo);
      canvas.drawLine(q, Offset(q.dx, rect.top), grid);
      label(_n(x, precision: 2), Offset(q.dx, rect.bottom + 4), center: true);
    }
    label(
      'ω (rad/s, log); gain dB',
      Offset(rect.center.dx, rect.bottom + 19),
      center: true,
    );
    canvas.save();
    canvas.clipRect(rect.inflate(1));
    final curve = Paint()
      ..color = colors.primary
      ..strokeWidth = 2;
    Offset? previous;
    for (final p in study.samples) {
      final gain = p.response?.decibels;
      if (gain == null || !gain.isFinite) {
        previous = null;
        continue;
      }
      final now = xy(p.omega, gain);
      if (previous != null && !p.breakBefore)
        canvas.drawLine(previous, now, curve);
      else
        canvas.drawCircle(now, 1.6, curve);
      previous = now;
    }
    if (threshold != null && threshold.isFinite) {
      final y = xy(study.samples.first.omega, threshold).dy,
          paint = Paint()
            ..color = colors.secondary
            ..strokeWidth = 1.5;
      for (var x = rect.left; x < rect.right; x += 8)
        canvas.drawLine(
          Offset(x, y),
          Offset(math.min(x + 4, rect.right), y),
          paint,
        );
      for (final h in analysis.halfPower)
        canvas.drawCircle(
          xy(h.interval.omega, threshold),
          4,
          Paint()
            ..color = colors.secondary
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
    }
    for (final e in analysis.extrema) {
      if (e.gainDb?.isFinite ?? false)
        canvas.drawCircle(
          xy(e.interval.omega, e.gainDb!),
          4,
          Paint()
            ..color = colors.tertiary
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ResonancePainter old) =>
      old.study != study || old.analysis != analysis || old.colors != colors;
}
