import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'experiment_save_action.dart';
import 'experiment_snapshot.dart';
import 'frequency_crossover_study.dart';
import 'frequency_response_study.dart';
import 'nyquist_study.dart';
import 'nyquist_criterion_screen.dart';
import 'vector_span_study.dart';
import 'study_visual_frame.dart';

String _n(double x) => x == 0 ? '0' : x.toStringAsPrecision(5);
String _complex(ComplexFraction? r) => r == null
    ? 'undefined (pole)'
    : 'real = ${r.real}; imaginary = ${r.imaginary}';

class NyquistScreen extends StatefulWidget {
  const NyquistScreen({
    super.key,
    required this.source,
    required this.initial,
    this.onSave,
  });
  final String source;
  final FrequencyResponseStudy initial;
  final Future<void> Function(ExperimentSnapshot)? onSave;
  @override
  State<NyquistScreen> createState() => _NyquistScreenState();
}

class _NyquistScreenState extends State<NyquistScreen> {
  late final _input = TextEditingController(
    text: widget.initial.request.replaceFirst('Bode:', 'Nyquist:'),
  );
  NyquistStudy? _study;
  ExperimentSnapshot? _snapshot;
  CrossoverAnalysis? _crossovers;
  CriticalFrequencyAnalysis? _critical;
  String? _error, _criticalError, _crossError;
  bool _dirty = false, _focus = false, _negative = false;
  int? _sample;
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
    _crossovers = null;
    _critical = null;
    _sample = null;
    _error = null;
    _criticalError = null;
    _crossError = null;
    _dirty = true;
  }

  void _calculate() {
    _invalidate();
    _dirty = false;
    try {
      final s = FrequencyResponseStudy.parse(_input.text),
          study = NyquistStudy(s);
      study.samples;
      _study = study;
      try {
        _critical = study.critical;
      } on FormatException catch (e) {
        _criticalError = e.message;
      }
      try {
        _crossovers = study.crossovers;
      } on FormatException catch (e) {
        _crossError = e.message;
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

  SpanFraction _signed(SpanFraction v) => _negative ? SpanFraction.zero - v : v;
  @override
  Widget build(BuildContext context) {
    final study = _study,
        colors = Theme.of(context).colorScheme,
        title = Theme.of(context).textTheme.titleMedium;
    final s = study?.response;
    final view = study == null
        ? null
        : (_focus ? NyquistStudy.criticalViewport : study.fullViewport);
    final selected = s == null
        ? null
        : _signed(
            _sample == null
                ? s.probe
                : study!.samples[_sample!].point.frequency,
          );
    final selectedValue = selected == null ? null : study!.atSigned(selected);
    final probeCoordinate = NyquistCoordinate.fromExact(selectedValue);
    return Scaffold(
      appBar: AppBar(title: const Text('Nyquist complex response')),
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
            'Complex-plane frequency locus',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const Text(
            'Plot H(jω) as real and imaginary coordinates on equal scales. Both signs of ω are shown using complex conjugacy for real coefficients. This is a bounded sampled frequency locus, not a complete Nyquist contour.',
          ),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('nyquist-input'),
            controller: _input,
            minLines: 3,
            maxLines: 6,
            decoration: const InputDecoration(
              labelText: 'Nyquist request',
              border: OutlineInputBorder(),
            ),
            onChanged: (_) => setState(_invalidate),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            key: const ValueKey('nyquist-calculate'),
            onPressed: () {
              FocusScope.of(context).unfocus();
              setState(_calculate);
            },
            icon: const Icon(Icons.calculate_outlined),
            label: const Text('Calculate complex-plane response'),
          ),
          if (_dirty) const Text('Inputs changed. Recalculate before saving.'),
          if (_error != null)
            Text(_error!, style: TextStyle(color: colors.error)),
          if (study != null &&
              s != null &&
              view != null &&
              selected != null) ...[
            const SizedBox(height: 12),
            SelectableText(
              'Original H(s)=(${s.numerator.text})/(${s.denominator.text})',
            ),
            if (s.canceled) ...[
              SelectableText(
                'Reduced H(s)=(${s.reducedNumerator.text})/(${s.reducedDenominator.text})',
              ),
              const Text(
                'Exact common factors canceled for the external locus. The original expression can still be undefined at canceled frequencies.',
              ),
            ],
            SwitchListTile(
              key: const ValueKey('nyquist-focus'),
              contentPadding: EdgeInsets.zero,
              title: const Text('Zoom near −1 + j0'),
              subtitle: const Text(
                'Fixed equal-scale viewport; no edge clamping.',
              ),
              value: _focus,
              onChanged: (v) => setState(() => _focus = v),
            ),
            Semantics(
              label: 'Nyquist complex-plane plot, equal scales; positive and negative frequency branches',
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: StudyVisualFrame(
                    aspectRatio: 1,
                    child: CustomPaint(
                      key: const ValueKey('nyquist-plot'),
                      painter: _NyquistPainter(
                        study,
                        view,
                        colors,
                        probeCoordinate,
                        _critical,
                        _crossovers,
                      ),
                      child: const SizedBox.expand(),
                    ),
                  ),
                ),
              ),
            ),
            Wrap(
              spacing: 12,
              runSpacing: 4,
              children: [
                _legend(colors.primary, '+ω solid'),
                _legend(colors.tertiary, '−ω dashed'),
                _legend(colors.error, '−1 / exact hits'),
                _legend(colors.secondary, 'Probe ring'),
              ],
            ),
            const Text(
              'A unit circle is a reference. Dots mark approximate crossover coordinates, not additional curve samples. Increasing |ω| is sampled from min to max on each branch; real-axis branches may overlap. Neither branch is closed or connected through infinity.',
            ),
            Text(
              '${study.omitted(view)} of ${study.samples.length} positive-frequency samples outside numeric/plot bounds or undefined. ${study.samples.where((p) => p.breakBefore).length} pole-containing intervals skipped. The mirrored branch shares these gaps.',
              key: const ValueKey('nyquist-gaps'),
            ),
            const SizedBox(height: 8),
            Text('Explore a frequency', style: title),
            SwitchListTile(
              key: const ValueKey('nyquist-negative'),
              contentPadding: EdgeInsets.zero,
              title: const Text('Negative-frequency probe'),
              value: _negative,
              onChanged: (v) => setState(() => _negative = v),
            ),
            Slider(
              key: const ValueKey('nyquist-sample'),
              min: 0,
              max: 120,
              divisions: 120,
              value: (_sample ?? _nearest(study, s.probe)).toDouble(),
              label:
                  'ω ≈ ${_n(study.samples[_sample ?? _nearest(study, s.probe)].point.omega)} rad/s',
              onChanged: (v) => setState(() => _sample = v.round()),
            ),
            TextButton(
              key: const ValueKey('nyquist-reset-probe'),
              onPressed: () => setState(() => _sample = null),
              child: const Text('Return to exact saved probe'),
            ),
            SelectableText(
              'ω = $selected rad/s (≈ ${_n(FrequencyResponseStudy.number(selected))})',
              key: const ValueKey('nyquist-omega'),
            ),
            SelectableText(
              'H(jω): ${_complex(selectedValue)}',
              key: const ValueKey('nyquist-probe'),
            ),
            Text(
              s.originalDefinedAt(selected) ? 'Original expression defined.' : 'Original expression undefined; reduced continuation only when finite.',
              key: const ValueKey('nyquist-original-status'),
            ),
            if (probeCoordinate == null || !view.includes(probeCoordinate))
              const Text(
                'Selected response is undefined or outside this viewport; no marker is clamped to the edge.',
              ),
            const Text(
              'The slider explores temporary samples. To save a different exact probe, edit probe= in the request and recalculate.',
            ),
            const SizedBox(height: 16),
            Text('Endpoints and critical point', style: title),
            SelectableText(
              'DC (ω=0): ${_complex(study.dc)}; original ${s.originalDefinedAt(SpanFraction.zero) ? "defined" : "undefined"}',
              key: const ValueKey('nyquist-dc'),
            ),
            SelectableText(
              'Limit as |ω|→∞: real = ${study.infinity}; imaginary = 0',
              key: const ValueKey('nyquist-infinity'),
            ),
            const Text(
              'DC and the high-frequency limit are mathematical references, not artificial joining segments.',
            ),
            if (_criticalError != null)
              Text(
                'Exact −1 analysis unavailable: $_criticalError',
                style: TextStyle(color: colors.error),
              ),
            if (_critical != null) ...[
              Text(
                _critical!.everywhere
                    ? 'Reduced H(jω) = −1 everywhere.'
                    : 'Exact −1 hits: ${_critical!.points.length} positive-frequency point(s) within the range; ${_critical!.globalCount} globally.',
                key: const ValueKey('nyquist-critical-count'),
              ),
              if (_critical!.dcHit) const Text('DC separately equals −1.'),
              for (final p in _critical!.points)
                ExpansionTile(
                  title: Text(
                    'ω ≈ ${p.interval.omega.toStringAsPrecision(12)} rad/s${p.originalUndefined ? " (original singular)" : ""}',
                  ),
                  children: [
                    SelectableText('Certified t = ω²: ${p.interval.label}'),
                  ],
                ),
            ],
            if (_crossError != null)
              Text(
                'Crossover markers unavailable: $_crossError',
                style: TextStyle(color: colors.error),
              ),
            if (_crossovers != null)
              Text(
                '${_crossovers!.gain.length} isolated unity-gain and ${_crossovers!.negativeReal.length} isolated negative-real points in range. All shown markers are approximate positions; exact −1 condition is calculated independently.',
                key: const ValueKey('nyquist-crossovers'),
              ),
            const Text(
              'No winding or encirclement count is inferred from these finite samples. The Nyquist stability criterion needs a specified loop, the full contour, and treatment of poles on it. This worksheet does not establish internal stability.',
            ),
            OutlinedButton.icon(
              key: const ValueKey('open-nyquist-criterion'),
              icon: const Icon(Icons.calculate_outlined),
              label: const Text('Study the mathematical Nyquist criterion'),
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => NyquistCriterionScreen(
                      source: s.request.replaceFirst(
                        'Bode:',
                        'Nyquist criterion:',
                      ),
                      initial: s,
                      onSave: widget.onSave,
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 24),
          ],
        ],
      ),
    );
  }

  int _nearest(NyquistStudy s, SpanFraction probe) {
    final w = FrequencyResponseStudy.number(probe);
    if (w <= s.samples.first.point.omega) return 0;
    if (w >= s.samples.last.point.omega) return 120;
    var best = 0, distance = double.infinity;
    for (final (i, p) in s.samples.indexed) {
      final d = (math.log(p.point.omega) - math.log(w)).abs();
      if (d < distance) {
        distance = d;
        best = i;
      }
    }
    return best;
  }

  Widget _legend(Color c, String label) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(width: 12, height: 12, color: c),
      const SizedBox(width: 4),
      Flexible(child: Text(label)),
    ],
  );
}

