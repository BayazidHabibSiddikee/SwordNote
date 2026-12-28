import 'package:flutter/material.dart';

import 'probability_calibration_study.dart';
import 'vector_span_study.dart';
import 'joint_probability_study.dart' show probabilityNumber;
import 'experiment_snapshot.dart';
import 'experiment_save_action.dart';

class ProbabilityCalibrationScreen extends StatefulWidget {
  const ProbabilityCalibrationScreen({
    super.key,
    required this.source,
    required this.initial,
    this.onSave,
  });
  final String source;
  final ProbabilityCalibrationStudy initial;
  final Future<void> Function(ExperimentSnapshot)? onSave;
  @override
  State<ProbabilityCalibrationScreen> createState() => _CalibrationState();
}

class _CalibrationState extends State<ProbabilityCalibrationScreen> {
  late final _input = TextEditingController(text: widget.initial.request);
  ProbabilityCalibrationStudy? _study;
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
    _error = null;
    try {
      _study = ProbabilityCalibrationStudy.parse(_input.text);
    } on FormatException catch (e) {
      _error = e.message;
    }
  }

  void _select(ProbabilityCalibrationStudy s) {
    _study = s;
    _input.text = s.request;
    _error = null;
  }

  String value(SpanFraction? v) => v == null
      ? 'undefined'
      : '$v (≈ ${probabilityNumber(v).toStringAsPrecision(6)})';
  Widget metrics(String label, CalibrationMetrics m, String key) => Card(
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Predictor $label',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          SelectableText(
            'Brier score = ${value(m.brier)}',
            key: ValueKey('$key-brier'),
          ),
          SelectableText(
            'Binned mean absolute gap = ${value(m.ece)}',
            key: ValueKey('$key-ece'),
          ),
          Text('Mean probability − prevalence = ${value(m.signedBias)}'),
          Text('Accuracy at threshold 1/2: ${m.classification.accuracy}'),
          Text(
            'ROC AUC: ${value(m.ranking.rocAuc)}; average precision: ${value(m.ranking.averagePrecision)}',
          ),
        ],
      ),
    ),
  );
  Widget bin(String label, ReliabilityBin b) => Text(
    '$label: n=${b.count}, positives=${b.positives}; mean forecast ${b.meanForecast ?? "undefined"}; observed rate ${b.observed ?? "undefined"}; signed gap ${b.gap ?? "undefined"}',
  );
  @override
  Widget build(BuildContext context) {
    final s = _study, c = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Probability calibration')),
      bottomNavigationBar: widget.onSave == null
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
                child: ExperimentSaveAction(
                  snapshot: null,
                  capture: s == null
                      ? null
                      : () => ExperimentSnapshot.probabilityCalibration(
                          source: widget.source,
                          study: s,
                        ),
                  onSave: widget.onSave!,
                ),
              ),
            ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Compare two sets of supplied probabilities against the same observed binary labels. Ranking or classification can agree even if probability errors differ. Reliability points describe these finite observations only, not proof of calibration on future data.',
          ),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('probability-calibration-input'),
            controller: _input,
            minLines: 3,
            maxLines: 6,
            decoration: const InputDecoration(
              labelText: 'Calibration request',
              border: OutlineInputBorder(),
            ),
            onChanged: (_) => setState(() {
              _study = null;
              _error = null;
            }),
          ),
          FilledButton(
            key: const ValueKey('probability-calibration-calculate'),
            onPressed: () => setState(_calculate),
            child: const Text('Compare probabilities'),
          ),
          if (_error != null) Text(_error!, style: TextStyle(color: c.error)),
          if (s == null) const Text('Recalculate before saving.'),
          if (s != null) ...[
            Text(s.summary),
            Text('Prevalence = ${s.metricsA.ranking.prevalence}'),
            metrics('A', s.metricsA, 'calibration-a'),
            metrics('B', s.metricsB, 'calibration-b'),
            const Text(
              'Brier = mean((p−y)²), no scaling factor. A lower Brier means smaller mean squared probability error, not proof that calibration alone improved. The binned absolute gap is a descriptive, bin-dependent estimate (ECE).',
            ),
            SelectableText(
              'Equal-width bins: ${s.binCount}',
              key: const ValueKey('calibration-bin-count'),
            ),
            Slider(
              key: const ValueKey('calibration-bin-slider'),
              value: s.binCount.toDouble(),
              min: 2,
              max: 10,
              divisions: 8,
              label: '${s.binCount}',
              onChanged: (v) =>
                  setState(() => _select(s.withView(bins: v.round(), at: 0))),
            ),
            const Text(
              'Intervals include their lower edge and exclude their upper edge except the last, which includes 1. Empty bins have no observed rate or mean forecast and are not plotted.',
            ),
            Text(
              'Reliability diagram',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            Semantics(
              label: 'Mean forecast versus observed positive rate: A circles, B squares. Diagonal marks equality.',
              child: SizedBox(
                height: 250,
                child: CustomPaint(painter: _ReliabilityPainter(s, c)),
              ),
            ),
            const Text(
              'A = circles, B = squares; diagonal = observed rate equals mean probability. Marker size reflects sample count. Points are not connected. Selected-bin markers are outlined.',
            ),
            Text(
              'Inspect exact bin statistics',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            SelectableText(
              'Selected bin: ${s.metricsA.bins[s.selected].label}',
              key: const ValueKey('calibration-selected'),
            ),
            Slider(
              key: const ValueKey('calibration-selected-slider'),
              value: s.selected.toDouble(),
              min: 0,
              max: (s.binCount - 1).toDouble(),
              divisions: s.binCount - 1,
              label: '${s.selected}',
              onChanged: (v) =>
                  setState(() => _select(s.withView(at: v.round()))),
            ),
            for (var i = 0; i < s.binCount; i++) ...[
              const Divider(),
              Text(
                s.metricsA.bins[i].label,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              KeyedSubtree(
                key: ValueKey('calibration-bin-a-$i'),
                child: bin('A', s.metricsA.bins[i]),
              ),
              KeyedSubtree(
                key: ValueKey('calibration-bin-b-$i'),
                child: bin('B', s.metricsB.bins[i]),
              ),
            ],
            Text(
              'Original matched rows',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            for (var i = 0; i < s.actual.length; i++)
              Text(
                'Row ${i + 1}: actual ${s.actual[i]}; A ${s.a[i]}; B ${s.b[i]}',
              ),
            const Text(
              'No calibration map is fitted. A small sample or carefully selected bins may hide errors. Threshold or bin choices made after examining evaluation data should not be treated as independent test evidence.',
            ),
          ],
        ],
      ),
    );
  }
}

