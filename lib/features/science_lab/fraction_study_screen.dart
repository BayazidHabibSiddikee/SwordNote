import 'package:flutter/material.dart';

import 'fraction_study.dart';
import 'bangla_numerals.dart';
import 'experiment_snapshot.dart';
import 'experiment_save_action.dart';

class FractionStudyScreen extends StatefulWidget {
  const FractionStudyScreen({
    super.key,
    required this.initial,
    this.source,
    this.onSave,
  });
  final FractionStudy initial;
  final String? source;
  final Future<void> Function(ExperimentSnapshot)? onSave;
  @override
  State<FractionStudyScreen> createState() => _FractionStudyScreenState();
}

class _FractionStudyScreenState extends State<FractionStudyScreen> {
  late final _an = TextEditingController(
    text: widget.initial.a.numerator.toString(),
  );
  late final _ad = TextEditingController(
    text: widget.initial.a.denominator.toString(),
  );
  late final _bn = TextEditingController(
    text: (widget.initial.b?.numerator ?? 1).toString(),
  );
  late final _bd = TextEditingController(
    text: (widget.initial.b?.denominator ?? 2).toString(),
  );
  late FractionOperation _operation = widget.initial.operation;
  @override
  void dispose() {
    for (final c in [_an, _ad, _bn, _bd]) {
      c.dispose();
    }
    super.dispose();
  }

  int _integer(TextEditingController c) {
    final s = normalizeBanglaNumerals(c.text).trim();
    if (!RegExp(r'^\d{1,2}$').hasMatch(s))
      throw const FormatException('Enter a whole number from 0 to 12.');
    return int.parse(s);
  }

  Widget _field(String key, String label, TextEditingController c) => Expanded(
    child: TextField(
      key: ValueKey('fraction-$key'),
      controller: c,
      keyboardType: TextInputType.number,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
      onChanged: (_) => setState(() {}),
    ),
  );
  Widget _inputs(
    String label,
    String key,
    TextEditingController n,
    TextEditingController d,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label),
      const SizedBox(height: 6),
      Row(
        children: [
          _field('$key-n', 'Selected parts', n),
          const SizedBox(width: 8),
          _field('$key-d', 'Equal parts', d),
        ],
      ),
    ],
  );
  @override
  Widget build(BuildContext context) {
    FractionStudy? study;
    String? error;
    try {
      study = FractionStudy(
        operation: _operation,
        a: StudyFraction(_integer(_an), _integer(_ad)),
        b: _operation == FractionOperation.show
            ? null
            : StudyFraction(_integer(_bn), _integer(_bd)),
      );
    } on FormatException catch (e) {
      error = e.message;
    }
    final s = study;
    return Scaffold(
      appBar: AppBar(title: const Text('Fractions and equal parts')),
      bottomNavigationBar: widget.source == null || widget.onSave == null
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: ExperimentSaveAction(
                  snapshot: null,
                  capture: s == null
                      ? null
                      : () => ExperimentSnapshot.fractions(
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
                  'Explore fractions',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const Text(
                  'Each strip represents the same whole. The selected parts have equal size. Change the numerator or denominator to see the difference.',
                ),
                const SizedBox(height: 12),
                InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Operation',
                    border: OutlineInputBorder(),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<FractionOperation>(
                      key: const ValueKey('fraction-operation'),
                      isExpanded: true,
                      value: _operation,
                      items: [
                        for (final op in FractionOperation.values)
                          DropdownMenuItem(value: op, child: Text(op.label)),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _operation = v);
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                _inputs('First fraction', 'a', _an, _ad),
                if (_operation != FractionOperation.show) ...[
                  const SizedBox(height: 12),
                  _inputs('Second fraction', 'b', _bn, _bd),
                ],
                const SizedBox(height: 16),
                if (s == null)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(
                        error ?? 'No valid fraction.',
                        key: const ValueKey('fraction-invalid'),
                      ),
                    ),
                  )
                else ...[
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SelectableText(
                            s.equation,
                            key: const ValueKey('fraction-result'),
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                          if (s.b != null)
                            Text(
                              'Common denominator: ${s.commonDenominator}. Equivalent parts: ${s.commonA}/${s.commonDenominator} and ${s.commonB}/${s.commonDenominator}.',
                            ),
                          if (s.operation == FractionOperation.show)
                            Text('Simplest form: ${s.a.reduced.text}.'),
                          if (s.result != null && s.b != null)
                            Text(
                              'Exact result before simplifying: ${s.result!.text}.',
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  _strip(context, 'First fraction: ${s.a.text}', s.a),
                  if (s.b != null)
                    _strip(context, 'Second fraction: ${s.b!.text}', s.b!),
                  if (s.result != null && s.operation != FractionOperation.show)
                    _strip(
                      context,
                      'Result: ${s.result!.reduced.text}',
                      s.result!,
                    ),
                  const SizedBox(height: 8),
                  const Text(
                    'The diagrams represent equal-sized wholes; comparison and arithmetic use exact integer ratios, not rounded decimals. Denominators 1–12 and nonnegative proper fractions only as inputs. Results can exceed one whole.',
                  ),
                ],
                if (widget.source == null || widget.onSave == null)
                  const Text('Open from a notebook to save this study.'),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _strip(BuildContext context, String label, StudyFraction value) {
    final wholeCount = value.numerator > value.denominator ? 2 : 1;
    final color = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.titleMedium),
          for (var whole = 0; whole < wholeCount; whole++) ...[
            const SizedBox(height: 4),
            Semantics(
              label:
                  'Whole ${whole + 1}: ${(value.numerator - whole * value.denominator).clamp(0, value.denominator)} of ${value.denominator} equal parts',
              child: SizedBox(
                height: 36,
                width: double.infinity,
                child: CustomPaint(
                  painter: _FractionStrip(value, whole, color),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _FractionStrip extends CustomPainter {
  const _FractionStrip(this.value, this.whole, this.colors);
  final StudyFraction value;
  final int whole;
  final ColorScheme colors;
  @override
  void paint(Canvas canvas, Size size) {
    final d = value.denominator;
    final count = (value.numerator - whole * d).clamp(0, d);
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..color = colors.surfaceContainerHighest);
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width * count / d, size.height),
      Paint()..color = colors.primary,
    );
    final stroke = Paint()
      ..color = colors.outline
      ..strokeWidth = 1;
    if (d <= 24) {
      for (var i = 1; i < d; i++) {
        final x = size.width * i / d;
        canvas.drawLine(Offset(x, 0), Offset(x, size.height), stroke);
      }
    }
    if (count > 0) {
      final end = size.width * count / d;
      canvas.drawLine(
        Offset(end, 0),
        Offset(end, size.height),
        Paint()
          ..color = colors.primary
          ..strokeWidth = 2,
      );
    }
    canvas.drawRect(
      rect,
      Paint()
        ..color = colors.outline
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(covariant _FractionStrip old) =>
      old.value != value || old.whole != whole || old.colors != colors;
}