class _NyquistPainter extends CustomPainter {
  _NyquistPainter(
    this.study,
    this.view,
    this.colors,
    this.selected,
    this.critical,
    this.crossovers,
  );
  final NyquistStudy study;
  final NyquistViewport view;
  final ColorScheme colors;
  final NyquistCoordinate? selected;
  final CriticalFrequencyAnalysis? critical;
  final CrossoverAnalysis? crossovers;
  @override
  void paint(Canvas canvas, Size size) {
    final width = math.min(size.width, size.height) - 88;
    if (width <= 0) return;
    final rect = Rect.fromCenter(
      center: Offset(size.width / 2 + 10, size.height / 2 - 4),
      width: width,
      height: width,
    );
    final scale = width / 2;
    Offset point(NyquistCoordinate c) => Offset(
      rect.center.dx + (c.real - view.centerReal) / view.halfExtent * scale,
      rect.center.dy - c.imaginary / view.halfExtent * scale,
    );
    void label(String text, Offset off, {bool center = false}) {
      final tp = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(fontSize: 10, color: colors.onSurface),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, center ? off - Offset(tp.width / 2, 0) : off);
    }

    final grid = Paint()
      ..color = colors.outlineVariant
      ..strokeWidth = 1;
    for (var i = 0; i <= 4; i++) {
      final f = (i - 2) / 2,
          x = view.centerReal + view.halfExtent * f,
          y = view.halfExtent * f;
      final a = point(NyquistCoordinate(x, -view.halfExtent)),
          b = point(NyquistCoordinate(view.centerReal - view.halfExtent, y));
      canvas.drawLine(a, Offset(a.dx, rect.top), grid);
      canvas.drawLine(b, Offset(rect.right, b.dy), grid);
      if (i.isEven) {
        label(
          x.toStringAsPrecision(3),
          Offset(a.dx, rect.bottom + 3),
          center: true,
        );
        label(y.toStringAsPrecision(3), Offset(0, b.dy - 6));
      }
    }
    label('Real', Offset(rect.center.dx, rect.bottom + 18), center: true);
    label('Imaginary', Offset(rect.left, rect.top - 16));
    canvas.save();
    canvas.clipRect(rect);
    final axis = Paint()
      ..color = colors.outline
      ..strokeWidth = 1.3;
    final zero = point(const NyquistCoordinate(0, 0));
    if (zero.dx >= rect.left && zero.dx <= rect.right)
      canvas.drawLine(
        Offset(zero.dx, rect.top),
        Offset(zero.dx, rect.bottom),
        axis,
      );
    canvas.drawLine(
      Offset(rect.left, zero.dy),
      Offset(rect.right, zero.dy),
      axis,
    );
    final circle = Paint()
      ..color = colors.outline
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    canvas.drawCircle(zero, scale / view.halfExtent, circle);
    final plus = Paint()
      ..color = colors.primary
      ..strokeWidth = 2;
    final minus = Paint()
      ..color = colors.tertiary
      ..strokeWidth = 2;
    for (final segment in study.segments(view)) {
      final a = segment.from.coordinate!, b = segment.to.coordinate!;
      canvas.drawLine(point(a), point(b), plus);
      final u = point(a.conjugate),
          v = point(b.conjugate),
          d = v - u,
          length = d.distance;
      if (length < .001) continue;
      // Dashed across each segment, including very short segments.
      final steps = math.max(1, (length / 5).ceil());
      for (var k = 0; k < steps; k++)
        canvas.drawLine(
          u + d * (k / steps),
          u + d * ((k + .58) / steps),
          minus,
        );
    }
    // Draw samples even when a discontinuity prevents a full segment.
    for (final p in study.samples) {
      final c = p.coordinate;
      if (c != null && view.includes(c)) {
        canvas.drawCircle(point(c), 1.1, plus);
        canvas.drawCircle(point(c.conjugate), .8, minus);
      }
    }
    final criticalCoord = const NyquistCoordinate(-1, 0);
    final ref = point(criticalCoord),
        alert = Paint()
          ..color = colors.error
          ..strokeWidth = 1.8;
    if (view.includes(criticalCoord)) {
      canvas.drawLine(
        ref - const Offset(5, 5),
        ref + const Offset(5, 5),
        alert,
      );
      canvas.drawLine(
        ref - const Offset(5, -5),
        ref + const Offset(5, -5),
        alert,
      );
      if (critical?.everywhere == true ||
          (critical?.points.isNotEmpty ?? false)) {
        canvas.drawCircle(
          ref,
          8,
          Paint()
            ..color = colors.error
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
      }
    }
    final dots = Paint()
      ..color = colors.outline
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    void crossover(NyquistCoordinate c) {
      if (view.includes(c)) {
        canvas.drawCircle(point(c), 3, dots);
        canvas.drawCircle(point(c.conjugate), 3, dots);
      }
    }

    for (final p in crossovers?.gain ?? <CrossoverPoint>[]) {
      if (p.phaseDegrees != null) {
        final r = p.phaseDegrees! * math.pi / 180;
        crossover(NyquistCoordinate(math.cos(r), math.sin(r)));
      }
    }
    for (final p in crossovers?.negativeReal ?? <CrossoverPoint>[]) {
      if (p.gainDb != null)
        crossover(
          NyquistCoordinate(-math.pow(10, p.gainDb! / 20).toDouble(), 0),
        );
    }
    if (selected != null && view.includes(selected!))
      canvas.drawCircle(
        point(selected!),
        6,
        Paint()
          ..color = colors.secondary
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5,
      );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _NyquistPainter old) =>
      old.study != study ||
      old.view != view ||
      old.selected != selected ||
      old.colors != colors ||
      old.critical != critical ||
      old.crossovers != crossovers;
}
