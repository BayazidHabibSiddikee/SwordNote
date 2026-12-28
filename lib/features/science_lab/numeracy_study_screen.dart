import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'experiment_save_action.dart';
import 'experiment_snapshot.dart';
import 'numeracy_study.dart';
import 'bangla_numerals.dart';

class NumeracyStudyScreen extends StatefulWidget {
  const NumeracyStudyScreen({
    super.key,
    required this.initial,
    this.source,
    this.onSave,
  });
  final NumeracyStudy initial;
  final String? source;
  final Future<void> Function(ExperimentSnapshot)? onSave;
  @override
  State<NumeracyStudyScreen> createState() => _NumeracyStudyScreenState();
}

class _NumeracyStudyScreenState extends State<NumeracyStudyScreen> {
  late final _a = TextEditingController(text: widget.initial.a);
  late final _b = TextEditingController(text: widget.initial.b);
  late final _c = TextEditingController(text: widget.initial.c ?? '35');
  NumeracyOperation get op => widget.initial.operation;
  @override
  void dispose() {
    _a.dispose();
    _b.dispose();
    _c.dispose();
    super.dispose();
  }

  Widget _field(String key, String label, TextEditingController c) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextField(
      key: ValueKey('numeracy-$key'),
      controller: c,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
      onChanged: (_) => setState(() {}),
    ),
  );
  @override
  Widget build(BuildContext context) {
    NumeracyStudy? study;
    String? error;
    final needsC =
        op == NumeracyOperation.split || op == NumeracyOperation.scale;
    try {
      study = NumeracyStudy(
        operation: op,
        a: normalizeBanglaNumerals(_a.text).trim(),
        b: normalizeBanglaNumerals(_b.text).trim(),
        c: needsC ? normalizeBanglaNumerals(_c.text).trim() : null,
      );
    } on FormatException catch (e) {
      error = e.message;
    }
    final s = study;
    final labels = switch (op) {
      NumeracyOperation.percent => ('Percentage (%)', 'Whole'),
      NumeracyOperation.change => ('Initial value', 'New value'),
      NumeracyOperation.ratio ||
      NumeracyOperation.split ||
      NumeracyOperation.scale => ('First ratio part', 'Second ratio part'),
      _ => ('First decimal', 'Second decimal'),
    };
    return Scaffold(
      appBar: AppBar(title: Text(op.label)),
      bottomNavigationBar: widget.source == null || widget.onSave == null
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: ExperimentSaveAction(
                  snapshot: null,
                  capture: s == null
                      ? null
                      : () => ExperimentSnapshot.numeracy(
                          source: widget.source!,
                          study: s,
                        ),
                  onSave: widget.onSave!,
                ),
              ),
            ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  op.label,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const Text(
                  'Edit the quantities to explore the relationship. Calculations preserve exact decimal or fraction values.',
                ),
                const SizedBox(height: 16),
                _field('a', labels.$1, _a),
                _field('b', labels.$2, _b),
                if (needsC)
                  _field(
                    'c',
                    op == NumeracyOperation.split
                        ? 'Total amount'
                        : 'Known first amount',
                    _c,
                  ),
                if (s == null)
                  Text(
                    error ?? 'Invalid input',
                    key: const ValueKey('numeracy-invalid'),
                  )
                else ...[
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SelectableText(
                            s.equation,
                            key: const ValueKey('numeracy-result'),
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            s.explanation,
                            key: const ValueKey('numeracy-explanation'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  ..._visuals(context, s),
                  const Text(
                    'Bar lengths are illustrative, with a common zero baseline. Exact values are printed above each bar. Repeating values are shown as fractions.',
                  ),
                ],
                if (widget.onSave == null || widget.source == null)
                  const Text('Open from a notebook to save this study.'),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _visuals(BuildContext context, NumeracyStudy s) {
    final rows = switch (s.operation) {
      NumeracyOperation.compare => [
        ('First: ${s.a}', s.x),
        ('Second: ${s.b}', s.y),
      ],
      NumeracyOperation.multiply => [
        ('First factor: ${s.a}', s.x),
        ('Second factor: ${s.b}', s.y),
        ('Product: ${s.result!.text}', s.result!),
      ],
      NumeracyOperation.percent => [
        ('Whole: ${s.b}', s.y),
        ('Part: ${s.result!.text}', s.result!),
      ],
      NumeracyOperation.change => [
        ('Initial: ${s.a}', s.x),
        ('New: ${s.b}', s.y),
      ],
      NumeracyOperation.ratio => [
        ('First share: ${s.result!.text} percent', s.firstShare),
        ('Second share: ${s.secondResult!.text} percent', s.secondShare),
        ('Whole: 100 percent', ExactNumber.one),
      ],
      NumeracyOperation.split => [
        ('Total: ${s.c}', s.z!),
        ('First: ${s.result!.text}', s.result!),
        ('Second: ${s.secondResult!.text}', s.secondResult!),
      ],
      NumeracyOperation.scale => [
        ('Original first: ${s.a}', s.x),
        ('Original second: ${s.b}', s.y),
        ('Scaled first: ${s.c}', s.z!),
        ('Scaled second: ${s.result!.text}', s.result!),
      ],
    };
    final max = rows.fold<double>(
      s.operation == NumeracyOperation.compare ? 1 : 0,
      (v, row) => math.max(v, row.$2.approximate),
    );
    return [
      Text(
        'Scale: 0 to ${max.toStringAsPrecision(6)} (illustrative)',
        style: Theme.of(context).textTheme.labelMedium,
      ),
      const SizedBox(height: 8),
      for (final row in rows)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(row.$1),
              const SizedBox(height: 4),
              Semantics(
                label: row.$1,
                child: LinearProgressIndicator(
                  value: max == 0 ? 0 : row.$2.approximate / max,
                  minHeight: 20,
                ),
              ),
            ],
          ),
        ),
    ];
  }
}
