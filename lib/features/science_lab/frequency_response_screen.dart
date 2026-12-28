import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'experiment_save_action.dart';
import 'experiment_snapshot.dart';
import 'frequency_response_study.dart';
import 'frequency_crossover_study.dart';
import 'nyquist_screen.dart';
import 'resonance_screen.dart';
import 'margin_screen.dart';

String _display(double? v) {
  if (v == null) return 'undefined';
  if (v == double.negativeInfinity) return '−∞';
  if (!v.isFinite) return 'outside numeric display';
  if (v == 0) return '0';
  return v.toStringAsPrecision(6);
}

class FrequencyResponseScreen extends StatefulWidget {
  const FrequencyResponseScreen({
    super.key,
    required this.source,
    required this.initial,
    this.onSave,
  });
  final String source;
  final FrequencyResponseStudy initial;
  final Future<void> Function(ExperimentSnapshot)? onSave;
  @override
  State<FrequencyResponseScreen> createState() =>
      _FrequencyResponseScreenState();
}

class _FrequencyResponseScreenState extends State<FrequencyResponseScreen> {
  late final _input = TextEditingController(text: widget.initial.request);
  FrequencyResponseStudy? _study;
  ExperimentSnapshot? _snapshot;
  String? _error, _crossoverError;
  CrossoverAnalysis? _crossovers;
  bool _dirty = false, _unwrap = false;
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
    _snapshot = null;
    _dirty = true;
    _error = null;
    _crossovers = null;
    _crossoverError = null;
  }

  void _calculate() {
    _invalidate();
    _dirty = false;
    try {
      final s = FrequencyResponseStudy.parse(_input.text);
      s.samples;
      _study = s;
      try {
        _crossovers = CrossoverAnalysis.compute(s);
      } on FormatException catch (e) {
        _crossoverError = e.message;
      }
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
        c = Theme.of(context).colorScheme,
        title = Theme.of(context).textTheme.titleMedium;
    final r = s == null ? null : s.at(s.probe);
    final original = s == null ? null : s.originalDefinedAt(s.probe);
    return Scaffold(
      appBar: AppBar(title: const Text('Bode frequency response')),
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
            'Complex frequency response',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const Text(
            'Enter descending numerator and denominator coefficients (order 0–8). Frequencies are angular frequencies in rad/s; f = ω/(2π) Hz. Positive plot limits, optional zero-frequency probe. Integers, fractions and bounded decimals are exact.',
          ),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('bode-input'),
            controller: _input,
            minLines: 3,
            maxLines: 6,
            decoration: const InputDecoration(
              labelText: 'Bode request',
              border: OutlineInputBorder(),
            ),
            onChanged: (_) => setState(_invalidate),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            key: const ValueKey('bode-calculate'),
            onPressed: () {
              FocusScope.of(context).unfocus();
              setState(_calculate);
            },
            icon: const Icon(Icons.calculate_outlined),
            label: const Text('Calculate frequency response'),
          ),
          if (_dirty)
            const Text(
              'Inputs changed. Recalculate to update the plots and save.',
            ),
          if (_error != null) Text(_error!, style: TextStyle(color: c.error)),
          if (s != null) ...[
            const SizedBox(height: 16),
            SelectableText(
              'Original H(s) = (${s.numerator.text}) / (${s.denominator.text})',
            ),
            if (s.canceled) ...[
              SelectableText('Exact canceled factor: ${s.common.text}'),
              SelectableText(
                'Reduced H(s) = (${s.reducedNumerator.text}) / (${s.reducedDenominator.text})',
              ),
              const Text(
                'The curves describe the reduced external transfer, not internal stability. Original singularities may remain in an unreduced realization.',
              ),
            ],
            const SizedBox(height: 12),
            Text('Exact complex probe', style: title),
            SelectableText(
              'ω = ${s.probe} rad/s (≈ ${_display(FrequencyResponseStudy.number(s.probe) / (2 * math.pi))} Hz)',
            ),
            SelectableText(
              original == false
                  ? 'Original expression undefined at this frequency.'
                  : 'Original expression defined at this frequency.',
              key: const ValueKey('bode-original'),
            ),
            if (r == null)
              const SelectableText(
                'Reduced response undefined (pole).',
                key: ValueKey('bode-probe'),
              )
            else ...[
              SelectableText(
                'Reduced H(jω): real = ${r.real}; imaginary = ${r.imaginary}',
                key: const ValueKey('bode-probe'),
              ),
              SelectableText(
                'Magnitude ≈ ${r.magnitude == 0 && !r.isZero ? 'below numeric display' : _display(r.magnitude)}; gain ≈ ${_display(r.decibels)} dB; principal phase ≈ ${_display(r.phaseDegrees)}°',
                key: const ValueKey('bode-probe-summary'),
              ),
              if (r.isZero)
                const Text(
                  'Zero response: magnitude is zero, gain is −∞ dB and phase is undefined.',
                ),
            ],
            const SizedBox(height: 12),
            const Text(
              'An outlined red ring marks the exact probe when it lies within the visible finite curve range (principal phase only). The text above remains authoritative.',
            ),
            Text('Magnitude (dB)', style: title),
            _FrequencyChart(
              study: s,
              phase: false,
              unwrap: false,
              crossovers: _crossovers,
            ),
            Text('Phase (degrees)', style: title),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Sampled unwrapped phase'),
              value: _unwrap,
              onChanged: (v) => setState(() => _unwrap = v),
            ),
            _FrequencyChart(
              study: s,
              phase: true,
              unwrap: _unwrap,
              crossovers: _crossovers,
            ),
            Text(
              '${s.samples.where((p) => p.breakBefore).length} sample interval(s) contain a reduced pole or zero; lines are broken there.',
              key: const ValueKey('bode-breaks'),
            ),
            const Text(
              '121 log-spaced samples. Exact pole/zero interval detection prevents joining across singularities. Principal phase wraps at ±180°; sampled unwrapping restarts after gaps and may miss rapid between-sample rotation. Curves are approximate, not a crossover or stability-margin certificate.',
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              key: const ValueKey('open-margins'),
              icon: const Icon(Icons.calculate_outlined),
              label: const Text('Study gain and phase margins'),
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => MarginScreen(
                      source: s.request.replaceFirst('Bode:', 'Margins:'),
                      initial: s,
                      onSave: widget.onSave,
                    ),
                  ),
                );
              },
            ),
            OutlinedButton.icon(
              key: const ValueKey('open-resonance'),
              icon: const Icon(Icons.show_chart),
              label: const Text('Explore resonance and bandwidth'),
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => ResonanceScreen(
                      source: s.request.replaceFirst('Bode:', 'Resonance:'),
                      initial: s,
                      onSave: widget.onSave,
                    ),
                  ),
                );
              },
            ),
            OutlinedButton.icon(
              key: const ValueKey('open-nyquist'),
              icon: const Icon(Icons.show_chart),
              label: const Text('Explore Nyquist complex-plane plot'),
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => NyquistScreen(
                      source: s.request.replaceFirst('Bode:', 'Nyquist:'),
                      initial: s,
                      onSave: widget.onSave,
                    ),
                  ),
                );
              },
            ),
            Text('Crossover mathematics', style: title),
            const Text(
              'Exact algebra in t = ω² for positive frequencies. Unity gain means |H| = 1; a negative-real response has phase 180° modulo 360°. The chart markers locate isolated roots, including tangencies; they do not certify loop stability.',
            ),
            if (_crossoverError != null)
              Text(
                'Crossover analysis unavailable: $_crossoverError',
                key: const ValueKey('bode-cross-error'),
                style: TextStyle(color: c.error),
              ),
            if (_crossovers != null) _CrossoverDetails(analysis: _crossovers!),
            const SizedBox(height: 24),
          ],
        ],
      ),
    );
  }
}

