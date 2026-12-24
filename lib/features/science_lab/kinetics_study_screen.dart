import 'package:flutter/material.dart';

import 'kinetics_study.dart';
import 'experiment_snapshot.dart';
import 'experiment_save_action.dart';

String _n(double n) {
  if (n == 0) return '0';
  if (n.abs() < .001 || n.abs() >= 1e6) return n.toStringAsExponential(4);
  return double.parse(n.toStringAsPrecision(6)).toString();
}

class KineticsStudyScreen extends StatefulWidget {
  const KineticsStudyScreen({
    super.key,
    required this.initial,
    this.source,
    this.initialFraction = 0,
    this.onSave,
  });
  final KineticsStudy initial;
  final String? source;
  final double initialFraction;
  final Future<void> Function(ExperimentSnapshot)? onSave;
  @override
  State<KineticsStudyScreen> createState() => _KineticsStudyScreenState();
}

class _KineticsStudyScreenState extends State<KineticsStudyScreen>
    with SingleTickerProviderStateMixin {
  late KineticsOrder _order = widget.initial.order;
  late final TextEditingController _a = TextEditingController(
    text: widget.initial.initialConcentration.toString(),
  );
  late final TextEditingController _k = TextEditingController(
    text: widget.initial.rateConstant.toString(),
  );
  late final TextEditingController _duration = TextEditingController(
    text: widget.initial.duration.toString(),
  );
  late KineticsStudy? _study = widget.initial;
  late final AnimationController _time =
      AnimationController(
          vsync: this,
          duration: const Duration(seconds: 6),
          value: widget.initialFraction,
        )
        ..addListener(() => setState(() {}))
        ..addStatusListener((_) {
          if (mounted) setState(() {});
        });

  @override
  void dispose() {
    _a.dispose();
    _k.dispose();
    _duration.dispose();
    _time.dispose();
    super.dispose();
  }

  void _update() {
    _time.stop();
    _time.value = 0;
    setState(() {
      try {
        _study = KineticsStudy(
          order: _order,
          initialConcentration: double.parse(_a.text.trim()),
          rateConstant: double.parse(_k.text.trim()),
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
      setState(() {});
    } else {
      if (_time.value == 1) _time.value = 0;
      _time.forward();
      setState(() {});
    }
  }

  ExperimentSnapshot _capture() {
    final s = _study;
    if (s == null)
      throw const FormatException('Invalid current kinetics inputs.');
    _time.stop();
    setState(() {});
    return ExperimentSnapshot.kinetics(
      source: widget.source!,
      study: s,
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
    final valid = value != null && KineticsStudy.valid(value, min, max);
    return TextField(
      controller: controller,
      key: ValueKey(key),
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
    final study = _study;
    final colors = Theme.of(context).colorScheme;
    final s = study?.atFraction(_time.value);
    return Scaffold(
      appBar: AppBar(title: const Text('Reaction kinetics')),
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
                    'A → B',
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const Text(
                    'Abstract irreversible 1:1 conversion in fixed volume. The reaction order is chosen, not inferred from a balanced equation. No chemical-specific rate or mechanism is claimed.',
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<KineticsOrder>(
                    key: const ValueKey('kinetics-order'),
                    initialValue: _order,
                    decoration: const InputDecoration(
                      labelText: 'Reaction order',
                    ),
                    items: [
                      for (final o in KineticsOrder.values)
                        DropdownMenuItem(value: o, child: Text(o.label)),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        _order = value;
                        _update();
                      }
                    },
                  ),
                  const SizedBox(height: 8),
                  Text(_order.equation),
                  const Text(
                    'Changing order also changes the units of k. The same numeric k is not the same physical coefficient across orders.',
                  ),
                  const SizedBox(height: 12),
                  _field(
                    _a,
                    'kinetics-initial',
                    'Initial [A]₀',
                    'mol/L',
                    .01,
                    10,
                  ),
                  const SizedBox(height: 8),
                  _field(
                    _k,
                    'kinetics-rate',
                    'Rate constant k',
                    _order.rateConstantUnit,
                    .0001,
                    10,
                  ),
                  const SizedBox(height: 8),
                  _field(
                    _duration,
                    'kinetics-duration',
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
                          key: ValueKey('kinetics-invalid'),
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
                              'Half-life: ${_n(study.halfLife)} s',
                              key: const ValueKey('kinetics-half-life'),
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            Text(
                              study.halfLife <= study.duration
                                  ? 'Half-life lies within the observation window.'
                                  : 'Half-life lies beyond the observation window.',
                            ),
                            if (study.depletionTime != null)
                              Text(
                                'Zero-order depletion: ${_n(study.depletionTime!)} s; reaction rate becomes zero.',
                              ),
                            Text(
                              'Time: ${_n(s.time)} s',
                              key: const ValueKey('kinetics-time'),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              '[A]: ${_n(s.reactant)} mol/L',
                              key: const ValueKey('kinetics-reactant'),
                            ),
                            LinearProgressIndicator(
                              value: (s.reactant / study.initialConcentration)
                                  .clamp(0.0, 1.0)
                                  .toDouble(),
                              semanticsLabel: 'Remaining reactant fraction',
                              color: colors.primary,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              '[B]: ${_n(s.product)} mol/L',
                              key: const ValueKey('kinetics-product'),
                            ),
                            LinearProgressIndicator(
                              value: (s.product / study.initialConcentration)
                                  .clamp(0.0, 1.0)
                                  .toDouble(),
                              semanticsLabel: 'Formed product fraction',
                              color: colors.tertiary,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Disappearance rate: ${_n(s.rate)} mol/L/s',
                              key: const ValueKey('kinetics-current-rate'),
                            ),
                            Text(
                              '[A] + [B] = ${_n(study.initialConcentration)} mol/L (conserved in this model)',
                            ),
                            Slider(
                              key: const ValueKey('kinetics-fraction'),
                              value: _time.value,
                              divisions: 200,
                              label: '${_n(s.time)} s',
                              onChanged: (f) {
                                _time.stop();
                                _time.value = f;
                                setState(() {});
                              },
                            ),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                FilledButton.icon(
                                  key: const ValueKey('kinetics-play'),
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
                                  onPressed: () {
                                    _time.stop();
                                    _time.value = 0;
                                    setState(() {});
                                  },
                                  child: const Text('Reset time'),
                                ),
                              ],
                            ),
                            const Text(
                              'The entire observation window plays in six real seconds. Scrub to inspect a specific simulated time.',
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Concentration versus time',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text(
                      'Solid A (reactant) · dashed B (product) · 0–${_n(study.initialConcentration)} mol/L',
                    ),
                    Semantics(
                      label:
                          'Computed reactant and product concentrations. Current reactant ${_n(s.reactant)} mol/L, product ${_n(s.product)} mol/L.',
                      child: SizedBox(
                        height: 180,
                        child: CustomPaint(
                          key: const ValueKey('kinetics-plot'),
                          painter: KineticsPlot(study, _time.value, colors),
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
                      'The curve uses analytic samples, including extra samples near rapid decay. Shorten the window to examine early changes.',
                    ),
                  ],
                  const SizedBox(height: 12),
                  const Text(
                    'Assumptions: constant k, fixed temperature and volume, no reverse or parallel reaction, no mixing or transport limits. The zero-order law stops at depletion; first- and second-order solutions approach zero asymptotically (very tiny displayed values may round to zero). Calculated model, not measured chemistry or experimental instructions.',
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

class KineticsPlot extends CustomPainter {
  const KineticsPlot(this.study, this.fraction, this.colors);
  final KineticsStudy study;
  final double fraction;
  final ColorScheme colors;
  @override
  void paint(Canvas canvas, Size size) {
    final r = Rect.fromLTWH(8, 8, size.width - 16, size.height - 16);
    if (r.width <= 0 || r.height <= 0) return;
    Offset map(double time, double concentration) => Offset(
      r.left + time / study.duration * r.width,
      r.bottom - concentration / study.initialConcentration * r.height,
    );
    canvas.drawRect(r, Paint()..color = colors.surfaceContainerHighest);
    canvas.save();
    canvas.clipRect(r);
    final sample = study.plotTimes.map(study.at).toList();
    final a = Path();
    for (var i = 0; i < sample.length; i++) {
      final p = map(sample[i].time, sample[i].reactant);
      if (i == 0) {
        a.moveTo(p.dx, p.dy);
      } else {
        a.lineTo(p.dx, p.dy);
      }
    }
    canvas.drawPath(
      a,
      Paint()
        ..color = colors.primary
        ..strokeWidth = 2.5
        ..style = PaintingStyle.stroke,
    );
    // Consistent dash pattern by path length, not sample index.
    final b = Path();
    for (var i = 0; i < sample.length; i++) {
      final p = map(sample[i].time, sample[i].product);
      if (i == 0) {
        b.moveTo(p.dx, p.dy);
      } else {
        b.lineTo(p.dx, p.dy);
      }
    }
    final dashedPaint = Paint()
      ..color = colors.tertiary
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke;
    for (final metric in b.computeMetrics()) {
      for (double d = 0; d < metric.length; d += 10) {
        canvas.drawPath(
          metric.extractPath(d, (d + 6).clamp(0, metric.length).toDouble()),
          dashedPaint,
        );
      }
    }
    final current = study.atFraction(fraction);
    final pa = map(current.time, current.reactant),
        pb = map(current.time, current.product);
    canvas.drawLine(
      Offset(pa.dx, r.top),
      Offset(pa.dx, r.bottom),
      Paint()..color = colors.outline,
    );
    canvas.drawCircle(pa, 4, Paint()..color = colors.primary);
    canvas.drawRect(
      Rect.fromCenter(center: pb, width: 7, height: 7),
      Paint()..color = colors.tertiary,
    );
    canvas.restore();
    canvas.drawRect(
      r,
      Paint()
        ..color = colors.outline
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(covariant KineticsPlot old) =>
      old.study != study || old.fraction != fraction || old.colors != colors;
}
