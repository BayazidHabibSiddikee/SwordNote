import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'rc_sampling_study.dart';
import 'unit_circle_study.dart';
import 'unit_circle_screen.dart';
import 'vector_span_study.dart';
import 'z_transform_study.dart' show zNumber;
import 'experiment_snapshot.dart';
import 'experiment_save_action.dart';

String _n(double v) => v == 0 ? '0' : v.toStringAsPrecision(8);

class RcSamplingScreen extends StatefulWidget {
  const RcSamplingScreen({
    super.key,
    required this.source,
    required this.initial,
    this.onSave,
  });
  final String source;
  final RcSamplingStudy initial;
  final Future<void> Function(ExperimentSnapshot)? onSave;
  @override
  State<RcSamplingScreen> createState() => _RcSamplingState();
}

class _RcSamplingState extends State<RcSamplingScreen> {
  late final _input = TextEditingController(text: widget.initial.request);
  RcSamplingStudy? _study;
  ExperimentSnapshot? _snapshot;
  String? _error;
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

  void _calculate() {
    _study = null;
    _snapshot = null;
    _error = null;
    try {
      final s = RcSamplingStudy.parse(_input.text);
      _study = s;
      if (widget.onSave != null)
        _snapshot = ExperimentSnapshot.rcSampling(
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
    final s = _study, theme = Theme.of(context), colors = theme.colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('RC sampling comparison')),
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
            'Sampling and numerical approximation',
            style: theme.textTheme.titleLarge,
          ),
          const Text(
            'Ideal classroom RC scalar decay toward a constant held target. R is in ohms, C in µF, T in seconds. All methods begin at the same initial value at k=0 and first advance at k=1.',
          ),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('rc-sampling-input'),
            controller: _input,
            minLines: 3,
            maxLines: 6,
            decoration: const InputDecoration(
              labelText: 'Sampling request',
              border: OutlineInputBorder(),
            ),
            onChanged: (_) => setState(() {
              _study = null;
              _snapshot = null;
              _error = null;
            }),
          ),
          FilledButton(
            key: const ValueKey('rc-sampling-calculate'),
            onPressed: () => setState(_calculate),
            child: const Text('Compare sample methods'),
          ),
          if (_error != null)
            Text(_error!, style: TextStyle(color: colors.error)),
          if (s == null) const Text('Recalculate before saving.'),
          if (s != null) ...[
            SelectableText(
              'τ = ${s.tau} s; T = ${s.period} s; T/τ = ${s.ratio}',
              key: const ValueKey('rc-sampling-ratio'),
            ),
            const Text(
              'Analytic ideal: y(t)=target+(initial−target)exp(−t/τ). At t=kT, pole a=exp(−T/τ). Its numeric values are approximate; for every positive T/τ the ideal pole is strictly between 0 and 1.',
            ),
            SelectableText('Ideal pole ≈ ${_n(s.idealPole)}'),
            Text(
              'Numerical poles (exact rational)',
              style: theme.textTheme.titleMedium,
            ),
            const Text(
              'Let r=T/τ. Forward Euler: a=1−r. Backward Euler: a=1/(1+r). Trapezoidal: a=(2−r)/(2+r). For constant target, each method advances y[k+1]=a·y[k]+(1−a)·target.',
            ),
            for (final m in RcSamplingMethod.values)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SelectableText('${m.label}: a = ${s.coefficient(m)}'),
                      Text(
                        s.classification(m),
                        key: ValueKey('rc-sampling-class-${m.name}'),
                      ),
                      Text(
                        'Maximum error over displayed samples ≈ ${_n(s.maxError(m))} V',
                      ),
                    ],
                  ),
                ),
              ),
            const Text(
              'The classification concerns deviation from the constant target. If initial equals target, even a numerically growing deviation coefficient does not generate a deviation in exact arithmetic.',
            ),
            Wrap(
              spacing: 8,
              children: [
                for (final m in RcSamplingMethod.values)
                  ChoiceChip(
                    key: ValueKey('rc-sampling-method-${m.name}'),
                    label: Text(m.label),
                    selected: s.method == m,
                    onSelected: (_) => setState(() {
                      _input.text = s.withView(method: m).request;
                      _calculate();
                    }),
                  ),
              ],
            ),
            Slider(
              key: const ValueKey('rc-sampling-slider'),
              value: s.index.toDouble(),
              min: 0,
              max: s.horizon.toDouble(),
              divisions: s.horizon,
              label: s.index.toString(),
              onChanged: (v) => setState(() {
                _input.text = s.withView(index: v.round()).request;
                _calculate();
              }),
            ),
            SelectableText(
              'k = ${s.index}; t = ${s.selected.time} s',
              key: const ValueKey('rc-sampling-time'),
            ),
            SelectableText(
              'Ideal analytic sample ≈ ${_n(s.selected.ideal)} V',
              key: const ValueKey('rc-sampling-ideal'),
            ),
            SelectableText(
              '${s.method.label} exact recurrence: ${s.selected.value(s.method)} V',
              key: const ValueKey('rc-sampling-value'),
            ),
            SelectableText(
              'Signed error ≈ ${_n(s.selected.error(s.method))} V',
              key: const ValueKey('rc-sampling-error'),
            ),
            const Text(
              'Smooth line: analytic ideal evaluated between sample instants. Circles: ideal samples. Crosses: selected numerical samples, no interpolation, common vertical scale. Growing numerical samples can visually compress the ideal curve.',
            ),
            Semantics(
              label:
                  'Same-time comparison for ${s.method.label}, interval ${s.period} seconds, selected sample ${s.index}.',
              child: SizedBox(
                height: 260,
                child: CustomPaint(painter: _SamplingPainter(s, colors)),
              ),
            ),
            ExpansionTile(
              title: const Text('Exact numerical sample table'),
              children: [
                for (final p in s.samples)
                  SelectableText(
                    'k=${p.index}, t=${p.time} s\nideal ≈ ${_n(p.ideal)} V\nforward ${p.forward}; backward ${p.backward}; trapezoidal ${p.trapezoid}',
                  ),
              ],
            ),
            OutlinedButton(
              key: const ValueKey('rc-sampling-schur'),
              onPressed: () {
                try {
                  final u = UnitCircleStudy([
                    SpanFraction.one,
                    SpanFraction.zero - s.coefficient(s.method),
                  ]);
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => UnitCircleScreen(
                        source: u.request,
                        initial: u,
                        onSave: widget.onSave,
                      ),
                    ),
                  );
                } on FormatException catch (e) {
                  setState(() => _error = e.message);
                }
              },
              child: const Text('Classify selected numerical pole'),
            ),
            const Text(
              'Only ideal mathematical RC response for a constant held input. This is not hardware testing or a physical controller design.',
            ),
          ],
        ],
      ),
    );
  }
}

