import 'package:flutter/material.dart';

import 'binary_classification_study.dart';
import 'vector_span_study.dart';
import 'joint_probability_study.dart' show probabilityNumber;
import 'experiment_snapshot.dart';
import 'experiment_save_action.dart';

class BinaryClassificationScreen extends StatefulWidget {
  const BinaryClassificationScreen({
    super.key,
    required this.source,
    required this.initial,
    this.onSave,
  });
  final String source;
  final BinaryClassificationStudy initial;
  final Future<void> Function(ExperimentSnapshot)? onSave;
  @override
  State<BinaryClassificationScreen> createState() => _ClassificationState();
}

class _ClassificationState extends State<BinaryClassificationScreen> {
  late final _input = TextEditingController(text: widget.initial.request);
  BinaryClassificationStudy? _study;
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
      _study = BinaryClassificationStudy.parse(_input.text);
    } on FormatException catch (e) {
      _error = e.message;
    }
  }

  void _change(BinaryClassificationStudy s, SpanFraction t) {
    _study = s.withThreshold(t);
    _input.text = _study!.request;
    _error = null;
  }

  String rate(SpanFraction? v) => v == null
      ? 'undefined (zero denominator)'
      : '$v (≈ ${(probabilityNumber(v) * 100).toStringAsFixed(2)}%)';
  Widget metric(String name, String formula, SpanFraction? value, String key) =>
      ListTile(
        dense: true,
        contentPadding: EdgeInsets.zero,
        title: Text('$name: ${rate(value)}', key: ValueKey(key)),
        subtitle: Text(formula),
      );
  Widget cell(String name, int count, Color bg, Color fg) => Container(
    padding: const EdgeInsets.all(8),
    color: bg,
    child: Column(
      children: [
        Text(name, style: TextStyle(color: fg)),
        Text(
          '$count',
          style: TextStyle(
            color: fg,
            fontWeight: FontWeight.bold,
            fontSize: 20,
          ),
        ),
      ],
    ),
  );
  @override
  Widget build(BuildContext context) {
    final s = _study, c = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Binary classification')),
      bottomNavigationBar: widget.onSave == null
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
                child: ExperimentSaveAction(
                  snapshot: null,
                  capture: s == null
                      ? null
                      : () => ExperimentSnapshot.binaryClassification(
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
            'Evaluate supplied classifier scores against known binary labels. Predict positive (1) when score ≥ threshold; otherwise predict negative (0). Scores are not assumed calibrated probabilities. This worksheet does not train a model.',
          ),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('binary-classification-input'),
            controller: _input,
            minLines: 3,
            maxLines: 6,
            decoration: const InputDecoration(
              labelText: 'Classification request',
              border: OutlineInputBorder(),
            ),
            onChanged: (_) => setState(() {
              _study = null;
              _error = null;
            }),
          ),
          FilledButton(
            key: const ValueKey('binary-classification-calculate'),
            onPressed: () => setState(_calculate),
            child: const Text('Evaluate scores'),
          ),
          if (_error != null) Text(_error!, style: TextStyle(color: c.error)),
          if (s == null) const Text('Recalculate before saving.'),
          if (s != null) ...[
            Text(s.summary),
            SelectableText(
              'Threshold = ${s.threshold}',
              key: const ValueKey('binary-classification-threshold'),
            ),
            Slider(
              key: const ValueKey('binary-classification-slider'),
              min: 0,
              max: 1,
              divisions: 100,
              value: probabilityNumber(s.threshold),
              label: s.threshold.toString(),
              onChanged: (v) => setState(
                () => _change(
                  s,
                  SpanFraction(
                    BigInt.from((100 * v).round()),
                    BigInt.from(100),
                  ),
                ),
              ),
            ),
            const Text(
              'Slider selects hundredths; choose an actual distinct score below to test exact ties. Score = threshold is positive.',
            ),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (final score in s.distinctScores)
                  ChoiceChip(
                    label: Text('$score'),
                    selected: score == s.threshold,
                    onSelected: (_) => setState(() => _change(s, score)),
                  ),
              ],
            ),
            Semantics(
              label: 'Scores by actual binary class with vertical threshold; crosses are incorrect predictions',
              child: SizedBox(
                height: 180,
                child: CustomPaint(painter: _ScorePainter(s, c)),
              ),
            ),
            const Text(
              'Filled dot = correct; cross = incorrect. Points with equal score and label may overlap; table preserves all rows.',
            ),
            Text(
              'Confusion matrix',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const Text(
              'Rows = actual label, columns = predicted label (1 then 0).',
            ),
            Table(
              key: const ValueKey('binary-classification-matrix'),
              border: TableBorder.all(color: c.outlineVariant),
              columnWidths: const {
                0: FlexColumnWidth(1.2),
                1: FlexColumnWidth(1),
                2: FlexColumnWidth(1),
              },
              defaultVerticalAlignment: TableCellVerticalAlignment.middle,
              children: [
                const TableRow(
                  children: [
                    Text('Actual / predicted', textAlign: TextAlign.center),
                    Text('1', textAlign: TextAlign.center),
                    Text('0', textAlign: TextAlign.center),
                  ],
                ),
                TableRow(
                  children: [
                    const Text('1', textAlign: TextAlign.center),
                    cell('TP', s.tp, c.primaryContainer, c.onPrimaryContainer),
                    cell('FN', s.fn, c.errorContainer, c.onErrorContainer),
                  ],
                ),
                TableRow(
                  children: [
                    const Text('0', textAlign: TextAlign.center),
                    cell('FP', s.fp, c.errorContainer, c.onErrorContainer),
                    cell('TN', s.tn, c.primaryContainer, c.onPrimaryContainer),
                  ],
                ),
              ],
            ),
            SelectableText(
              'TP=${s.tp}, TN=${s.tn}, FP=${s.fp}, FN=${s.fn}',
              key: const ValueKey('binary-classification-counts'),
            ),
            Text(
              'Actual positives: ${s.positives}; actual negatives: ${s.negatives}.',
            ),
            metric(
              'Accuracy',
              '(TP + TN) / total',
              s.accuracy,
              'binary-classification-accuracy',
            ),
            metric(
              'Precision',
              'TP / (TP + FP)',
              s.precision,
              'binary-classification-precision',
            ),
            metric(
              'Recall / sensitivity',
              'TP / (TP + FN)',
              s.recall,
              'binary-classification-recall',
            ),
            metric(
              'Specificity',
              'TN / (TN + FP)',
              s.specificity,
              'binary-classification-specificity',
            ),
            metric(
              'False positive rate',
              'FP / (TN + FP)',
              s.falsePositiveRate,
              'binary-classification-fpr',
            ),
            metric(
              'F1 score',
              '2TP / (2TP + FP + FN)',
              s.f1,
              'binary-classification-f1',
            ),
            metric(
              'Balanced accuracy',
              '(recall + specificity) / 2, only if both defined',
              s.balancedAccuracy,
              'binary-classification-balanced',
            ),
            const Text(
              'Undefined denominators are not replaced with zero or one. Accuracy alone can hide class imbalance. Choosing a threshold on these evaluation rows may overfit them.',
            ),
            Text(
              'Original observation order',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            for (final r in s.rows)
              ListTile(
                dense: true,
                key: ValueKey('binary-classification-row-${r.index}'),
                title: Text('Row ${r.index + 1} · score ${r.score}'),
                subtitle: Text(
                  'Actual ${r.actual} · predicted ${r.predicted} · ${classificationCellLabel(r.cell)}',
                ),
                onTap: () => setState(() => _change(s, r.score)),
              ),
          ],
        ],
      ),
    );
  }
}

