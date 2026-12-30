import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'control_state_study.dart';
import 'experiment_save_action.dart';
import 'experiment_snapshot.dart';

String _number(double x) => x == 0
    ? '0'
    : x.abs() >= 1e5 || x.abs() < 1e-4
    ? x.toStringAsExponential(4)
    : x.toStringAsPrecision(6);
const _blue = Color(0xff347bd0),
    _orange = Color(0xffdf8541),
    _green = Color(0xff269964);

class ControlStateScreen extends StatefulWidget {
  const ControlStateScreen({
    super.key,
    required this.source,
    required this.initial,
    this.onSave,
  });
  final String source;
  final ControlStateStudy initial;
  final Future<void> Function(ExperimentSnapshot)? onSave;
  @override
  State<ControlStateScreen> createState() => _ControlStateScreenState();
}

class _ControlStateScreenState extends State<ControlStateScreen> {
  late final _a = TextEditingController(text: widget.initial.a.literal);
  late final _x = TextEditingController(
    text: '[${widget.initial.initial.join(',')}]',
  );
  late final _h = TextEditingController(
    text: widget.initial.horizon.toString(),
  );
  late StateMode _mode = widget.initial.mode;
  ControlStateStudy? _study;
  ExperimentSnapshot? _snapshot;
  String? _error;
  bool _dirty = false;
  int _sample = 0;
  @override
  void initState() {
    super.initState();
    _calculate();
  }

  @override
  void dispose() {
    _a.dispose();
    _x.dispose();
    _h.dispose();
    super.dispose();
  }

  void _invalidate() {
    _study = null;
    _snapshot = null;
    _error = null;
    _dirty = true;
    _sample = 0;
  }

  void _calculate() {
    _invalidate();
    _dirty = false;
    try {
      final s = ControlStateStudy.parse(
        'State: ${_mode.name} ${_a.text}; x0=${_x.text}; ${_mode == StateMode.continuous ? 't' : 'n'}=${_h.text}',
      );
      s.eigenvalues;
      s.trajectory;
      _study = s;
      if (widget.onSave != null)
        _snapshot = ExperimentSnapshot.controlState(
          source: widget.source,
          study: s,
        );
    } on FormatException catch (e) {
      _error = e.message;
    }
  }

