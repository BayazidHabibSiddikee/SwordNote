import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'root_locus_study.dart';
import 'vector_span_study.dart';
import 'experiment_snapshot.dart';
import 'experiment_save_action.dart';
import 'routh_stability_screen.dart';
import 'nyquist_criterion_screen.dart';
import 'frequency_response_study.dart';

class RootLocusScreen extends StatefulWidget {
  const RootLocusScreen({
    super.key,
    required this.source,
    required this.initial,
    this.onSave,
  });
  final String source;
  final RootLocusStudy initial;
  final Future<void> Function(ExperimentSnapshot)? onSave;
  @override
  State<RootLocusScreen> createState() => _RootLocusState();
}

class _RootLocusState extends State<RootLocusScreen> {
  late final _input = TextEditingController(text: widget.initial.request);
  RootLocusStudy? _study;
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
      final s = RootLocusStudy.parse(_input.text);
      s.analysis;
      s.tracks;
      _study = s;
      if (widget.onSave != null)
        _snapshot = ExperimentSnapshot.rootLocus(
          source: widget.source,
          study: s,
        );
    } on FormatException catch (e) {
      _study = null;
      _error = e.message;
    }
  }

  void _setGain(int i) {
    final s = _study!;
    try {
      final updated = s.withGain(s.gainAt(i));
      _input.text = updated.request;
      _calculate();
    } on FormatException catch (e) {
      _error = e.message;
    }
  }

  double _v(SpanFraction f) => f.n.toDouble() / f.d.toDouble();
  @override
  Widget build(BuildContext context) {
    final s = _study, theme = Theme.of(context), colors = theme.colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Root locus')),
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
          Text('Pole trajectories', style: theme.textTheme.titleLarge),
          const Text(
            'Abstract negative-feedback characteristic D(s)+K=0. This lesson supports monic quadratics and shifted repeated cubics only. Counted roots include multiplicity.',
          ),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('locus-input'),
            controller: _input,
            minLines: 3,
            maxLines: 6,
            decoration: const InputDecoration(
              labelText: 'Root locus request',
              border: OutlineInputBorder(),
            ),
            onChanged: (_) => setState(() {
              _study = null;
              _snapshot = null;
              _error = null;
            }),
          ),
          FilledButton(
            key: const ValueKey('locus-calculate'),
            onPressed: () => setState(_calculate),
            child: const Text('Calculate root locus'),
          ),
          if (_error != null)
            Text(_error!, style: TextStyle(color: colors.error)),
          if (s == null)
            const Text('Recalculate to see and save the selected gain.'),
          if (s != null) ...[
            SelectableText('K = ${s.gain}', key: const ValueKey('locus-gain')),
            Slider(
              key: const ValueKey('locus-slider'),
              value: ((_v(s.gain) - _v(s.min)) / (_v(s.max) - _v(s.min)) * 120)
                  .clamp(0.0, 120.0),
              min: 0,
              max: 120,
              divisions: 120,
              label: s.gain.toString(),
              onChanged: (value) => setState(() => _setGain(value.round())),
            ),
            Text('Displayed gain interval: ${s.min} to ${s.max}'),
            SelectableText(s.characteristic.expression),
            Text(
              s.analysis.classification,
              key: const ValueKey('locus-classification'),
            ),
            Text(
              'Left: ${s.analysis.left} · axis: ${s.analysis.axis} · right: ${s.analysis.right}',
              key: const ValueKey('locus-counts'),
            ),
            Text(s.meetingLabel),
            Text(s.boundaryLabel),
            const Text(
              'Tracks follow increasing K over the selected interval; circles mark the interval start, crosses mark the selected roots. Coincident roots share a marker. Curves show approximate locations; exact expressions and Routh counts below determine classification.',
            ),
            Semantics(
              label:
                  'Complex plane pole trajectories: real axis horizontal, imaginary axis vertical. Selected root counts left ${s.analysis.left}, axis ${s.analysis.axis}, right ${s.analysis.right}.',
              child: SizedBox(
                height: 260,
                child: CustomPaint(painter: _LocusPainter(s, colors)),
              ),
            ),
            for (final p in s.poles)
              SelectableText(
                's = ${p.expression} ≈ ${p.real.toStringAsPrecision(7)} + i(${p.imaginary.toStringAsPrecision(7)})',
              ),
            if (s.gain.isZero)
              const Text(
                'K=0: external numerator is zero. The characteristic still has the original D roots; cancellation is not a claim about internal stability.',
              ),
            OutlinedButton(
              onPressed: () {
                final r = s.characteristic;
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => RouthStabilityScreen(
                      source: r.request,
                      initial: r,
                      onSave: widget.onSave,
                    ),
                  ),
                );
              },
              child: const Text('Verify with Routh table'),
            ),
            OutlinedButton(
              onPressed: () {
                try {
                  final n = FrequencyResponseStudy.parse(s.nyquistRequest);
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => NyquistCriterionScreen(
                        source: s.nyquistRequest,
                        initial: n,
                        onSave: widget.onSave,
                      ),
                    ),
                  );
                } on FormatException catch (e) {
                  setState(() => _error = e.message);
                }
              },
              child: const Text('Compare Nyquist criterion'),
            ),
            const Text(
              'Algebraic classroom study; not a general root solver or physical system model.',
            ),
          ],
        ],
      ),
    );
  }
}

