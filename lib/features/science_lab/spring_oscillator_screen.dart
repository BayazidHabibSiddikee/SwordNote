import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'spring_oscillator.dart';
import 'experiment_snapshot.dart';
import 'experiment_save_action.dart';

class SpringOscillatorScreen extends StatefulWidget {
  const SpringOscillatorScreen({
    super.key,
    required this.initial,
    this.source,
    this.initialPhase = 0,
    this.onSave,
  });
  final SpringOscillator initial;
  final String? source;
  final double initialPhase;
  final Future<void> Function(ExperimentSnapshot)? onSave;

  @override
  State<SpringOscillatorScreen> createState() => _SpringOscillatorScreenState();
}

class _SpringOscillatorScreenState extends State<SpringOscillatorScreen>
    with SingleTickerProviderStateMixin {
  late SpringOscillator _study = widget.initial;
  late final AnimationController _phase =
      AnimationController(
          vsync: this,
          duration: const Duration(seconds: 4),
          value: widget.initialPhase,
        )
        ..addListener(() => setState(() {}))
        ..addStatusListener((_) {
          if (mounted) setState(() {});
        });

  @override
  void dispose() {
    _phase.dispose();
    super.dispose();
  }

  void _change({double? m, double? k, double? a}) {
    _phase.stop();
    _phase.value = 0;
    setState(
      () => _study = SpringOscillator(
        mass: m ?? _study.mass,
        stiffness: k ?? _study.stiffness,
        amplitude: a ?? _study.amplitude,
      ),
    );
  }

  void _play() {
    if (_phase.isAnimating) {
      _phase.stop();
      setState(() {});
    } else {
      if (_phase.value == 1) _phase.value = 0;
      _phase.forward();
      setState(() {});
    }
  }

  String _n(double v) => v.abs() < .0005 ? '0.000' : v.toStringAsFixed(3);

  @override
  Widget build(BuildContext context) {
    final state = _study.at(_phase.value);
    final colors = Theme.of(context).colorScheme;
    final total = _study.totalEnergy;
    return Scaffold(
      appBar: AppBar(title: const Text('Spring oscillator')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  'Simple harmonic motion',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const Text(
                  'Ideal horizontal spring, no friction or damping. Release at +A from rest. Playback shows one cycle in four wall-clock seconds; the displayed simulated time follows the actual period.',
                ),
                if (widget.onSave != null && widget.source != null)
                  ExperimentSaveAction(
                    snapshot: ExperimentSnapshot.spring(
                      source: widget.source!,
                      study: _study,
                      phase: _phase.value,
                    ),
                    onSave: (snapshot) async {
                      setState(_phase.stop);
                      await widget.onSave!(snapshot);
                    },
                  ),
                const SizedBox(height: 12),
                Text(
                  'Period: ${_n(_study.period)} s',
                  key: const ValueKey('spring-period'),
                ),
                Text(
                  'Time: ${_n(state.time)} s',
                  key: const ValueKey('spring-time'),
                ),
                Text(
                  'Position: ${_n(state.position)} m',
                  key: const ValueKey('spring-position'),
                ),
                Text(
                  'Velocity: ${_n(state.velocity)} m/s',
                  key: const ValueKey('spring-velocity'),
                ),
                Text('Acceleration: ${_n(state.acceleration)} m/s²'),
                Semantics(
                  label:
                      'Spring position ${_n(state.position)} metres relative to equilibrium.',
                  child: SizedBox(
                    height: 100,
                    child: CustomPaint(
                      key: const ValueKey('spring-diagram'),
                      painter: _SpringPainter(
                        state.position,
                        colors.primary,
                        colors.outline,
                      ),
                    ),
                  ),
                ),
                Slider(
                  key: const ValueKey('spring-phase'),
                  value: _phase.value,
                  divisions: 100,
                  label: '${_n(state.time)} s',
                  onChanged: (value) {
                    _phase.stop();
                    _phase.value = value;
                    setState(() {});
                  },
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    FilledButton.icon(
                      key: const ValueKey('spring-play'),
                      onPressed: _play,
                      icon: Icon(
                        _phase.isAnimating ? Icons.pause : Icons.play_arrow,
                      ),
                      label: Text(_phase.isAnimating ? 'Pause' : 'Play'),
                    ),
                    OutlinedButton(
                      onPressed: () {
                        _phase.stop();
                        _phase.value = 0;
                        setState(() {});
                      },
                      child: const Text('Reset time'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  'Energy (J)',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Text(
                  'Kinetic: ${_n(state.kinetic)} J',
                  key: const ValueKey('spring-kinetic'),
                ),
                LinearProgressIndicator(
                  value: total == 0
                      ? 0
                      : (state.kinetic / total).clamp(0.0, 1.0).toDouble(),
                  semanticsLabel: 'Kinetic energy fraction',
                ),
                Text(
                  'Potential: ${_n(state.potential)} J',
                  key: const ValueKey('spring-potential'),
                ),
                LinearProgressIndicator(
                  value: total == 0
                      ? 0
                      : (state.potential / total).clamp(0.0, 1.0).toDouble(),
                  color: colors.tertiary,
                  semanticsLabel: 'Potential energy fraction',
                ),
                Text('Total: ${_n(total)} J'),
                const SizedBox(height: 16),
                Text(
                  'Position over one period',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Text(
                  '±${_n(_study.amplitude)} m · 0 to ${_n(_study.period)} s',
                ),
                Semantics(
                  label:
                      'Position-time graph; current phase ${(_phase.value * 100).round()} percent.',
                  child: SizedBox(
                    height: 160,
                    child: CustomPaint(
                      key: const ValueKey('spring-plot'),
                      painter: _SpringPlot(
                        _study,
                        _phase.value,
                        colors.primary,
                        colors.outline,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Change model inputs',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                _control(
                  'Mass (kg)',
                  'spring-mass',
                  _study.mass,
                  .1,
                  10,
                  99,
                  (v) => _change(m: v),
                ),
                _control(
                  'Spring constant (N/m)',
                  'spring-stiffness',
                  _study.stiffness,
                  1,
                  100,
                  99,
                  (v) => _change(k: v),
                ),
                _control(
                  'Amplitude (m)',
                  'spring-amplitude',
                  _study.amplitude,
                  0,
                  1,
                  100,
                  (v) => _change(a: v),
                ),
                const Text(
                  'ω = √(k/m), T = 2π/ω, x = A cos(ωt), v = −Aω sin(ωt), a = −ω²x. Energy = ½mv² + ½kx². Ideal model, not measured real-world spring response.',
                ),
                const SizedBox(height: 12),
                if (widget.onSave == null || widget.source == null)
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

class _SpringPainter extends CustomPainter {
  const _SpringPainter(this.position, this.color, this.axis);
  final double position;
  final Color color, axis;
  @override
  void paint(Canvas canvas, Size size) {
    if (size.width < 80) return;
    final center = size.width * .6;
    final x = center + position * size.width * .23;
    final y = size.height / 2;
    final line = Paint()
      ..color = axis
      ..strokeWidth = 1.5;
    canvas.drawLine(Offset(8, y + 21), Offset(size.width - 8, y + 21), line);
    canvas.drawLine(Offset(center, 12), Offset(center, size.height - 8), line);
    canvas.drawLine(Offset(16, y - 26), Offset(16, y + 26), line);
    final coil = Path()..moveTo(16, y);
    for (var i = 1; i <= 16; i++) {
      final p = i / 16;
      coil.lineTo(
        16 + (x - 18 - 16) * p,
        y + (i == 16 ? 0 : (i.isOdd ? 8 : -8)),
      );
    }
    canvas.drawPath(
      coil,
      Paint()
        ..color = color
        ..strokeWidth = 2
        ..style = PaintingStyle.stroke,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(x, y), width: 36, height: 36),
        const Radius.circular(5),
      ),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_SpringPainter old) =>
      position != old.position || color != old.color || axis != old.axis;
}

class _SpringPlot extends CustomPainter {
  const _SpringPlot(this.study, this.phase, this.color, this.axis);
  final SpringOscillator study;
  final double phase;
  final Color color, axis;
  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = axis
      ..strokeWidth = 1;
    final y = size.height / 2;
    canvas.drawLine(Offset(0, y), Offset(size.width, y), line);
    final scale = math.max(study.amplitude, .01);
    double py(double v) => y - v / scale * (y - 6);
    final path = Path();
    for (var i = 0; i <= 150; i++) {
      final f = i / 150;
      final p = Offset(f * size.width, py(study.at(f).position));
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..strokeWidth = 2
        ..style = PaintingStyle.stroke,
    );
    final x = phase * size.width;
    canvas.drawLine(Offset(x, 0), Offset(x, size.height), line);
    canvas.drawCircle(
      Offset(x, py(study.at(phase).position)),
      4,
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_SpringPlot old) =>
      study != old.study ||
      phase != old.phase ||
      color != old.color ||
      axis != old.axis;
}
