import 'package:flutter/material.dart';

import 'ranking_curves_study.dart';
import 'vector_span_study.dart';
import 'joint_probability_study.dart' show probabilityNumber;
import 'experiment_snapshot.dart';
import 'experiment_save_action.dart';

class RankingCurvesScreen extends StatefulWidget {
  const RankingCurvesScreen({
    super.key,
    required this.source,
    required this.initial,
    this.onSave,
  });
  final String source;
  final RankingCurvesStudy initial;
  final Future<void> Function(ExperimentSnapshot)? onSave;
  @override
  State<RankingCurvesScreen> createState() => _RankingState();
}

class _RankingState extends State<RankingCurvesScreen> {
  late final _input = TextEditingController(text: widget.initial.request);
  RankingCurvesStudy? _study;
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
      _study = RankingCurvesStudy.parse(_input.text);
    } on FormatException catch (e) {
      _error = e.message;
    }
  }

  void _select(RankingCurvesStudy s, int at) {
    _study = s.withSelection(at);
    _input.text = _study!.request;
    _error = null;
  }

  String value(SpanFraction? x) => x == null
      ? 'undefined'
      : '$x (≈ ${probabilityNumber(x).toStringAsPrecision(6)})';
  @override
  Widget build(BuildContext context) {
    final s = _study, c = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('ROC and precision–recall')),
      bottomNavigationBar: widget.onSave == null
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
                child: ExperimentSaveAction(
                  snapshot: null,
                  capture: s == null
                      ? null
                      : () => ExperimentSnapshot.rankingCurves(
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
            'Lower the threshold from strictly above the maximum score. Include every tied score together before computing a new operating point. This evaluates supplied scores, not a trained or calibrated classifier.',
          ),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('ranking-curves-input'),
            controller: _input,
            minLines: 3,
            maxLines: 6,
            decoration: const InputDecoration(
              labelText: 'ROC PR request',
              border: OutlineInputBorder(),
            ),
            onChanged: (_) => setState(() {
              _study = null;
              _error = null;
            }),
          ),
          FilledButton(
            key: const ValueKey('ranking-curves-calculate'),
            onPressed: () => setState(_calculate),
            child: const Text('Compute threshold sweep'),
          ),
          if (_error != null) Text(_error!, style: TextStyle(color: c.error)),
          if (s == null) const Text('Recalculate before saving.'),
          if (s != null) ...[
            Text(s.summary),
            Text(
              'Actual positives: ${s.positives}; negatives: ${s.negatives}. Positive prevalence: ${value(s.prevalence)}.',
            ),
            SelectableText(
              'ROC AUC: ${value(s.rocAuc)}',
              key: const ValueKey('ranking-curves-auc'),
            ),
            SelectableText('Independent pair ranking AUC: ${value(s.rankAuc)}'),
            const Text(
              'AUC is the fraction of positive–negative pairs ranked correctly with half-credit for ties. Trapezoid chords between grouped threshold points implement that convention; they are not extra attainable thresholds.',
            ),
            if (s.rocAuc == null)
              const Text('ROC undefined: both actual classes are required.')
            else ...[
              Text(
                'ROC: true positive rate vs false positive rate',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              Semantics(
                label:
                    'ROC curve, exact AUC ${s.rocAuc}, selected point ${s.selected}',
                child: SizedBox(
                  height: 240,
                  child: CustomPaint(painter: _CurvePainter(s, c, false)),
                ),
              ),
              const Text(
                'Dashed-style diagonal reference represents equal ranking performance (AUC 1/2); actual points are marked.',
              ),
            ],
            SelectableText(
              'Average precision (AP): ${value(s.averagePrecision)}',
              key: const ValueKey('ranking-curves-ap'),
            ),
            const Text(
              'AP = Σ (current recall − previous recall) × current precision. It is not trapezoidal PR area. No precision is defined for the above-maximum sentinel with no positive predictions.',
            ),
            if (s.averagePrecision == null)
              const Text(
                'PR and AP undefined: no actual positive observations.',
              )
            else ...[
              Text(
                'Precision vs recall',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              Semantics(
                label:
                    'Precision recall step curve, exact AP ${s.averagePrecision}',
                child: SizedBox(
                  height: 240,
                  child: CustomPaint(painter: _CurvePainter(s, c, true)),
                ),
              ),
              const Text(
                'Horizontal AP steps use the precision after each group enters. Only defined operating points are dots. Reference line = positive prevalence.',
              ),
            ],
            Text(
              'Inspect an attainable operating point',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            SelectableText(
              'Point ${s.selected}: ${s.current.label}',
              key: const ValueKey('ranking-curves-selected'),
            ),
            Slider(
              key: const ValueKey('ranking-curves-slider'),
              value: s.selected.toDouble(),
              min: 0,
              max: (s.points.length - 1).toDouble(),
              divisions: s.points.length - 1,
              label: '${s.selected}',
              onChanged: (v) => setState(() => _select(s, v.round())),
            ),
            SelectableText(
              'TP=${s.current.tp}, TN=${s.current.tn}, FP=${s.current.fp}, FN=${s.current.fn}',
              key: const ValueKey('ranking-curves-counts'),
            ),
            SelectableText(
              'Recall: ${value(s.current.recall)}; FPR: ${value(s.current.fpr)}; precision: ${value(s.current.precision)}',
              key: const ValueKey('ranking-curves-rates'),
            ),
            Text(
              'Exact threshold table',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            for (final (i, p) in s.points.indexed)
              ListTile(
                dense: true,
                key: ValueKey('ranking-point-$i'),
                selected: i == s.selected,
                title: Text('$i · ${p.label}'),
                subtitle: Text(
                  'TP ${p.tp}; FP ${p.fp}; recall ${p.recall ?? "undefined"}; FPR ${p.fpr ?? "undefined"}; precision ${p.precision ?? "undefined"}',
                ),
                onTap: () => setState(() => _select(s, i)),
              ),
            const Text(
              'Changing thresholds on evaluation data can overfit. No prevalence correction, calibration, uncertainty estimate or unseen-data guarantee is inferred.',
            ),
          ],
        ],
      ),
    );
  }
}

