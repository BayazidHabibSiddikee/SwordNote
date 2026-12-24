import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'wave_superposition.dart';
import 'experiment_snapshot.dart';
import 'experiment_save_action.dart';

String _n(double value) => value == 0
    ? '0'
    : value.abs() < .001
    ? value.toStringAsExponential(4)
    : double.parse(value.toStringAsPrecision(6)).toString();

class WaveSuperpositionScreen extends StatefulWidget {
  const WaveSuperpositionScreen({
    super.key,
    required this.initial,
    this.source,
    this.initialFraction = 0,
    this.initialProbe = .125,
    this.onSave,
  });
  final WaveSuperposition initial;
  final String? source;
  final double initialFraction, initialProbe;
  final Future<void> Function(ExperimentSnapshot)? onSave;
  @override
  State<WaveSuperpositionScreen> createState() =>
      _WaveSuperpositionScreenState();
}

class _WaveSuperpositionScreenState extends State<WaveSuperpositionScreen>
    with SingleTickerProviderStateMixin {
  late final _a = TextEditingController(
    text: widget.initial.amplitudeA.toString(),
  );
  late final _b = TextEditingController(
    text: widget.initial.amplitudeB.toString(),
  );
  late final _lambda = TextEditingController(
    text: widget.initial.wavelength.toString(),
  );
  late final _f = TextEditingController(
    text: widget.initial.frequency.toString(),
  );
  late final _phase = TextEditingController(
    text: widget.initial.phaseDegrees.toString(),
  );
  late double _probe = widget.initialProbe;
  late WaveSuperposition? _study = widget.initial;
  late final _time =
      AnimationController(
          vsync: this,
          duration: const Duration(seconds: 4),
          value: widget.initialFraction,
        )
        ..addListener(() {
          if (mounted) setState(() {});
        })
        ..addStatusListener((_) {
          if (mounted) setState(() {});
        });
  @override
  void dispose() {
    _a.dispose();
    _b.dispose();
    _lambda.dispose();
    _f.dispose();
    _phase.dispose();
    _time.dispose();
    super.dispose();
  }

  void _seek(double f) {
    _time.stop();
    _time.value = f;
    setState(() {});
  }

  void _update() {
    _time.stop();
    setState(() {
      try {
        _study = WaveSuperposition(
          amplitudeA: double.parse(_a.text.trim()),
          amplitudeB: double.parse(_b.text.trim()),
          wavelength: double.parse(_lambda.text.trim()),
          frequency: double.parse(_f.text.trim()),
          phaseDegrees: double.parse(_phase.text.trim()),
        );
      } on FormatException {
        _study = null;
      }
    });
  }

  void _play() {
    if (_study == null) return;
    if (_time.isAnimating) {
      _time.stop();
    } else {
      if (_time.value == 1) _time.value = 0;
      _time.forward();
    }
    setState(() {});
  }

  ExperimentSnapshot _capture() {
    final study = _study;
    if (study == null) throw const FormatException('Invalid wave inputs.');
    _time.stop();
    setState(() {});
    return ExperimentSnapshot.waves(
      source: widget.source!,
      study: study,
      fraction: _time.value,
      probe: _probe,
    );
  }

  Widget _field(
    TextEditingController controller,
    String key,
    String label,
    String unit,
    double min,
    double max,
  ) {
    final v = double.tryParse(controller.text.trim());
    final amplitude = key == 'a' || key == 'b';
    final valid =
        v != null &&
        (amplitude
            ? WaveSuperposition.validAmplitude(v)
            : WaveSuperposition.valid(v, min, max));
    return TextField(
      controller: controller,
      key: ValueKey('waves-$key'),
      decoration: InputDecoration(
        labelText: label,
        suffixText: unit,
        errorText: valid
            ? null
            : amplitude
            ? 'Use 0 or 0.000001–10'
            : 'Use $min–$max',
      ),
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      onChanged: (_) => _update(),
    );
  }

  void _setPhase(double degrees) {
    _phase.text = degrees.toString();
    _update();
  }

  @override
  Widget build(BuildContext context) {
    final study = _study, s = study?.atFractions(_probe, _time.value);
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Wave superposition')),
      bottomNavigationBar: widget.source == null || widget.onSave == null
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: ExperimentSaveAction(
                  snapshot: null,
                  capture: study == null ? null : _capture,
                  onSave: widget.onSave!,
                ),
              ),
            ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Interference of two travelling waves',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const Text(
                    'y₁ = A₁ sin(2π(x/λ − ft))\ny₂ = A₂ sin(2π(x/λ − ft) + φ)\ny = y₁ + y₂',
                  ),
                  const Text(
                    'Two waves travel in +x with the same wavelength λ and frequency f. φ is the phase offset of wave 2.',
                  ),
                  const SizedBox(height: 12),
                  _field(_a, 'a', 'Amplitude A₁', 'cm', 0, 10),
                  const SizedBox(height: 8),
                  _field(_b, 'b', 'Amplitude A₂', 'cm', 0, 10),
                  const SizedBox(height: 8),
                  _field(_lambda, 'lambda', 'Common wavelength λ', 'm', .1, 20),
                  const SizedBox(height: 8),
                  _field(_f, 'frequency', 'Common frequency f', 'Hz', .1, 5),
                  const SizedBox(height: 8),
                  _field(_phase, 'phase', 'Phase offset φ', '°', 0, 360),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      for (final angle in [0.0, 90.0, 180.0, 270.0])
                        OutlinedButton(
                          key: ValueKey('waves-phase-${angle.toInt()}'),
                          onPressed: () => _setPhase(angle),
                          child: Text('${angle.toInt()}°'),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (study == null || s == null)
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Text(
                          'No valid results. Check the model inputs.',
                          key: ValueKey('waves-invalid'),
                        ),
                      ),
                    )
                  else ...[
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              study.interference,
                              key: const ValueKey('waves-interference'),
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            Text(
                              'Resultant amplitude: ${_n(study.resultantAmplitude)} cm',
                              key: const ValueKey('waves-amplitude'),
                              style: Theme.of(context).textTheme.headlineSmall,
                            ),
                            const Text(
                              'Amplitude is the maximum displacement of the resultant, not its value at every point.',
                            ),
                            Text(
                              'Period: ${_n(study.period)} s · speed: ${_n(study.speed)} m/s',
                              key: const ValueKey('waves-period-speed'),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Probe x = ${_n(s.x)} m; time = ${_n(s.time)} s',
                            ),
                            Text(
                              'Wave 1: ${_n(s.a)} cm; wave 2: ${_n(s.b)} cm',
                              key: const ValueKey('waves-components'),
                            ),
                            Text(
                              'Sum at probe: ${_n(s.sum)} cm',
                              key: const ValueKey('waves-sum'),
                            ),
                            const Text('Probe position'),
                            Slider(
                              key: const ValueKey('waves-probe'),
                              value: _probe,
                              label: '${_n(s.x)} m',
                              onChanged: (v) => setState(() => _probe = v),
                            ),
                            const Text('Time within one period'),
                            Slider(
                              key: const ValueKey('waves-fraction'),
                              value: _time.value,
                              label: '${_n(s.time)} s',
                              onChanged: _seek,
                            ),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                FilledButton.icon(
                                  key: const ValueKey('waves-play'),
                                  onPressed: _play,
                                  icon: Icon(
                                    _time.isAnimating
                                        ? Icons.pause
                                        : Icons.play_arrow,
                                  ),
                                  label: Text(
                                    _time.isAnimating ? 'Pause' : 'Play',
                                  ),
                                ),
                                OutlinedButton(
                                  onPressed: () => _seek(0),
                                  child: const Text('Reset time'),
                                ),
                              ],
                            ),
                            const Text(
                              'One model period plays in four real seconds. Editing inputs pauses the animation.',
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Displacement versus position',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const Text(
                      'Component 1 (long dashes), component 2 (dots), resultant (solid).',
                    ),
                    Text('Shared scale: ±${_n(wavePlotLimit(study))} cm'),
                    Semantics(
                      label:
                          'Wave 1 ${_n(s.a)} centimeters, wave 2 ${_n(s.b)} centimeters, sum ${_n(s.sum)} centimeters at the selected probe.',
                      child: SizedBox(
                        height: 220,
                        child: CustomPaint(
                          key: const ValueKey('waves-plot'),
                          painter: WaveSuperpositionPlot(
                            study,
                            _time.value,
                            _probe,
                            colors,
                          ),
                        ),
                      ),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('0 m'),
                        Text('${_n(study.wavelength)} m'),
                        Text('${_n(study.span)} m'),
                      ],
                    ),
                  ],
                  const SizedBox(height: 12),
                  const Text(
                    'Assumptions: linear superposition, constant amplitudes, same wavelength and frequency, fixed phase offset, same propagation direction. No attenuation, boundaries, energy/intensity or material-specific wave speed calculation. No sound is generated.',
                  ),
                  if (widget.source == null || widget.onSave == null)
                    const Text('Open from a notebook to save this study.'),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