class _SamplingPainter extends CustomPainter {
  const _SamplingPainter(this.s, this.c);
  final RcSamplingStudy s;
  final ColorScheme c;
  @override
  void paint(Canvas canvas, Size size) {
    if (size.width < 40 || size.height < 60) return;
    final ideal = [for (var i = 0; i <= 20 * s.horizon; i++) s.idealAt(i / 20)];
    final values = s.samples.map((p) => zNumber(p.value(s.method))).toList();
    final low = [0.0, ...ideal, ...values].reduce(math.min),
        high = [0.0, ...ideal, ...values].reduce(math.max);
    final span = math.max(high - low, 1e-12),
        left = 24.0,
        top = 22.0,
        bottom = size.height - 27;
    Offset point(double k, double v) => Offset(
      left + k / s.horizon * (size.width - left - 12),
      bottom - (v - low) / span * (bottom - top),
    );
    final axis = Paint()
      ..color = c.outline
      ..strokeWidth = 1;
    final zero = point(0, 0).dy;
    canvas.drawLine(Offset(left, zero), Offset(size.width - 8, zero), axis);
    final trace = Paint()
      ..color = c.primary
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2;
    final first = point(0, ideal.first),
        path = Path()..moveTo(first.dx, first.dy);
    for (var i = 1; i < ideal.length; i++) {
      final p = point(i / 20, ideal[i]);
      path.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(path, trace);
    for (var i = 0; i < s.samples.length; i++) {
      final exact = point(i.toDouble(), s.samples[i].ideal),
          approx = point(i.toDouble(), values[i]);
      canvas.drawCircle(
        exact,
        i == s.index ? 4 : 2,
        Paint()..color = c.primary,
      );
      final mark = Paint()
        ..color = c.tertiary
        ..strokeWidth = i == s.index ? 3 : 1.5;
      canvas.drawLine(
        approx - const Offset(4, 4),
        approx + const Offset(4, 4),
        mark,
      );
      canvas.drawLine(
        approx + const Offset(4, -4),
        approx + const Offset(-4, 4),
        mark,
      );
    }
    void label(String text, Offset p) {
      final t = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(color: c.onSurface, fontSize: 11),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      t.paint(
        canvas,
        Offset(p.dx.clamp(0.0, math.max(0, size.width - t.width)), p.dy),
      );
    }

    label('${high.toStringAsPrecision(4)} V', const Offset(4, 0));
    label('${low.toStringAsPrecision(4)} V', Offset(4, bottom + 2));
    label('0 s', Offset(left, bottom + 15));
    label(
      '${_n(zNumber(s.samples.last.time))} s',
      Offset(size.width - 75, bottom + 15),
    );
  }

  @override
  bool shouldRepaint(covariant _SamplingPainter old) =>
      old.s != s || old.c != c;
}
