import 'package:flutter/material.dart';

import 'rc_charge_study.dart';
import 'experiment_snapshot.dart';
import 'experiment_save_action.dart';

class RcChargeStudyScreen extends StatefulWidget {
  const RcChargeStudyScreen({
    super.key,
    required this.initial,
    this.source,
    this.initialFraction = 0,
    this.onSave,
  });
  final RcChargeStudy initial;
  final String? source;
  final double initialFraction;
  final Future<void> Function(ExperimentSnapshot)? onSave;
  @override
  State<RcChargeStudyScreen> createState() => _RcChargeStudyScreenState();
}

class _RcChargeStudyScreenState extends State<RcChargeStudyScreen>
    with SingleTickerProviderStateMixin {
  late RcChargeStudy _study = widget.initial;
  late final AnimationController _time =
      AnimationController(
          vsync: this,
          duration: const Duration(seconds: 5),
          value: widget.initialFraction,
        )
        ..addListener(() => setState(() {}))
        ..addStatusListener((_) {
          if (mounted) setState(() {});
        });
  @override
  void dispose() {
    _time.dispose();
    super.dispose();
  }

  void _set({double? v, double? r, double? c}) {
    _time.stop();
    _time.value = 0;
    setState(
      () => _study = RcChargeStudy(
        voltage: v ?? _study.voltage,
        resistance: r ?? _study.resistance,
        capacitanceUf: c ?? _study.capacitanceUf,
      ),
    );
  }

  void _play() {
    if (_time.isAnimating) {
      _time.stop();
      setState(() {});
    } else {
      if (_time.value == 1) _time.value = 0;
      _time.forward();
      setState(() {});
    }
  }

  String _n(double x) => x.toStringAsFixed(3);

  @override
  Widget build(BuildContext context) {
    final s = _study.at(_time.value), colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('RC charging study')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  'Capacitor charging',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const Text(
                  'Ideal constant DC source, series resistor and capacitor initially uncharged. No leakage or parasitics. Five time constants play in five wall-clock seconds; the displayed physical time follows R × C.',
                ),
                if (widget.source != null && widget.onSave != null)
                  ExperimentSaveAction(
                    snapshot: ExperimentSnapshot.rc(
                      source: widget.source!,
                      study: _study,
                      fraction: _time.value,
                    ),
                    onSave: (snapshot) async {
                      setState(_time.stop);
                      await widget.onSave!(snapshot);
                    },
                  ),
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Time constant: ${_n(_study.tau)} s',
                          key: const ValueKey('rc-tau'),
                        ),
                        Text(
                          'Time: ${_n(s.time)} s (${_n(5 * _time.value)} τ)',
                          key: const ValueKey('rc-time'),
                        ),
                        Semantics(
                          label: 'Ideal series circuit with DC source, resistor, and capacitor.',
                          child: SizedBox(
                            height: 130,
                            child: CustomPaint(
                              painter: _CircuitPainter(
                                colors.primary,
                                colors.outline,
                              ),
                            ),
                          ),
                        ),
                        Text(
                          'Capacitor: ${_n(s.vc)} V',
                          key: const ValueKey('rc-vc'),
                        ),
                        LinearProgressIndicator(
                          value: _study.voltage == 0
                              ? 0
                              : (s.vc / _study.voltage)
                                    .clamp(0.0, 1.0)
                                    .toDouble(),
                          semanticsLabel: 'Capacitor voltage fraction',
                        ),
                        Text(
                          'Resistor: ${_n(s.vr)} V',
                          key: const ValueKey('rc-vr'),
                        ),
                        Text(
                          'Current: ${_n(s.currentMa)} mA',
                          key: const ValueKey('rc-current'),
                        ),
                        Text('Charge: ${_n(s.chargeUc)} µC'),
                        Text('Stored energy: ${_n(s.energyMj)} mJ'),
                        Slider(
                          key: const ValueKey('rc-fraction'),
                          value: _time.value,
                          divisions: 100,
                          label: '${_n(s.time)} s',
                          onChanged: (value) {
                            _time.stop();
                            _time.value = value;
                            setState(() {});
                          },
                        ),
                        Wrap(
                          spacing: 8,
                          children: [
                            FilledButton.icon(
                              key: const ValueKey('rc-play'),
                              onPressed: _play,
                              icon: Icon(
                                _time.isAnimating
                                    ? Icons.pause
                                    : Icons.play_arrow,
                              ),
                              label: Text(_time.isAnimating ? 'Pause' : 'Play'),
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
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Voltage versus time',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Text(
                  'Capacitor (solid) · resistor (dashed) · 0–${_n(_study.voltage)} V',
                ),
                Semantics(
                  label:
                      'Capacitor voltage rises and resistor voltage falls over five time constants. Current capacitor voltage ${_n(s.vc)} volts.',
                  child: SizedBox(
                    height: 160,
                    child: CustomPaint(
                      key: const ValueKey('rc-plot'),
                      painter: _RcPlot(
                        _study,
                        _time.value,
                        colors.primary,
                        colors.tertiary,
                        colors.outline,
                      ),
                    ),
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('0 s'),
                    const Text('Time →'),
                    Text('${_n(_study.duration)} s'),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  'Model inputs',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                _control(
                  'Source voltage (V)',
                  'rc-voltage',
                  _study.voltage,
                  0,
                  12,
                  120,
                  (v) => _set(v: v),
                ),
                _control(
                  'Resistance (Ω)',
                  'rc-resistance',
                  _study.resistance,
                  100,
                  10000,
                  99,
                  (v) => _set(r: v),
                ),
                _control(
                  'Capacitance (µF)',
                  'rc-capacitance',
                  _study.capacitanceUf,
                  10,
                  10000,
                  999,
                  (v) => _set(c: v),
                ),
                const Text(
                  'τ = RC; Vc = V(1 − e⁻ᵗ/τ); Vr = V e⁻ᵗ/τ; I = Vr/R. At 1τ the capacitor reaches about 63.2% of the source voltage, and at 5τ about 99.3%, not exactly 100%. Energy = ½CVc². This is an ideal calculation, not a circuit measurement or hardware wiring guide.',
                ),
                if (widget.source == null || widget.onSave == null)
                  const Text(
                    'This worksheet is temporary. Open from a notebook to save it.',
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _control(
    String label,
    String key,
    double value,
    double min,
    double max,
    int divisions,
    ValueChanged<double> change,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text('$label: ${_n(value)}'),
      Slider(
        key: ValueKey(key),
        value: value,
        min: min,
        max: max,
        divisions: divisions,
        label: _n(value),
        onChanged: change,
      ),
    ],
  );
}

class _CircuitPainter extends CustomPainter {
  const _CircuitPainter(this.color, this.axis);
  final Color color, axis;
  @override
  void paint(Canvas canvas, Size size) {
    final left = size.width * .15,
        right = size.width * .85,
        top = 25.0,
        bottom = size.height - 24,
        mid = (top + bottom) / 2;
    final p = Paint()
      ..color = axis
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    // Single closed series path: source symbol at left, resistor on top, capacitor at right.
    canvas.drawLine(Offset(left, top), Offset(left, mid - 7), p);
    canvas.drawLine(Offset(left, mid + 7), Offset(left, bottom), p);
    canvas.drawLine(Offset(left - 15, mid - 7), Offset(left + 15, mid - 7), p);
    canvas.drawLine(Offset(left - 8, mid + 7), Offset(left + 8, mid + 7), p);
    final a = left + (right - left) * .3, b = left + (right - left) * .7;
    canvas.drawLine(Offset(left, top), Offset(a, top), p);
    final resistor = Path()..moveTo(a, top);
    for (var i = 1; i <= 10; i++) {
      resistor.lineTo(
        a + (b - a) * i / 10,
        top + (i == 10 ? 0 : (i.isOdd ? 7 : -7)),
      );
    }
    canvas.drawPath(resistor, p);
    canvas.drawLine(Offset(b, top), Offset(right, top), p);
    canvas.drawLine(Offset(right, top), Offset(right, mid - 5), p);
    canvas.drawLine(Offset(right, mid + 5), Offset(right, bottom), p);
    final plate = Paint()
      ..color = color
      ..strokeWidth = 3;
    for (final y in [mid - 5, mid + 5]) {
      canvas.drawLine(Offset(right - 15, y), Offset(right + 15, y), plate);
    }
    canvas.drawLine(Offset(right, bottom), Offset(left, bottom), p);
    void label(String text, Offset at) {
      final t = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(color: axis, fontSize: 12),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      t.paint(canvas, at);
    }

    label('V', Offset(left - 25, mid - 8));
    label('R', Offset((a + b) / 2 - 4, top - 22));
    label('C', Offset(right + 18, mid - 8));
  }

  @override
  bool shouldRepaint(_CircuitPainter old) =>
      color != old.color || axis != old.axis;
}

class _RcPlot extends CustomPainter {
  const _RcPlot(this.study, this.fraction, this.vc, this.vr, this.axis);
  final RcChargeStudy study;
  final double fraction;
  final Color vc, vr, axis;
  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = axis
      ..strokeWidth = 1;
    canvas.drawLine(
      Offset(0, size.height - 5),
      Offset(size.width, size.height - 5),
      line,
    );
    double y(double voltage) =>
        size.height -
        5 -
        (study.voltage == 0 ? 0 : voltage / study.voltage) * (size.height - 10);
    final solid = Path(), dashed = Path();
    for (var i = 0; i <= 120; i++) {
      final f = i / 120, s = study.at(f), x = f * size.width;
      if (i == 0)
        solid.moveTo(x, y(s.vc));
      else
        solid.lineTo(x, y(s.vc));
      if (i % 6 == 0)
        dashed.moveTo(x, y(s.vr));
      else if (i % 6 < 4)
        dashed.lineTo(x, y(s.vr));
    }
    canvas.drawPath(
      solid,
      Paint()
        ..color = vc
        ..strokeWidth = 2
        ..style = PaintingStyle.stroke,
    );
    canvas.drawPath(
      dashed,
      Paint()
        ..color = vr
        ..strokeWidth = 2
        ..style = PaintingStyle.stroke,
    );
    final x = fraction * size.width;
    canvas.drawLine(Offset(x, 0), Offset(x, size.height), line);
    canvas.drawCircle(
      Offset(x, y(study.at(fraction).vc)),
      4,
      Paint()..color = vc,
    );
  }

  @override
  bool shouldRepaint(_RcPlot old) =>
      study != old.study ||
      fraction != old.fraction ||
      vc != old.vc ||
      vr != old.vr ||
      axis != old.axis;
}
