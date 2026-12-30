import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'experiment_snapshot.dart';
import 'experiment_save_action.dart';
import 'step_performance_study.dart';
import 'matrix_study.dart';

String performanceNumber(double? v) => v == null
    ? 'undefined'
    : v == 0
    ? '0'
    : v.abs() >= 1e5 || v.abs() < 1e-4
    ? v.toStringAsExponential(5)
    : v.toStringAsPrecision(7);
const _line = Color(0xff347dcc),
    _band = Color(0xff289b65),
    _rise = Color(0xffd98032),
    _peak = Color(0xff9759bf);

class StepPerformanceScreen extends StatefulWidget {
  const StepPerformanceScreen({
    super.key,
    required this.source,
    required this.initial,
    this.onSave,
  });
  final String source;
  final StepPerformanceStudy initial;
  final Future<void> Function(ExperimentSnapshot)? onSave;
  @override
  State<StepPerformanceScreen> createState() => _StepPerformanceScreenState();
}

class _StepPerformanceScreenState extends State<StepPerformanceScreen> {
  late final _num = TextEditingController(
    text: '[${widget.initial.transfer.numerator.join(',')}]',
  );
  late final _den = TextEditingController(
    text: '[${widget.initial.transfer.denominator.join(',')}]',
  );
  late final _amp = TextEditingController(
    text: widget.initial.transfer.amplitude.toString(),
  );
  late final _time = TextEditingController(
    text: widget.initial.transfer.horizon.toString(),
  );
  late int _tol = widget.initial.tolerancePercent;
  StepPerformanceStudy? _study;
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
    for (final c in [_num, _den, _amp, _time]) c.dispose();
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
      final s = StepPerformanceStudy.parse(
        'Performance: ${_num.text} / ${_den.text}; amplitude=${_amp.text}; t=${_time.text}; tolerance=$_tol',
      );
      s.metrics;
      s.plot;
      _study = s;
      if (widget.onSave != null)
        _snapshot = ExperimentSnapshot.stepPerformance(
          source: widget.source,
          study: s,
        );
    } on FormatException catch (e) {
      _error = e.message;
    }
  }

  Widget _field(TextEditingController c, String label, String key) => TextField(
    key: ValueKey(key),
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
    final s = _study, m = s?.metrics, plot = s?.plot;
    String time(double? v) {
      if (v == null) return 'not determined';
      return '${performanceNumber(v)} s${s != null && v > s.transfer.horizon ? ' (beyond plotted horizon)' : ''}';
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Step response measurements')),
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
            'Canonical zero-state step metrics',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const Text(
            'First- and second-order stable external transfer with constant numerator after exact cancellation. All initial conditions are zero in this lesson. A nonconstant numerator or zero output change does not use canonical formulas.',
          ),
          const SizedBox(height: 12),
          _field(
            _num,
            'Numerator (descending coefficients)',
            'performance-num',
          ),
          const SizedBox(height: 12),
          _field(
            _den,
            'Denominator (descending coefficients)',
            'performance-den',
          ),
          const SizedBox(height: 12),
          _field(_amp, 'Step amplitude', 'performance-amplitude'),
          const SizedBox(height: 12),
          _field(_time, 'Plot horizon (0–100 s)', 'performance-time'),
          const SizedBox(height: 12),
          DropdownButtonFormField<int>(
            key: const ValueKey('performance-tolerance'),
            initialValue: _tol,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Settling band'),
            items: [
              for (final v in [1, 2, 5, 10])
                DropdownMenuItem(
                  value: v,
                  child: Text('±$v% of final output change'),
                ),
            ],
            onChanged: (v) {
              if (v != null)
                setState(() {
                  _tol = v;
                  _invalidate();
                });
            },
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            key: const ValueKey('performance-calculate'),
            onPressed: () {
              FocusScope.of(context).unfocus();
              setState(_calculate);
            },
            icon: const Icon(Icons.calculate_outlined),
            label: const Text('Measure response'),
          ),
          if (_dirty)
            const Text(
              'Inputs changed. Measure again to update metrics and save.',
            ),
          if (_error != null) Text(_error!, style: TextStyle(color: c.error)),
          if (s != null && m != null && plot != null) ...[
            const SizedBox(height: 16),
            Text('Pole parameters', style: title),
            SelectableText(s.transfer.transfer),
            if (s.transfer.canceled || s.transfer.zeroTransfer) ...[
              SelectableText('Reduced external: ${s.transfer.reducedTransfer}'),
              const Text(
                'These metrics apply only to the zero-state external response. The original free modes may be unstable.',
              ),
            ],
            Text(s.regime, key: const ValueKey('performance-regime')),
            SelectableText(
              'External poles: ${s.transfer.external.poles.map((p) => p.expression).join(', ')}',
            ),
            if (s.naturalFrequency != null)
              SelectableText(
                'Natural frequency ωₙ = ${performanceNumber(s.naturalFrequency)} rad/s; damping ratio ζ = ${performanceNumber(s.dampingRatio)}',
                key: const ValueKey('performance-damping'),
              ),
            if (s.timeConstant != null)
              SelectableText(
                '${s.order == 1 ? 'Time constant τ (63.2% step)' : 'Dominant pole/envelope time constant'} = ${time(s.timeConstant)}',
              ),
            SelectableText(
              'External DC gain = ${s.transfer.dcGain ?? 'undefined'}',
            ),
            SelectableText(
              'Exact zero-state final output = ${s.transfer.stepFinal ?? 'not established'}',
              key: const ValueKey('performance-final'),
            ),
            const Text(
              'The final output is not automatically a tracking error; input and output may have different units.',
            ),
            const SizedBox(height: 16),
            if (m.issue != null)
              Text(
                m.issue!,
                key: const ValueKey('performance-issue'),
                style: TextStyle(color: c.error),
              )
            else ...[
              Text('Measured / analytical quantities', style: title),
              SelectableText(
                '10% crossing: ${time(m.t10)}; 90% crossing: ${time(m.t90)}',
                key: const ValueKey('performance-crossings'),
              ),
              SelectableText(
                '10–90% rise time: ${time(m.riseTime)}',
                key: const ValueKey('performance-rise'),
              ),
              SelectableText(
                'Peak time: ${m.peakTime == null ? 'no finite peak (monotonic)' : time(m.peakTime)}',
              ),
              SelectableText(
                'Percent overshoot: ${m.positiveOvershootBelowPrecision ? 'positive, below numerical range' : '${performanceNumber(m.overshootPercent)}%'}',
                key: const ValueKey('performance-overshoot'),
              ),
              SelectableText(
                '${s.tolerancePercent}% settling time: ${time(m.settlingTime)}',
                key: const ValueKey('performance-settling'),
              ),
              if (s.underdamped)
                SelectableText(
                  'Sufficient envelope bound: ${time(m.settlingBound)}',
                  key: const ValueKey('performance-envelope'),
                ),
              const Text(
                'Settling means all subsequent response values remain in the band, not just the last samples. For oscillatory motion the last crossing is located using analytical extrema; the envelope bound is sufficient, not the earliest time.',
              ),
              if (m.settlingTime == null)
                const Text(
                  'The last crossing cannot be resolved reliably at this precision. Use the sufficient bound instead.',
                ),
              if (plot.issue != null)
                Text(plot.issue!, style: TextStyle(color: c.error))
              else ...[
                const SizedBox(height: 16),
                Text('Normalized response (y / final output)', style: title),
                const Text(
                  'Orange: 10% and 90% crossings. Purple: peak. Green: settling band and calculated settling time when in view.',
                ),
                SelectableText(
                  't = ${performanceNumber(plot.samples[_sample].time)} s · ${performanceNumber(100 * plot.samples[_sample].normalized)}% of final · y ≈ ${performanceNumber(MatrixStudy.approximate(s.transfer.stepFinal!) * plot.samples[_sample].normalized)}',
                  key: const ValueKey('performance-probe'),
                ),
                if (plot.samples.length > 1)
                  Slider(
                    key: const ValueKey('performance-scrub'),
                    value: _sample.toDouble(),
                    max: (plot.samples.length - 1).toDouble(),
                    divisions: plot.samples.length - 1,
                    onChanged: (v) => setState(() => _sample = v.round()),
                  ),
                Semantics(
                  label:
                      'Step response performance plot. Selected time ${performanceNumber(plot.samples[_sample].time)} seconds; ${performanceNumber(100 * plot.samples[_sample].normalized)} percent of final; output approximately ${performanceNumber(MatrixStudy.approximate(s.transfer.stepFinal!) * plot.samples[_sample].normalized)}.',
                  child: SizedBox(
                    height: 160,
                    child: CustomPaint(
                      key: const ValueKey('performance-figure'),
                      painter: _PerformancePainter(s, _sample, c),
                      child: const SizedBox.expand(),
                    ),
                  ),
                ),
                const Text(
                  'The horizontal window is finite. Reported analytical times can be beyond it; drawn samples do not establish settling.',
                ),
              ],
            ],
            const SizedBox(height: 24),
          ],
        ],
      ),
    );
  }
}

