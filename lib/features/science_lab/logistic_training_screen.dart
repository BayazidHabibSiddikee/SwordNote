import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'logistic_training_study.dart';
import 'vector_span_study.dart';
import 'joint_probability_study.dart' show probabilityNumber;
import 'experiment_snapshot.dart';
import 'experiment_save_action.dart';

class LogisticTrainingScreen extends StatefulWidget {
  const LogisticTrainingScreen({
    super.key,
    required this.source,
    required this.initial,
    this.onSave,
  });
  final String source;
  final LogisticTrainingStudy initial;
  final Future<void> Function(ExperimentSnapshot)? onSave;
  @override
  State<LogisticTrainingScreen> createState() => _LogisticState();
}

class _LogisticState extends State<LogisticTrainingScreen> {
  late final _input = TextEditingController(text: widget.initial.request);
  LogisticTrainingStudy? _study;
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
      _study = LogisticTrainingStudy.parse(_input.text);
    } on FormatException catch (e) {
      _error = e.message;
    }
  }

  void _change(LogisticTrainingStudy s) {
    _study = s;
    _input.text = s.request;
    _error = null;
  }

  String val(double x) => x == 0 ? '0' : x.toStringAsPrecision(8);
  String fraction(SpanFraction? v) => v == null ? 'undefined' : '$v';
  Widget metrics(String label, LogisticEvaluation m, String key) => Card(
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$label · ${m.count} rows',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          SelectableText(
            'Cross-entropy ≈ ${val(m.loss)}',
            key: ValueKey('$key-loss'),
          ),
          SelectableText(
            'TP=${m.tp}, TN=${m.tn}, FP=${m.fp}, FN=${m.fn}',
            key: ValueKey('$key-counts'),
          ),
          Text(
            'Accuracy ${m.accuracy}; precision ${fraction(m.precision)}; recall ${fraction(m.recall)}; F1 ${fraction(m.f1)}',
          ),
        ],
      ),
    ),
  );
  @override
  Widget build(BuildContext context) {
    final s = _study, c = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Logistic regression training')),
      bottomNavigationBar: widget.onSave == null
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
                child: ExperimentSaveAction(
                  snapshot: null,
                  capture: s == null
                      ? null
                      : () => ExperimentSnapshot.logisticTraining(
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
            'Train a two-parameter sigmoid classifier on one numeric feature. The first training rows alone determine normalization and gradient updates; the remaining rows are evaluation only. Starting weight and bias are zero. Training runs locally with bounded floating-point arithmetic.',
          ),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('logistic-training-input'),
            controller: _input,
            minLines: 3,
            maxLines: 6,
            decoration: const InputDecoration(
              labelText: 'Logistic training request',
              border: OutlineInputBorder(),
            ),
            onChanged: (_) => setState(() {
              _study = null;
              _error = null;
            }),
          ),
          FilledButton(
            key: const ValueKey('logistic-training-calculate'),
            onPressed: () => setState(_calculate),
            child: const Text('Run training'),
          ),
          if (_error != null) Text(_error!, style: TextStyle(color: c.error)),
          if (s == null) const Text('Recalculate before saving.'),
          if (s != null) ...[
            Text(s.summary),
            SelectableText(
              'Completed gradient updates: ${s.steps} / 200',
              key: const ValueKey('logistic-training-steps'),
            ),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                FilledButton(
                  onPressed: s.steps == 200
                      ? null
                      : () => setState(
                          () => _change(s.withView(steps: s.steps + 1)),
                        ),
                  child: const Text('Train 1 step'),
                  key: const ValueKey('logistic-training-one'),
                ),
                FilledButton.tonal(
                  onPressed: s.steps == 200
                      ? null
                      : () => setState(
                          () => _change(
                            s.withView(steps: math.min(200, s.steps + 10)),
                          ),
                        ),
                  child: const Text('Train 10 steps'),
                ),
                OutlinedButton(
                  onPressed: () =>
                      setState(() => _change(s.withView(steps: 0))),
                  child: const Text('Reset to zero'),
                ),
              ],
            ),
            Text(
              'Learning rate ${s.rate}; training-only feature origin ${s.origin}',
            ),
            SelectableText(
              'z = ((x − ${s.origin}) − ${val(s.offset)}) / ${val(s.scale)}',
              key: const ValueKey('logistic-training-scaling'),
            ),
            SelectableText(
              'Logit ≈ ${val(s.weight)} × z + ${val(s.bias)}; p = sigmoid(logit)',
              key: const ValueKey('logistic-training-weights'),
            ),
            const Text(
              'Cross entropy is evaluated directly from the logit, not log of rounded probabilities. Gradients are mean((p−y)z) and mean(p−y); update both parameters simultaneously.',
            ),
            Text(
              'Training loss history',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            Text(
              'Initial ≈ ${val(s.lossHistory.first)}; current ≈ ${val(s.lossHistory.last)}',
            ),
            Semantics(
              label: 'Training cross entropy over ${s.steps} updates',
              child: SizedBox(
                height: 170,
                child: CustomPaint(painter: _LogisticPainter(s, c, true)),
              ),
            ),
            SelectableText(
              'Prediction threshold: ${s.threshold}',
              key: const ValueKey('logistic-training-threshold'),
            ),
            Slider(
              key: const ValueKey('logistic-training-slider'),
              value: probabilityNumber(s.threshold),
              min: 0,
              max: 1,
              divisions: 100,
              label: '${s.threshold}',
              onChanged: (v) => setState(
                () => _change(
                  s.withView(
                    threshold: SpanFraction(
                      BigInt.from((v * 100).round()),
                      BigInt.from(100),
                    ),
                  ),
                ),
              ),
            ),
            const Text(
              'Compare logit to log(threshold/(1−threshold)); threshold 0 predicts all positive, threshold 1 all negative for finite logits. Internal numeric comparisons are not made using rounded displayed probabilities. Threshold changes do not update model weights.',
            ),
            Text(
              'Learned sigmoid curve',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const Text(
              'Horizontal axis uses standardized feature z. Training labels are filled circles; held-out labels are outlined circles; curve is estimated sigmoid probability. The threshold line is shown separately.',
            ),
            Semantics(
              label: 'Learned sigmoid with training and held-out labels',
              child: SizedBox(
                height: 220,
                child: CustomPaint(painter: _LogisticPainter(s, c, false)),
              ),
            ),
            metrics('Training', s.training, 'logistic-train'),
            metrics('Held-out', s.holdout, 'logistic-holdout'),
            Text(
              'Original row order',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            for (final r in s.rows)
              ListTile(
                dense: true,
                title: Text(
                  'Row ${r.index + 1} · ${r.index < s.trainingCount ? "Training" : "Held-out"} · x=${r.x}',
                ),
                subtitle: Text(
                  'Actual ${r.actual}; logit ≈ ${val(r.logit)}; p ≈ ${val(r.probability)}; predicted ${r.predicted}',
                ),
              ),
            const Text(
              'This is a deterministic classroom fit with a positional split, not evidence of representative generalization or calibrated predictions. Changing input, split or rate recomputes from zero. Choosing a threshold on held-out rows can overfit them. Saved settings reproduce training; no model is sent to a service.',
            ),
          ],
        ],
      ),
    );
  }
}