class _LocusPainter extends CustomPainter {
  const _LocusPainter(this.study, this.colors);
  final RootLocusStudy study;
  final ColorScheme colors;
  @override
  void paint(Canvas canvas, Size size) {
    final points = study.tracks.expand((p) => p).toList();
    final xmin = points.fold(0.0, (v, p) => math.min(v, p.real)),
        xmax = points.fold(0.0, (v, p) => math.max(v, p.real));
    final y = points.fold(0.0, (v, p) => math.max(v, p.imaginary.abs()));
    final scale =
        math.min(
          (size.width - 36) / math.max(xmax - xmin, 1e-9),
          (size.height - 40) / math.max(2 * y, 1e-9),
        ) *
        0.85;
    Offset project(LocusPole p) => Offset(
      size.width / 2 + (p.real - (xmin + xmax) / 2) * scale,
      size.height / 2 - p.imaginary * scale,
    );
    final o = project(const LocusPole(0, 0, ''));
    final axis = Paint()
      ..color = colors.outline
      ..strokeWidth = 1;
    canvas.drawLine(Offset(10, o.dy), Offset(size.width - 10, o.dy), axis);
    canvas.drawLine(Offset(o.dx, 10), Offset(o.dx, size.height - 10), axis);
    void label(String text, Offset pos) {
      final p = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(color: colors.onSurface, fontSize: 11),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      p.paint(canvas, pos);
    }

    label('Re', Offset(size.width - 24, o.dy + 4));
    label('Im', Offset(o.dx + 3, 4));
    label('0', o + const Offset(3, 3));
    final unit = math
        .pow(10, (math.log(48 / scale) / math.ln10).floor())
        .toDouble();
    final bar = unit * scale;
    if (bar >= 4 && bar < size.width - 20) {
      final p = Offset(12, size.height - 17);
      canvas.drawLine(p, p + Offset(bar, 0), axis);
      canvas.drawLine(p - const Offset(0, 3), p + const Offset(0, 3), axis);
      canvas.drawLine(p + Offset(bar, -3), p + Offset(bar, 3), axis);
      label('${unit.toStringAsPrecision(2)} units', p - const Offset(0, 15));
    }
    for (final track in study.tracks) {
      final paint = Paint()
        ..color = colors.primary
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2;
      final start = project(track.first),
          path = Path()..moveTo(start.dx, start.dy);
      for (final p in track.skip(1)) {
        final q = project(p);
        path.lineTo(q.dx, q.dy);
      }
      canvas.drawPath(path, paint);
      canvas.drawCircle(start, 4, paint);
    }
    final selected = Paint()
      ..color = colors.tertiary
      ..strokeWidth = 2.7;
    for (final p in study.poles) {
      final q = project(p);
      canvas.drawLine(q - const Offset(5, 5), q + const Offset(5, 5), selected);
      canvas.drawLine(
        q + const Offset(-5, 5),
        q + const Offset(5, -5),
        selected,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _LocusPainter oldDelegate) =>
      oldDelegate.study != study || oldDelegate.colors != colors;
}