void _label(Canvas canvas, String s, Offset p, Color c) {
  final t = TextPainter(
    text: TextSpan(
      text: s,
      style: TextStyle(color: c, fontSize: 11),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  t.paint(canvas, p);
}

class _PerformancePainter extends CustomPainter {
  const _PerformancePainter(this.s, this.index, this.c);
  final StepPerformanceStudy s;
  final int index;
  final ColorScheme c;
  @override
  void paint(Canvas canvas, Size size) {
    final points = s.plot.samples, m = s.metrics, h = s.transfer.horizon;
    var maxY = 1 + s.tolerance;
    for (final p in points) maxY = math.max(maxY, p.normalized);
    maxY *= 1.08;
    final rect = Rect.fromLTRB(30, 12, size.width - 12, size.height - 25);
    double xx(double t) => rect.left + rect.width * (h == 0 ? 0 : t / h);
    double yy(double y) => rect.bottom - rect.height * y / maxY;
    Offset p(double t, double y) => Offset(xx(t), yy(y));
    canvas.drawRect(Offset.zero & size, Paint()..color = c.surfaceContainerLow);
    canvas.drawRect(
      Rect.fromLTRB(
        rect.left,
        yy(1 + s.tolerance),
        rect.right,
        yy(1 - s.tolerance),
      ),
      Paint()..color = _band.withValues(alpha: .13),
    );
    final guide = Paint()
      ..color = c.outline
      ..strokeWidth = 1;
    canvas.drawLine(p(0, 0), p(h, 0), guide);
    canvas.drawLine(p(0, 0), p(0, maxY), guide);
    canvas.drawLine(
      p(0, 1),
      p(h, 1),
      Paint()
        ..color = _band
        ..strokeWidth = 1,
    );
    for (final (time, y) in [(m.t10, .1), (m.t90, .9)]) {
      if (time != null && time <= h) {
        canvas.drawLine(
          p(0, y),
          p(time, y),
          Paint()
            ..color = _rise
            ..strokeWidth = 1.2,
        );
        canvas.drawLine(
          p(time, 0),
          p(time, y),
          Paint()
            ..color = _rise
            ..strokeWidth = 1.2,
        );
        canvas.drawCircle(p(time, y), 4, Paint()..color = _rise);
      }
    }
    if (m.peakTime != null && m.peakTime! <= h) {
      canvas.drawCircle(
        p(m.peakTime!, 1 + (m.overshootPercent ?? 0) / 100),
        4,
        Paint()..color = _peak,
      );
    }
    if (m.settlingTime != null && m.settlingTime! <= h) {
      canvas.drawLine(
        p(m.settlingTime!, 0),
        p(m.settlingTime!, maxY),
        Paint()
          ..color = _band
          ..strokeWidth = 1.5,
      );
    }
    final path = Path();
    for (final (i, v) in points.indexed) {
      final q = p(v.time, v.normalized);
      if (i == 0)
        path.moveTo(q.dx, q.dy);
      else
        path.lineTo(q.dx, q.dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = _line
        ..strokeWidth = 2.5
        ..style = PaintingStyle.stroke,
    );
    canvas.drawCircle(
      p(points[index].time, points[index].normalized),
      4,
      Paint()..color = _line,
    );
    _label(canvas, '0', Offset(7, yy(0) - 6), c.onSurface);
    _label(canvas, '100%', Offset(0, yy(1) - 6), c.onSurface);
    _label(canvas, '0 s', Offset(rect.left, rect.bottom + 4), c.onSurface);
    _label(
      canvas,
      '${performanceNumber(h)} s',
      Offset(math.max(rect.left, rect.right - 76), rect.bottom + 4),
      c.onSurface,
    );
  }

  @override
  bool shouldRepaint(covariant _PerformancePainter old) =>
      old.s != s || old.index != index || old.c != c;
}