class _LogisticPainter extends CustomPainter {
  const _LogisticPainter(this.s, this.colors, this.loss);
  final LogisticTrainingStudy s;
  final ColorScheme colors;
  final bool loss;
  @override
  void paint(Canvas c, Size z) {
    if (z.width < 60 || z.height < 60) return;
    final rect = Rect.fromLTRB(28, 14, z.width - 16, z.height - 28);
    double lowX = loss ? 0 : s.rows.map((r) => r.standardized).reduce(math.min),
        highX = loss
            ? math.max(1, s.steps).toDouble()
            : s.rows.map((r) => r.standardized).reduce(math.max);
    if (highX == lowX) {
      lowX -= 1;
      highX += 1;
    }
    final highY = loss ? math.max(1e-12, s.lossHistory.reduce(math.max)) : 1.0;
    Offset at(double x, double y) => Offset(
      rect.left + (x - lowX) / (highX - lowX) * rect.width,
      rect.bottom - y / highY * rect.height,
    );
    c.drawRect(
      rect,
      Paint()
        ..color = colors.outlineVariant
        ..style = PaintingStyle.stroke,
    );
    final p = Paint()
      ..color = colors.primary
      ..strokeWidth = 2;
    if (loss) {
      for (var i = 1; i < s.lossHistory.length; i++)
        c.drawLine(
          at((i - 1).toDouble(), s.lossHistory[i - 1]),
          at(i.toDouble(), s.lossHistory[i]),
          p,
        );
      c.drawCircle(at(s.steps.toDouble(), s.lossHistory.last), 4, p);
    } else {
      final threshold = probabilityNumber(s.threshold);
      c.drawLine(
        at(lowX, threshold),
        at(highX, threshold),
        Paint()
          ..color = colors.secondary
          ..strokeWidth = 1.5,
      );
      Offset? previous;
      for (var i = 0; i <= 128; i++) {
        final x = lowX + (highX - lowX) * i / 128,
            now = at(x, logisticSigmoid(s.logitAt(x)));
        if (previous != null) c.drawLine(previous, now, p);
        previous = now;
      }
      for (final r in s.rows) {
        final train = r.index < s.trainingCount;
        c.drawCircle(
          at(r.standardized, r.actual.toDouble()),
          4,
          Paint()
            ..color = (train ? colors.primary : colors.tertiary)
            ..strokeWidth = 2
            ..style = (train ? PaintingStyle.fill : PaintingStyle.stroke),
        );
      }
    }
    void label(String text, Offset o) {
      final t = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(color: colors.onSurface, fontSize: 10),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
        ellipsis: '…',
      )..layout(maxWidth: z.width * .45);
      t.paint(c, Offset(o.dx.clamp(0.0, math.max(0, z.width - t.width)), o.dy));
    }

    label(highY.toStringAsPrecision(3), const Offset(1, 1));
    label('0', Offset(1, rect.bottom));
    label(lowX.toStringAsPrecision(4), Offset(rect.left, rect.bottom + 6));
    label(highX.toStringAsPrecision(4), Offset(z.width * .65, rect.bottom + 6));
  }

  @override
  bool shouldRepaint(covariant _LogisticPainter old) =>
      old.s != s || old.colors != colors || old.loss != loss;
}
