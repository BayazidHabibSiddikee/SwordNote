import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'thermal_study.dart';
import 'experiment_snapshot.dart';
import 'experiment_save_action.dart';

String _n(double value) => value == 0
    ? '0'
    : value.abs() < .001 || value.abs() >= 1e6
    ? value.toStringAsExponential(4)
    : double.parse(value.toStringAsPrecision(6)).toString();

class ThermalStudyScreen extends StatefulWidget {
  const ThermalStudyScreen({
    super.key,
    required this.initial,
    this.source,
    this.initialFraction = 0,
    this.onSave,
  });
  final ThermalStudy initial;
  final String? source;
  final double initialFraction;
  final Future<void> Function(ExperimentSnapshot)? onSave;
  @override
  State<ThermalStudyScreen> createState() => _ThermalStudyScreenState();
}

class _ThermalStudyScreenState extends State<ThermalStudyScreen>
    with SingleTickerProviderStateMixin {
  late final _initial = TextEditingController(
    text: widget.initial.initialTemperature.toString(),
  );
  late final _ambient = TextEditingController(
    text: widget.initial.ambientTemperature.toString(),
  );
  late final _rate = TextEditingController(
    text: widget.initial.rateConstant.toString(),
  );
  late final _duration = TextEditingController(
    text: widget.initial.duration.toString(),
  );
  late ThermalStudy? _study = widget.initial;
  late final _time =
      AnimationController(
          vsync: this,
          duration: const Duration(seconds: 6),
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
    _initial.dispose();
    _ambient.dispose();
    _rate.dispose();
    _duration.dispose();
    _time.dispose();
    super.dispose();
  }

  void _seek(double f) {
    _time.stop();
    _time.value = f;
    setState(() {});
  }

  void _update() {
    _seek(0);
    setState(() {
      try {
        _study = ThermalStudy(
          initialTemperature: double.parse(_initial.text.trim()),
          ambientTemperature: double.parse(_ambient.text.trim()),
          rateConstant: double.parse(_rate.text.trim()),
          duration: double.parse(_duration.text.trim()),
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
    if (study == null) throw const FormatException('Invalid thermal inputs.');
    _time.stop();
    setState(() {});
    return ExperimentSnapshot.thermal(
      source: widget.source!,
      study: study,
      fraction: _time.value,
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
    final value = double.tryParse(controller.text.trim());
    final valid = value != null && ThermalStudy.valid(value, min, max);
    return TextField(
      controller: controller,
      key: ValueKey('thermal-$key'),
      decoration: InputDecoration(
        labelText: label,
        suffixText: unit,
        errorText: valid ? null : 'Use $min–$max',
      ),
      keyboardType: const TextInputType.numberWithOptions(
        decimal: true,
        signed: true,
      ),
      onChanged: (_) => _update(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final study = _study, s = study?.atFraction(_time.value);
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Thermal relaxation')),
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
                    'Newton’s law of cooling and heating',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const Text('T(t) = Ta + (T₀ − Ta) exp(−kt)'),
                  const Text(
                    'dT/dt = −k(T − Ta). A uniform-temperature object approaches a fixed environment.',
                  ),
                  const SizedBox(height: 12),
                  _field(
                    _initial,
                    'initial',
                    'Initial temperature T₀',
                    '°C',
                    -100,
                    200,
                  ),
                  const SizedBox(height: 8),
                  _field(
                    _ambient,
                    'ambient',
                    'Ambient temperature Ta',
                    '°C',
                    -100,
                    200,
                  ),
                  const SizedBox(height: 8),
                  _field(
                    _rate,
                    'rate',
                    'Relaxation constant k',
                    '1/s',
                    .0001,
                    5,
                  ),
                  const SizedBox(height: 8),
                  _field(
                    _duration,
                    'duration',
                    'Observation time',
                    's',
                    .1,
                    10000,
                  ),
                  const SizedBox(height: 12),
                  if (study == null || s == null)
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Text(
                          'No valid results. Check the model inputs.',
                          key: ValueKey('thermal-invalid'),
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
                              study.direction,
                              key: const ValueKey('thermal-direction'),
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            Text(
                              'Object: ${_n(s.temperature)} °C',
                              key: const ValueKey('thermal-temperature'),
                              style: Theme.of(context).textTheme.headlineSmall,
                            ),
                            Text('Ambient: ${_n(study.ambientTemperature)} °C'),
                            Text('Signed temperature gap: ${_n(s.gap)} °C'),
                            Text(
                              'Temperature change rate: ${_n(s.rate)} °C/s',
                              key: const ValueKey('thermal-current-rate'),
                            ),
                            if (s.remainingFraction != null) ...[
                              Text(
                                'Remaining initial gap: ${_n(100 * s.remainingFraction!)}%',
                              ),
                              LinearProgressIndicator(
                                value: s.remainingFraction,
                                semanticsLabel:
                                    'Remaining initial temperature gap',
                              ),
                            ] else
                              const Text(
                                'No initial temperature gap; no net temperature change.',
                              ),
                            Text(
                              'Time constant τ: ${_n(study.timeConstant)} s',
                            ),
                            Text('Half-gap time: ${_n(study.halfGapTime)} s'),
                            Text(
                              'Time: ${_n(s.time)} s',
                              key: const ValueKey('thermal-time'),
                            ),
                            Slider(
                              key: const ValueKey('thermal-fraction'),
                              value: _time.value,
                              label: '${_n(s.time)} s',
                              onChanged: _seek,
                            ),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                FilledButton.icon(
                                  key: const ValueKey('thermal-play'),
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
                                if (study.initialGap != 0 &&
                                    study.halfGapTime <= study.duration)
                                  OutlinedButton(
                                    key: const ValueKey('thermal-half-gap'),
                                    onPressed: () => _seek(
                                      study.halfGapTime / study.duration,
                                    ),
                                    child: const Text('Half gap'),
                                  ),
                                if (study.initialGap != 0 &&
                                    study.timeConstant <= study.duration)
                                  OutlinedButton(
                                    key: const ValueKey('thermal-tau'),
                                    onPressed: () => _seek(
                                      study.timeConstant / study.duration,
                                    ),
                                    child: const Text('One τ'),
                                  ),
                              ],
                            ),
                            const Text(
                              'The observation window plays in six real seconds. Select a landmark or scrub to inspect model time.',
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Temperature versus time',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const Text(
                      'Solid: object · dashed: ambient · dot: selected time',
                    ),
                    Text(
                      'Temperature (°C): ${_n(thermalPlotMin(study))} to ${_n(thermalPlotMax(study))}',
                    ),
                    Semantics(
                      label:
                          'Calculated temperature curve. Selected object ${_n(s.temperature)} degrees Celsius, ambient ${_n(study.ambientTemperature)} degrees Celsius.',
                      child: SizedBox(
                        height: 200,
                        child: CustomPaint(
                          key: const ValueKey('thermal-plot'),
                          painter: ThermalPlot(study, _time.value, colors),
                        ),
                      ),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('0 s'),
                        const Text('Time →'),
                        Text('${_n(study.duration)} s'),
                      ],
                    ),
                    const Text(
                      'The ideal model approaches ambient without overshoot; very small gaps can round to zero. Shorten the window to inspect a rapid transient.',
                    ),
                  ],
                  const SizedBox(height: 12),
                  const Text(
                    'Assumptions: uniform object temperature, constant positive k and constant ambient, no phase change, internal heat generation or radiation model. This is a calculated teaching model, not measured data or a material-specific prediction.',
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

double thermalPlotMin(ThermalStudy s) =>
    math.min(s.initialTemperature, s.ambientTemperature) -
    math.max(1, s.initialGap.abs() * .05);
double thermalPlotMax(ThermalStudy s) =>
    math.max(s.initialTemperature, s.ambientTemperature) +
    math.max(1, s.initialGap.abs() * .05);

class ThermalPlot extends CustomPainter {
  const ThermalPlot(this.study, this.fraction, this.colors);
  final ThermalStudy study;
  final double fraction;
  final ColorScheme colors;
  @override
  void paint(Canvas canvas, Size size) {
    final r = Rect.fromLTWH(8, 8, size.width - 16, size.height - 16);
    if (r.width <= 0 || r.height <= 0) return;
    final lo = thermalPlotMin(study), hi = thermalPlotMax(study);
    Offset map(double t, double temperature) => Offset(
      r.left + t / study.duration * r.width,
      r.bottom - (temperature - lo) / (hi - lo) * r.height,
    );
    canvas.drawRect(r, Paint()..color = colors.surfaceContainerHighest);
    canvas.save();
    canvas.clipRect(r);
    final path = Path();
    var first = true;
    for (final time in study.plotTimes) {
      final p = map(time, study.at(time).temperature);
      if (first) {
        path.moveTo(p.dx, p.dy);
        first = false;
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = colors.primary
        ..strokeWidth = 2.5
        ..style = PaintingStyle.stroke,
    );
    final ambient = map(0, study.ambientTemperature).dy;
    for (double x = r.left; x < r.right; x += 10) {
      canvas.drawLine(
        Offset(x, ambient),
        Offset(math.min(x + 6, r.right), ambient),
        Paint()
          ..color = colors.tertiary
          ..strokeWidth = 2,
      );
    }
    final selected = study.atFraction(fraction),
        p = map(selected.time, selected.temperature);
    canvas.drawLine(
      Offset(p.dx, r.top),
      Offset(p.dx, r.bottom),
      Paint()..color = colors.outline,
    );
    canvas.drawCircle(p, 4, Paint()..color = colors.primary);
    canvas.restore();
    canvas.drawRect(
      r,
      Paint()
        ..color = colors.outline
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(covariant ThermalPlot old) =>
      old.study != study || old.fraction != fraction || old.colors != colors;
}