  Widget _input(TextEditingController c, String label, String k) => TextField(
    key: ValueKey(k),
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
    final s = _study,
        c = Theme.of(context).colorScheme,
        title = Theme.of(context).textTheme.titleMedium;
    final tr = s?.trajectory;
    return Scaffold(
      appBar: AppBar(title: const Text('Eigenvalues and state stability')),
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
            'Autonomous two-state models',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const Text(
            'Study linear dynamics x′ = Ax or x[k+1] = Ax[k], without external inputs. The characteristic calculation and stability classification are exact for stored decimals. Figures use numerical approximations.',
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<StateMode>(
            key: const ValueKey('state-mode'),
            initialValue: _mode,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Time domain'),
            items: const [
              DropdownMenuItem(
                value: StateMode.continuous,
                child: Text('Continuous: x′ = Ax'),
              ),
              DropdownMenuItem(
                value: StateMode.discrete,
                child: Text('Discrete: x[k+1] = Ax[k]'),
              ),
            ],
            onChanged: (v) {
              if (v != null)
                setState(() {
                  _mode = v;
                  _invalidate();
                });
            },
          ),
          const SizedBox(height: 12),
          _input(_a, 'State matrix A (2 × 2)', 'state-a'),
          const SizedBox(height: 12),
          _input(_x, 'Initial state [x₁,x₂]', 'state-x'),
          const SizedBox(height: 12),
          _input(
            _h,
            _mode == StateMode.continuous
                ? 'Horizon t (seconds, 0–100)'
                : 'Horizon n (whole steps, 0–100)',
            'state-horizon',
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            key: const ValueKey('state-calculate'),
            onPressed: () {
              FocusScope.of(context).unfocus();
              setState(_calculate);
            },
            icon: const Icon(Icons.calculate_outlined),
            label: const Text('Calculate spectrum and response'),
          ),
          if (_dirty)
            const Text(
              'Inputs changed. Calculate again to update the figures and save.',
            ),
          if (_error != null) Text(_error!, style: TextStyle(color: c.error)),
          if (s != null && tr != null) ...[
            const SizedBox(height: 16),
            Text('Characteristic polynomial', style: title),
            SelectableText(
              s.characteristic,
              key: const ValueKey('state-characteristic'),
            ),
            SelectableText(
              'Trace = ${s.trace}; determinant = ${s.determinant}; discriminant = ${s.discriminant}',
            ),
            Text(s.rootKind, key: const ValueKey('state-root-kind')),
            for (final (i, e) in s.eigenvalues.indexed) ...[
              SelectableText(
                'λ${i + 1} = ${e.expression}${e.exactReal == null ? ' (≈${_number(e.real)}${e.imaginary == 0
                          ? ''
                          : e.imaginary > 0
                          ? ' + ${_number(e.imaginary)}i'
                          : ' − ${_number(-e.imaginary)}i'})' : ''}',
              ),
              if (e.exactDirection != null)
                SelectableText(
                  'Exact real eigenvector: (${e.exactDirection!.join(', ')})',
                )
              else if (e.symbolicDirection != null)
                SelectableText('Symbolic eigenvector: ${e.symbolicDirection}'),
              if (e.exactDirection == null && e.direction != null)
                SelectableText(
                  'Approximate unit eigenvector: (${e.direction!.map(_number).join(', ')})',
                )
              else if (e.exactDirection == null && e.imaginary == 0)
                const Text(
                  'Numerical eigendirection unavailable at this precision.',
                ),
            ],
            if (s.complex)
              const Text('Complex pair: no real eigenvector directions.'),
            if (s.repeated)
              Text(
                s.defective
                    ? 'Algebraic multiplicity 2, geometric multiplicity 1.'
                    : 'Algebraic and geometric multiplicity 2. Every nonzero direction is an eigenvector.',
              ),
            const SizedBox(height: 12),
            Text(
              s.stabilityLabel,
              key: const ValueKey('state-stability'),
              style: title,
            ),
            SelectableText(s.stabilityEvidence),
            Text(
              s.mode == StateMode.continuous
                  ? 'Pole plane: stability requires negative real parts.'
                  : 'Pole plane: stability requires magnitudes below one.',
            ),
            SizedBox(
              height: 150,
              child: CustomPaint(
                key: const ValueKey('state-pole-figure'),
                painter: _PolePainter(s, c),
                child: const SizedBox.expand(),
              ),
            ),
            const Text(
              'Pole locations are approximate. Exact boundary cases use the characteristic coefficients.',
            ),
            const SizedBox(height: 16),
            if (tr.issue != null)
              Text(
                tr.issue!,
                key: const ValueKey('state-trajectory-issue'),
                style: TextStyle(color: c.error),
              )
            else ...[
              Text('State response and phase plane', style: title),
              Text(
                s.mode == StateMode.continuous
                    ? 'Closed-form matrix exponential, sampled at finite intervals. Fast transients may not be resolved by this view.'
                    : 'Actual repeated products A·x[k]. Dots are discrete steps, not a continuous path.',
              ),
              SelectableText(
                'Selected ${s.mode == StateMode.continuous ? 't' : 'k'} = ${_number(_sample * tr.spacing)}; x = (${tr.states[_sample].map(_number).join(', ')})',
                key: const ValueKey('state-probe'),
              ),
              if (tr.states.length > 1)
                Slider(
                  key: const ValueKey('state-scrub'),
                  value: _sample.toDouble(),
                  max: (tr.states.length - 1).toDouble(),
                  divisions: tr.states.length - 1,
                  label: _number(_sample * tr.spacing),
                  onChanged: (v) => setState(() => _sample = v.round()),
                ),
              const Text(
                'Blue: x₁. Orange: x₂. Green marker: selected sample.',
              ),
              SizedBox(
                height: 160,
                child: CustomPaint(
                  key: const ValueKey('state-time-figure'),
                  painter: _ResponsePainter(s, c, _sample, false),
                  child: const SizedBox.expand(),
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Phase plane x₁ vs x₂. Gray lines: available real eigendirections.',
              ),
              Semantics(
                label:
                    'Phase plane with state x1 ${_number(tr.states[_sample][0])}, x2 ${_number(tr.states[_sample][1])} at the selected sample. Gray lines are available real eigendirections.',
                child: SizedBox(
                  height: 160,
                  child: CustomPaint(
                    key: const ValueKey('state-phase-figure'),
                    painter: _ResponsePainter(s, c, _sample, true),
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
              SelectableText(
                'Final sampled state: (${tr.states.last.map(_number).join(', ')})',
              ),
            ],
            const Text(
              'Classification describes all initial states of this autonomous linear model, not the behavior of a particular physical device or a forced/closed-loop response.',
            ),
          ],
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

void _label(Canvas canvas, String text, Offset where, Color color) {
  final p = TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(color: color, fontSize: 11),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  p.paint(canvas, where);
}

class _PolePainter extends CustomPainter {
  const _PolePainter(this.s, this.c);
  final ControlStateStudy s;
  final ColorScheme c;
  @override
  void paint(Canvas canvas, Size size) {
    var bound = 1.2;
    for (final e in s.eigenvalues)
      bound = math.max(bound, math.max(e.real.abs(), e.imaginary.abs()) * 1.25);
    final center = size.center(Offset.zero),
        scale = math.min(size.width, size.height) * .44 / bound;
    Offset point(double x, double y) => center + Offset(x * scale, -y * scale);
    canvas.drawRect(Offset.zero & size, Paint()..color = c.surfaceContainerLow);
    if (s.mode == StateMode.continuous)
      canvas.drawRect(
        Rect.fromLTRB(0, 0, center.dx, size.height),
        Paint()..color = _green.withValues(alpha: .09),
      );
    else
      canvas.drawCircle(
        center,
        scale,
        Paint()..color = _green.withValues(alpha: .09),
      );
    final axis = Paint()
      ..color = c.outline
      ..strokeWidth = 1;
    canvas.drawLine(Offset(0, center.dy), Offset(size.width, center.dy), axis);
    canvas.drawLine(Offset(center.dx, 0), Offset(center.dx, size.height), axis);
    if (s.mode == StateMode.discrete)
      canvas.drawCircle(
        center,
        scale,
        Paint()
          ..color = _green
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
    for (final e in s.eigenvalues) {
      final p = point(e.real, e.imaginary);
      final paint = Paint()
        ..color = _blue
        ..strokeWidth = 2.5;
      canvas.drawLine(p + const Offset(-4, -4), p + const Offset(4, 4), paint);
      canvas.drawLine(p + const Offset(-4, 4), p + const Offset(4, -4), paint);
    }
    _label(canvas, 'Re', Offset(size.width - 20, center.dy + 4), c.onSurface);
    _label(canvas, 'Im', Offset(center.dx + 5, 4), c.onSurface);
    _label(canvas, '±${_number(bound)}', const Offset(5, 4), c.onSurface);
  }

  @override
  bool shouldRepaint(covariant _PolePainter old) => old.s != s || old.c != c;
}

class _ResponsePainter extends CustomPainter {
  const _ResponsePainter(this.s, this.c, this.selected, this.phase);
  final ControlStateStudy s;
  final ColorScheme c;
  final int selected;
  final bool phase;
  @override
  void paint(Canvas canvas, Size size) {
    final states = s.trajectory.states;
    var bound = 1e-12;
    for (final row in states)
      for (final x in row) bound = math.max(bound, x.abs());
    bound *= 1.05;
    final center = size.center(Offset.zero);
    final phaseScale = math.min(size.width, size.height) * .43 / bound;
    final timeScale = (size.height * .42) / bound;
    Offset phasePoint(List<double> v) =>
        center + Offset(v[0] * phaseScale, -v[1] * phaseScale);
    Offset timePoint(int i, int j) => Offset(
      10 +
          (size.width - 20) *
              (states.length == 1 ? 0 : i / (states.length - 1)),
      center.dy - states[i][j] * timeScale,
    );
    canvas.drawRect(Offset.zero & size, Paint()..color = c.surfaceContainerLow);
    final axes = Paint()
      ..color = c.outline
      ..strokeWidth = 1;
    canvas.drawLine(Offset(0, center.dy), Offset(size.width, center.dy), axes);
    if (phase)
      canvas.drawLine(
        Offset(center.dx, 0),
        Offset(center.dx, size.height),
        axes,
      );
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    if (phase) {
      for (final e in s.eigenvalues) {
        final v = e.direction;
        if (v != null) {
          final d = Offset(v[0], -v[1]) * math.max(size.width, size.height);
          canvas.drawLine(
            center - d,
            center + d,
            Paint()
              ..color = c.outlineVariant
              ..strokeWidth = 1.5,
          );
        }
      }
      _series(
        canvas,
        List.generate(states.length, (i) => phasePoint(states[i])),
        _blue,
      );
      canvas.drawCircle(
        phasePoint(states[selected]),
        5,
        Paint()..color = _green,
      );
    } else {
      for (var j = 0; j < 2; j++) {
        _series(
          canvas,
          List.generate(states.length, (i) => timePoint(i, j)),
          j == 0 ? _blue : _orange,
        );
        canvas.drawCircle(timePoint(selected, j), 4, Paint()..color = _green);
      }
    }
    canvas.restore();
    _label(canvas, '±${_number(bound)}', const Offset(5, 4), c.onSurface);
    if (phase) {
      _label(canvas, 'x₁', Offset(size.width - 20, center.dy + 3), c.onSurface);
      _label(canvas, 'x₂', Offset(center.dx + 4, 4), c.onSurface);
    } else {
      _label(canvas, '0', Offset(5, size.height - 17), c.onSurface);
      _label(
        canvas,
        '${_number(s.horizon)} ${s.mode == StateMode.continuous ? 's' : 'steps'}',
        Offset(math.max(5, size.width - 92), size.height - 17),
        c.onSurface,
      );
    }
  }

  void _series(Canvas canvas, List<Offset> points, Color color) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    if (s.mode == StateMode.continuous && points.length > 1) {
      final path = Path()..moveTo(points.first.dx, points.first.dy);
      for (final v in points.skip(1)) path.lineTo(v.dx, v.dy);
      canvas.drawPath(path, p);
    } else
      for (final v in points)
        canvas.drawCircle(v, 3, p..style = PaintingStyle.fill);
  }

  @override
  bool shouldRepaint(covariant _ResponsePainter old) =>
      old.s != s ||
      old.selected != selected ||
      old.phase != phase ||
      old.c != c;
}