class _ReliabilityPainter extends CustomPainter {
  const _ReliabilityPainter(this.s, this.colors);
  final ProbabilityCalibrationStudy s;
  final ColorScheme colors;
  @override
  void paint(Canvas c, Size z) {
    if (z.width < 60 || z.height < 60) return;
    final rect = Rect.fromLTRB(30, 16, z.width - 20, z.height - 32);
    Offset at(double x, double y) =>
        Offset(rect.left + x * rect.width, rect.bottom - y * rect.height);
    final grid = Paint()..color = colors.outlineVariant;
    for (var i = 0; i <= 4; i++) {
      final v = i / 4;
      c.drawLine(at(v, 0), at(v, 1), grid);
      c.drawLine(at(0, v), at(1, v), grid);
    }
    c.drawLine(
      at(0, 0),
      at(1, 1),
      Paint()
        ..color = colors.outline
        ..strokeWidth = 1.2,
    );
    for (final (i, metrics) in [s.metricsA, s.metricsB].indexed) {
      for (final b in metrics.bins) {
        if (b.count == 0) continue;
        final p = at(
              probabilityNumber(b.meanForecast!),
              probabilityNumber(b.observed!),
            ),
            radius = 3 + 7 * b.count / s.actual.length;
        final paint = Paint()
          ..color = (i == 0 ? colors.primary : colors.tertiary)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5;
        if (i == 0) {
          c.drawCircle(p, radius, paint);
        } else {
          c.drawRect(
            Rect.fromCenter(center: p, width: radius * 2, height: radius * 2),
            paint,
          );
        }
        if (b.index == s.selected) {
          c.drawCircle(
            p,
            radius + 3,
            Paint()
              ..color = colors.onSurface
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1,
          );
        }
      }
    }
    void label(String text, Offset o) {
      final t = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(color: colors.onSurface, fontSize: 11),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      t.paint(c, o);
    }

    label('1', Offset(4, rect.top - 3));
    label('0', Offset(4, rect.bottom - 5));
    label('1', Offset(rect.right - 4, rect.bottom + 3));
    label(
      'Mean forecast →',
      Offset(rect.left + rect.width * .25, rect.bottom + 16),
    );
  }

  @override
  bool shouldRepaint(covariant _ReliabilityPainter old) =>
      old.s != s || old.colors != colors;
}