class _CurvePainter extends CustomPainter {
  const _CurvePainter(this.s, this.colors, this.pr);
  final RankingCurvesStudy s;
  final ColorScheme colors;
  final bool pr;
  @override
  void paint(Canvas c, Size z) {
    if (z.width < 60 || z.height < 60) return;
    final rect = Rect.fromLTRB(30, 14, z.width - 18, z.height - 32);
    Offset at(double x, double y) =>
        Offset(rect.left + x * rect.width, rect.bottom - y * rect.height);
    final grid = Paint()..color = colors.outlineVariant;
    for (var i = 0; i <= 4; i++) {
      final v = i / 4;
      c.drawLine(at(v, 0), at(v, 1), grid);
      c.drawLine(at(0, v), at(1, v), grid);
    }
    final ref = Paint()
      ..color = colors.outline
      ..strokeWidth = 1.2;
    final baseline = probabilityNumber(s.prevalence);
    for (var i = 0; i < 20; i += 2) {
      final a = i / 20, b = (i + 1) / 20;
      c.drawLine(at(a, pr ? baseline : a), at(b, pr ? baseline : b), ref);
    }
    final plot = Paint()
      ..color = colors.primary
      ..strokeWidth = 2;
    Offset? previous;
    var recall = 0.0;
    for (final (i, p) in s.points.indexed) {
      if (pr && p.precision == null) continue;
      final x = probabilityNumber((pr ? p.recall : p.fpr)!),
          y = probabilityNumber((pr ? p.precision : p.recall)!);
      final now = at(x, y);
      if (pr) {
        final stepStart = at(recall, y);
        if (previous != null) c.drawLine(previous, stepStart, plot);
        c.drawLine(stepStart, now, plot);
        recall = x;
      } else if (previous != null) {
        c.drawLine(previous, now, plot);
      }
      c.drawCircle(
        now,
        i == s.selected ? 5 : 2.5,
        Paint()..color = (i == s.selected ? colors.tertiary : colors.primary),
      );
      previous = now;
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

    label('1', Offset(7, rect.top - 3));
    label('0', Offset(7, rect.bottom - 5));
    label('1', Offset(rect.right - 3, rect.bottom + 3));
    label(
      pr ? 'Recall →' : 'FPR →',
      Offset(rect.left + rect.width * .36, rect.bottom + 16),
    );
  }

  @override
  bool shouldRepaint(covariant _CurvePainter old) =>
      old.s != s || old.pr != pr || old.colors != colors;
}