double wavePlotLimit(WaveSuperposition study) =>
    study.amplitudeA + study.amplitudeB == 0
    ? 1.0
    : study.amplitudeA + study.amplitudeB;

class WaveSuperpositionPlot extends CustomPainter {
  const WaveSuperpositionPlot(
    this.study,
    this.fraction,
    this.probe,
    this.colors,
  );
  final WaveSuperposition study;
  final double fraction, probe;
  final ColorScheme colors;
  @override
  void paint(Canvas canvas, Size size) {
    final r = Rect.fromLTWH(8, 8, size.width - 16, size.height - 16);
    if (r.width <= 0 || r.height <= 0) return;
    final limit = wavePlotLimit(study);
    Offset map(double p, double y) =>
        Offset(r.left + p * r.width, r.center.dy - y / limit * r.height * .45);
    canvas.drawRect(r, Paint()..color = colors.surfaceContainerHighest);
    canvas.save();
    canvas.clipRect(r);
    canvas.drawLine(
      Offset(r.left, r.center.dy),
      Offset(r.right, r.center.dy),
      Paint()..color = colors.outlineVariant,
    );
    final paths = [Path(), Path(), Path()];
    for (var i = 0; i <= 200; i++) {
      final p = i / 200, s = study.atFractions(p, fraction);
      final values = [s.a, s.b, s.sum];
      for (var k = 0; k < 3; k++) {
        final point = map(p, values[k]);
        if (i == 0) {
          paths[k].moveTo(point.dx, point.dy);
        } else {
          paths[k].lineTo(point.dx, point.dy);
        }
      }
    }
    void dashed(Path path, Color color, double stride, double length) {
      final paint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2;
      for (final metric in path.computeMetrics()) {
        for (double d = 0; d < metric.length; d += stride) {
          canvas.drawPath(
            metric.extractPath(d, math.min(d + length, metric.length)),
            paint,
          );
        }
      }
    }

    // Draw the sum first; dashed traces remain visible when a component overlaps it.
    canvas.drawPath(
      paths[2],
      Paint()
        ..color = colors.primary
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5,
    );
    dashed(paths[0], colors.secondary, 16, 9);
    dashed(paths[1], colors.tertiary, 6, 2);
    final s = study.atFractions(probe, fraction), p = map(probe, s.sum);
    canvas.drawLine(
      Offset(p.dx, r.top),
      Offset(p.dx, r.bottom),
      Paint()..color = colors.outline,
    );
    canvas.drawCircle(p, 4.5, Paint()..color = colors.primary);
    canvas.restore();
    canvas.drawRect(
      r,
      Paint()
        ..color = colors.outline
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(covariant WaveSuperpositionPlot old) =>
      old.study != study ||
      old.fraction != fraction ||
      old.probe != probe ||
      old.colors != colors;
}