class _CrossoverDetails extends StatelessWidget {
  const _CrossoverDetails({required this.analysis});
  final CrossoverAnalysis analysis;
  @override
  Widget build(BuildContext context) {
    final a = analysis;
    Widget entry(CrossoverPoint p, int i) => Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SelectableText(
              'ω ≈ ${p.interval.omega.toStringAsPrecision(12)} rad/s · multiplicity ${p.multiplicity}',
              key: ValueKey('bode-${p.kind.name}-$i'),
            ),
            Text(p.direction.label),
            if (p.kind == CrossoverKind.unityGain)
              Text(
                p.phaseDegrees == null
                    ? 'Principal phase estimate withheld.'
                    : 'Principal phase near root: ${_display(p.phaseDegrees)}°',
              )
            else
              Text(
                p.gainDb == null
                    ? 'Gain estimate withheld.'
                    : 'Gain near negative-real root: ${_display(p.gainDb)} dB',
              ),
            if (p.originalUndefined)
              const Text(
                'Original transfer is undefined here. This is a reduced external continuation only.',
              ),
            ExpansionTile(
              title: const Text('Certified t interval (ω²)'),
              children: [SelectableText(p.interval.label)],
            ),
          ],
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Unity gain: ${a.gainEverywhere ? 'all positive frequencies (reduced)' : '${a.gain.length} isolated point(s) in this range; ${a.globalUnityCount} globally'}',
          key: const ValueKey('bode-unity-count'),
        ),
        if (a.gainEverywhere)
          const Text(
            'Identically zero unity-gain equation: there is no isolated unity-gain point.',
          ),
        if (!a.gainEverywhere) ...[
          SelectableText(
            'Q(t) = ${a.gainPolynomial.text.replaceAll("s", "t")} = 0',
          ),
          for (final (i, p) in a.gain.indexed) entry(p, i),
        ],
        const SizedBox(height: 8),
        Text(
          'Negative-real phase: ${a.phaseRealEverywhere ? 'real-axis continuum case' : '${a.negativeReal.length} isolated point(s) in this range'}',
          key: const ValueKey('bode-phase-count'),
        ),
        if (a.phaseRealEverywhere)
          Text(a.realAxisDescription!)
        else ...[
          SelectableText(
            'I(t) = ${a.phasePolynomial.text.replaceAll("s", "t")} = 0; R(t) = ${a.realPolynomial.text.replaceAll("s", "t")} < 0',
          ),
          Text(
            'Excluded in range: ${a.positiveRealCount} positive-real point(s), ${a.undefinedPhaseCount} zero/pole point(s). Global nonzero real-axis candidates: ${a.globalPhaseCandidates} (not global negative-real count).',
          ),
          for (final (i, p) in a.negativeReal.indexed) entry(p, i),
        ],
        const Text(
          'Direction is the exact sign change of Q(t) for unity gain or I(t) for phase. Dotted markers mark approximate root frequencies, independent of sampled curves. Closely spaced roots may share printed decimals; certified intervals distinguish them. Near-root phase/gain values are numerical estimates, not certified margins. A general transfer is not necessarily a feedback loop. A finite viewport cannot establish no crossover outside it.',
        ),
      ],
    );
  }
}

