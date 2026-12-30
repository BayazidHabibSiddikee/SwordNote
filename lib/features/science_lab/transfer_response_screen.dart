import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'experiment_save_action.dart';
import 'experiment_snapshot.dart';
import 'transfer_response_study.dart';
import 'step_performance_study.dart';
import 'step_performance_screen.dart';

String _num(double n) => n == 0
    ? '0'
    : n.abs() >= 1e5 || n.abs() < 1e-4
    ? n.toStringAsExponential(4)
    : n.toStringAsPrecision(6);
const _forcedColor = Color(0xff337ccb),
    _freeColor = Color(0xffdd8142),
    _totalColor = Color(0xff219465);

class TransferResponseScreen extends StatefulWidget {
  const TransferResponseScreen({
    super.key,
    required this.source,
    required this.initial,
    this.onSave,
  });
  final String source;
  final TransferResponseStudy initial;
  final Future<void> Function(ExperimentSnapshot)? onSave;
  @override
  State<TransferResponseScreen> createState() => _TransferResponseScreenState();
}

class _TransferResponseScreenState extends State<TransferResponseScreen> {
  late final _numCtl = TextEditingController(
    text: '[${widget.initial.numerator.join(',')}]',
  );
  late final _denCtl = TextEditingController(
    text: '[${widget.initial.denominator.join(',')}]',
  );
  late final _amp = TextEditingController(
    text: widget.initial.amplitude.toString(),
  );
  late final _ic = TextEditingController(
    text: '[${widget.initial.initial.join(',')}]',
  );
  late final _time = TextEditingController(
    text: widget.initial.horizon.toString(),
  );
  late TransferInput _input = widget.initial.input;
  TransferResponseStudy? _study;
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
    for (final c in [_numCtl, _denCtl, _amp, _ic, _time]) c.dispose();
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
      final s = TransferResponseStudy.parse(
        'Transfer: ${_numCtl.text} / ${_denCtl.text}; input=${_input.name}; amplitude=${_input == TransferInput.free ? '0' : _amp.text}; initial=${_ic.text}; t=${_time.text}',
      );
      s.original.poles;
      s.external.poles;
      s.curve;
      _study = s;
      if (widget.onSave != null)
        _snapshot = ExperimentSnapshot.transferResponse(
          source: widget.source,
          study: s,
        );
    } on FormatException catch (e) {
      _error = e.message;
    }
  }

  Widget _field(TextEditingController c, String label, String k) => TextField(
    key: ValueKey(k),
    controller: c,
    minLines: 1,
    maxLines: 3,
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
    final s = _study, curve = s?.curve;
    return Scaffold(
      appBar: AppBar(title: const Text('Transfer function and response')),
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
            'Laplace models of linear ODEs',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const Text(
            'First- or second-order denominator, strictly proper numerator. Coefficients are in descending powers of s. Initial conditions are pre-input y(0⁻), and y′(0⁻) for second order. The external transfer function assumes zero initial conditions.',
          ),
          const SizedBox(height: 12),
          _field(_numCtl, 'Numerator [b₁,b₀] or [b₀]', 'transfer-num'),
          const SizedBox(height: 12),
          _field(_denCtl, 'Denominator [a₂,a₁,a₀] or [a₁,a₀]', 'transfer-den'),
          const SizedBox(height: 12),
          DropdownButtonFormField<TransferInput>(
            key: const ValueKey('transfer-input'),
            initialValue: _input,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Input'),
            items: const [
              DropdownMenuItem(
                value: TransferInput.step,
                child: Text('Step: amplitude × u(t)'),
              ),
              DropdownMenuItem(
                value: TransferInput.impulse,
                child: Text('Impulse: amplitude × δ(t)'),
              ),
              DropdownMenuItem(
                value: TransferInput.free,
                child: Text('Free: no external input'),
              ),
            ],
            onChanged: (v) {
              if (v != null)
                setState(() {
                  _input = v;
                  _invalidate();
                });
            },
          ),
          const SizedBox(height: 12),
          if (_input != TransferInput.free) ...[
            _field(_amp, 'Input amplitude', 'transfer-amplitude'),
            const SizedBox(height: 12),
          ],
          _field(
            _ic,
            'Initial conditions [y₀] or [y₀,y′₀]',
            'transfer-initial',
          ),
          const SizedBox(height: 12),
          _field(_time, 'Horizon t (0–100 seconds)', 'transfer-time'),
          const SizedBox(height: 12),
          FilledButton.icon(
            key: const ValueKey('transfer-calculate'),
            onPressed: () {
              FocusScope.of(context).unfocus();
              setState(_calculate);
            },
            icon: const Icon(Icons.calculate_outlined),
            label: const Text('Calculate transfer and response'),
          ),
          if (_dirty)
            const Text(
              'Inputs changed. Calculate again to update the response and save.',
            ),
          if (_error != null) Text(_error!, style: TextStyle(color: c.error)),
          if (s != null && curve != null) ...[
            const SizedBox(height: 16),
            if (s.input == TransferInput.step)
              OutlinedButton.icon(
                key: const ValueKey('open-step-performance'),
                icon: const Icon(Icons.straighten),
                label: const Text('Measure zero-state step response'),
                onPressed: () {
                  final perf = StepPerformanceStudy.fromTransfer(s);
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => StepPerformanceScreen(
                        source: perf.request,
                        initial: perf,
                        onSave: widget.onSave,
                      ),
                    ),
                  );
                },
              ),
            Text('ODE and Laplace derivation', style: title),
            SelectableText(s.ode, key: const ValueKey('transfer-ode')),
            SelectableText(
              s.laplaceInitial,
              key: const ValueKey('transfer-laplace'),
            ),
            SelectableText(s.inputTransform),
            SelectableText(
              s.transfer,
              key: const ValueKey('transfer-function'),
            ),
            const Text(
              'Zero-state term Y(s) = G(s)U(s). Zero-input term is the initial-condition polynomial divided by the original denominator. Their inverse transforms add.',
            ),
            SelectableText(
              s.impulseExpression,
              key: const ValueKey('transfer-impulse-expression'),
            ),
            const Text(
              'The expression is the unit-impulse response h(t), t ≥ 0. Unit step response is its time integral. The graph uses the entered amplitude and initial conditions.',
            ),
            if (s.canceled || s.zeroTransfer) ...[
              Text(
                s.zeroTransfer
                    ? 'Zero transfer: no external pole remains.'
                    : 'Exact common factor canceled at s = ${s.zero}.',
                key: const ValueKey('transfer-cancellation'),
              ),
              SelectableText('Reduced: ${s.reducedTransfer}'),
              const Text(
                'Cancellation changes the external transfer, not the original ODE free modes. Unstable canceled modes may still appear from nonzero initial conditions.',
              ),
            ],
            const SizedBox(height: 12),
            Text('Poles, zeros and stability', style: title),
            SelectableText(
              'Original denominator: ${s.original.rootKind}; ${s.original.stabilityLabel}',
            ),
            SelectableText(
              'Original roots: ${s.original.poles.map((p) => p.expression).join(', ')}',
            ),
            SelectableText(
              'External poles: ${s.external.poles.isEmpty ? 'none' : s.external.poles.map((p) => p.expression).join(', ')}',
            ),
            SelectableText(
              'External zero: ${s.zeroTransfer
                  ? 'zero transfer'
                  : s.zero == null
                  ? 'none'
                  : s.canceled
                  ? 'canceled (${s.zero})'
                  : s.zero}',
            ),
            Text(
              s.biboStable
                  ? 'External transfer BIBO stable'
                  : 'External transfer NOT BIBO stable',
              key: const ValueKey('transfer-bibo'),
              style: title,
            ),
            SelectableText(
              'DC gain G(0): ${s.dcGain ?? 'undefined (pole at zero)'}',
            ),
            if (s.stepFinal != null)
              SelectableText(
                'Zero-state step final value = ${s.stepFinal}',
                key: const ValueKey('transfer-final'),
              ),
            if (s.stepFinal != null &&
                s.original.stabilityLabel != 'Asymptotically stable')
              const Text(
                'This is a zero-state limit only, not necessarily the total output limit.',
              ),
            SizedBox(
              height: 150,
              child: CustomPaint(
                key: const ValueKey('transfer-pole-figure'),
                painter: _PoleZeroPainter(s, c),
                child: const SizedBox.expand(),
              ),
            ),
            const Text(
              '× external pole, ○ external zero, gray × canceled denominator root. Coordinates are approximate.',
            ),
            const SizedBox(height: 16),
            Text('Actual time response', style: title),
            if (curve.issue != null)
              Text(
                curve.issue!,
                key: const ValueKey('transfer-curve-issue'),
                style: TextStyle(color: c.error),
              )
            else ...[
              const Text(
                'Blue: zero-state (forced). Orange: zero-input (free). Green: total. Values are numerical estimates of the inverse Laplace response.',
              ),
              SelectableText(
                't = ${_num(curve.points[_sample].time)} s; forced = ${_num(curve.points[_sample].forced)}; free = ${_num(curve.points[_sample].free)}; total = ${_num(curve.points[_sample].total)}',
                key: const ValueKey('transfer-probe'),
              ),
              if (curve.points.length > 1)
                Slider(
                  key: const ValueKey('transfer-scrub'),
                  value: _sample.toDouble(),
                  max: (curve.points.length - 1).toDouble(),
                  divisions: curve.points.length - 1,
                  label: _num(curve.points[_sample].time),
                  onChanged: (v) => setState(() => _sample = v.round()),
                ),
              Semantics(
                label:
                    'Sampled transfer response. Selected time ${_num(curve.points[_sample].time)} seconds; total response ${_num(curve.points[_sample].total)}.',
                child: SizedBox(
                  height: 160,
                  child: CustomPaint(
                    key: const ValueKey('transfer-response-figure'),
                    painter: _CurvePainter(curve, _sample, c),
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
              SelectableText(
                'End of plotted interval: total = ${_num(curve.points.last.total)}',
              ),
              const Text(
                'Finite samples may not resolve very fast transients. The plotted final sample is not a steady-state proof.',
              ),
            ],
          ],
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

void _label(Canvas canvas, String text, Offset p, Color color) {
  final t = TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(color: color, fontSize: 11),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  t.paint(canvas, p);
}

class _PoleZeroPainter extends CustomPainter {
  const _PoleZeroPainter(this.s, this.c);
  final TransferResponseStudy s;
  final ColorScheme c;
  @override
  void paint(Canvas canvas, Size size) {
    var bound = 1.0;
    for (final p in s.original.poles)
      bound = math.max(bound, math.max(p.real.abs(), p.imaginary.abs()) * 1.25);
    final z = s.zero == null
        ? null
        : s.zero!.n.toDouble() / s.zero!.d.toDouble();
    if (z != null && z.isFinite) bound = math.max(bound, z.abs() * 1.25);
    final middle = size.center(Offset.zero),
        scale = math.min(size.width, size.height) * .43 / bound;
    Offset pt(double x, double y) => middle + Offset(x * scale, -y * scale);
    canvas.drawRect(Offset.zero & size, Paint()..color = c.surfaceContainerLow);
    canvas.drawRect(
      Rect.fromLTRB(0, 0, middle.dx, size.height),
      Paint()..color = _totalColor.withValues(alpha: .08),
    );
    final axes = Paint()
      ..color = c.outline
      ..strokeWidth = 1;
    canvas.drawLine(Offset(0, middle.dy), Offset(size.width, middle.dy), axes);
    canvas.drawLine(Offset(middle.dx, 0), Offset(middle.dx, size.height), axes);
    void cross(TransferPole p, Color color) {
      final q = pt(p.real, p.imaginary),
          pen = Paint()
            ..color = color
            ..strokeWidth = 2.6;
      canvas.drawLine(q + const Offset(-4, -4), q + const Offset(4, 4), pen);
      canvas.drawLine(q + const Offset(-4, 4), q + const Offset(4, -4), pen);
    }

    for (final p in s.original.poles) cross(p, c.outline);
    for (final p in s.external.poles) cross(p, _forcedColor);
    if (z != null && !s.canceled && !s.zeroTransfer)
      canvas.drawCircle(
        pt(z, 0),
        5,
        Paint()
          ..color = _freeColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    _label(canvas, 'Re', Offset(size.width - 21, middle.dy + 4), c.onSurface);
    _label(canvas, 'Im', Offset(middle.dx + 5, 4), c.onSurface);
    _label(canvas, '±${_num(bound)}', const Offset(5, 4), c.onSurface);
  }

  @override
  bool shouldRepaint(covariant _PoleZeroPainter old) =>
      old.s != s || old.c != c;
}

class _CurvePainter extends CustomPainter {
  const _CurvePainter(this.curve, this.selected, this.c);
  final ResponseCurve curve;
  final int selected;
  final ColorScheme c;
  @override
  void paint(Canvas canvas, Size size) {
    final points = curve.points;
    var bound = 1e-12;
    for (final p in points)
      bound = math.max(
        bound,
        math.max(p.total.abs(), math.max(p.forced.abs(), p.free.abs())),
      );
    bound *= 1.05;
    final mid = size.center(Offset.zero), scale = size.height * .43 / bound;
    Offset xy(int i, double y) => Offset(
      10 +
          (size.width - 20) *
              (points.length == 1 ? 0 : i / (points.length - 1)),
      mid.dy - y * scale,
    );
    canvas.drawRect(Offset.zero & size, Paint()..color = c.surfaceContainerLow);
    final axis = Paint()
      ..color = c.outline
      ..strokeWidth = 1;
    canvas.drawLine(Offset(0, mid.dy), Offset(size.width, mid.dy), axis);
    final getter = [
      (ResponsePoint p) => p.forced,
      (ResponsePoint p) => p.free,
      (ResponsePoint p) => p.total,
    ];
    final colors = [_forcedColor, _freeColor, _totalColor];
    for (var j = 0; j < getter.length; j++) {
      final path = Path();
      for (var i = 0; i < points.length; i++) {
        final q = xy(i, getter[j](points[i]));
        if (i == 0)
          path.moveTo(q.dx, q.dy);
        else
          path.lineTo(q.dx, q.dy);
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = colors[j]
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4,
      );
      canvas.drawCircle(
        xy(selected, getter[j](points[selected])),
        4,
        Paint()..color = colors[j],
      );
    }
    _label(canvas, '±${_num(bound)}', const Offset(5, 4), c.onSurface);
    _label(canvas, '0', Offset(5, size.height - 16), c.onSurface);
    _label(
      canvas,
      '${_num(points.last.time)} s',
      Offset(math.max(5, size.width - 88), size.height - 16),
      c.onSurface,
    );
  }

  @override
  bool shouldRepaint(covariant _CurvePainter old) =>
      old.curve != curve || old.selected != selected || old.c != c;
}