class _ScorePainter extends CustomPainter {
  const _ScorePainter(this.s, this.colors);
  final BinaryClassificationStudy s;
  final ColorScheme colors;
  @override
  void paint(Canvas c, Size z) {
    if (z.width < 60 || z.height < 60) return;
    double x(double p) => 24 + p * (z.width - 44);
    final top = 46.0, bottom = z.height - 50;
    final axis = Paint()..color = colors.outline;
    c.drawLine(Offset(x(0), top), Offset(x(1), top), axis);
    c.drawLine(Offset(x(0), bottom), Offset(x(1), bottom), axis);
    final th = x(probabilityNumber(s.threshold));
    c.drawLine(
      Offset(th, 24),
      Offset(th, z.height - 26),
      Paint()
        ..color = colors.secondary
        ..strokeWidth = 2,
    );
    for (final r in s.rows) {
      final position = Offset(
        x(probabilityNumber(r.score)),
        r.actual == 1 ? top : bottom,
      );
      final paint = Paint()
        ..color = (r.actual == r.predicted ? colors.primary : colors.error)
        ..strokeWidth = 2;
      if (r.actual == r.predicted)
        c.drawCircle(position, 4, paint);
      else {
        c.drawLine(
          position - const Offset(4, 4),
          position + const Offset(4, 4),
          paint,
        );
        c.drawLine(
          position - const Offset(4, -4),
          position + const Offset(4, -4),
          paint,
        );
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

    label('Actual 1', const Offset(4, 3));
    label('Actual 0', Offset(4, bottom - 25));
    label('0', Offset(x(0) - 4, z.height - 20));
    label('1', Offset(x(1) - 4, z.height - 20));
  }

  @override
  bool shouldRepaint(covariant _ScorePainter old) =>
      old.s != s || old.colors != colors;
}