class _FrequencyChart extends StatelessWidget {
  const _FrequencyChart({
    required this.study,
    required this.phase,
    required this.unwrap,
    required this.crossovers,
  });
  final FrequencyResponseStudy study;
  final bool phase, unwrap;
  final CrossoverAnalysis? crossovers;
  @override
  Widget build(BuildContext context) {
    final values = study.samples
        .map(
          (p) => phase
              ? (unwrap ? p.unwrappedPhase : p.response?.phaseDegrees)
              : p.response?.decibels,
        )
        .whereType<double>()
        .where((v) => v.isFinite)
        .toList();
    if (values.isEmpty)
      return const Text('No finite values in this plot range.');
    final c = Theme.of(context).colorScheme;
    return Semantics(
      label:
          '${phase ? 'Phase in degrees' : 'Magnitude in dB'} versus logarithmic angular frequency, rad/s',
      child: SizedBox(
        height: 210,
        width: double.infinity,
        child: CustomPaint(
          key: ValueKey(phase ? 'bode-phase-chart' : 'bode-gain-chart'),
          painter: _BodePainter(study, phase, unwrap, c, crossovers),
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}

class _BodePainter extends CustomPainter {
  _BodePainter(
    this.study,
    this.phase,
    this.unwrap,
    this.colors,
    this.crossovers,
  );
  final FrequencyResponseStudy study;
  final bool phase, unwrap;
  final ColorScheme colors;
  final CrossoverAnalysis? crossovers;
  double? _value(FrequencyPoint p) => phase
      ? (unwrap ? p.unwrappedPhase : p.response?.phaseDegrees)
      : p.response?.decibels;
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTRB(64, 12, size.width - 32, size.height - 40);
    if (rect.width <= 0 || rect.height <= 0) return;
    final vals = study.samples
        .map(_value)
        .whereType<double>()
        .where((v) => v.isFinite)
        .toList();
    if (vals.isEmpty) return;
    var lo = vals.reduce(math.min), hi = vals.reduce(math.max);
    if (!phase && (crossovers?.gain.isNotEmpty ?? false)) {
      lo = math.min(lo, 0);
      hi = math.max(hi, 0);
    }
    if (hi - lo < 1e-6) {
      lo -= 1;
      hi += 1;
    }
    final a = math.log(study.samples.first.omega),
        b = math.log(study.samples.last.omega);
    if (b <= a) return;
    final grid = Paint()
      ..color = colors.outlineVariant
      ..strokeWidth = 1;
    final line = Paint()
      ..color = (phase ? colors.tertiary : colors.primary)
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    void label(String s, Offset at, {bool center = false}) {
      final painter = TextPainter(
        text: TextSpan(
          text: s,
          style: TextStyle(color: colors.onSurface, fontSize: 10),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      painter.paint(canvas, center ? at - Offset(painter.width / 2, 0) : at);
    }

    Offset point(double w, double y) => Offset(
      rect.left + (math.log(w) - a) / (b - a) * rect.width,
      rect.bottom - (y - lo) / (hi - lo) * rect.height,
    );
    for (var i = 0; i <= 4; i++) {
      final y = lo + (hi - lo) * i / 4, p = point(study.samples.first.omega, y);
      canvas.drawLine(p, Offset(rect.right, p.dy), grid);
      label(y.toStringAsPrecision(3), Offset(0, p.dy - 6));
    }
    for (var i = 0; i <= 4; i++) {
      final w = math.exp(a + (b - a) * i / 4), p = point(w, lo);
      canvas.drawLine(p, Offset(p.dx, rect.top), grid);
      label(
        w.toStringAsPrecision(2),
        Offset(p.dx, rect.bottom + 5),
        center: true,
      );
    }
    label(
      'ω (rad/s, log scale)',
      Offset(rect.center.dx, rect.bottom + 20),
      center: true,
    );
    canvas.save();
    canvas.clipRect(rect.inflate(1));
    Offset? last;
    double? lastY;
    for (final p in study.samples) {
      final y = _value(p);
      if (y == null || !y.isFinite) {
        last = null;
        lastY = null;
        continue;
      }
      final now = point(p.omega, y);
      if (last != null &&
          !p.breakBefore &&
          !(phase && !unwrap && (y - lastY!).abs() > 180)) {
        canvas.drawLine(last, now, line);
      } else {
        canvas.drawCircle(now, 1.7, Paint()..color = line.color);
      }
      last = now;
      lastY = y;
    }
    final roots = phase ? crossovers?.negativeReal : crossovers?.gain;
    if (roots != null) {
      final marker = Paint()
        ..color = colors.secondary
        ..strokeWidth = 1.5;
      for (final root in roots) {
        final omega = root.interval.omega
            .clamp(study.samples.first.omega, study.samples.last.omega)
            .toDouble();
        final x = point(omega, lo).dx;
        for (var y = rect.top; y < rect.bottom; y += 8) {
          canvas.drawLine(
            Offset(x, y),
            Offset(x, math.min(y + 4, rect.bottom)),
            marker,
          );
        }
        if (!phase) canvas.drawCircle(point(omega, 0), 3, marker);
      }
    }
    final w = FrequencyResponseStudy.number(study.probe),
        r = study.at(study.probe);
    final v = phase ? r?.phaseDegrees : r?.decibels;
    // A principal phase marker cannot be placed on an unwrapped curve.
    if (!(phase && unwrap) &&
        w >= study.samples.first.omega &&
        w <= study.samples.last.omega &&
        v != null &&
        v.isFinite &&
        v >= lo &&
        v <= hi) {
      canvas.drawCircle(
        point(w, v),
        4,
        Paint()
          ..color = colors.error
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _BodePainter old) =>
      old.study != study ||
      old.phase != phase ||
      old.unwrap != unwrap ||
      old.colors != colors ||
      old.crossovers != crossovers;
}
