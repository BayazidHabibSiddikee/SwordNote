import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'arithmetic_study.dart';
import 'bangla_numerals.dart';
import 'experiment_snapshot.dart';
import 'experiment_save_action.dart';

class ArithmeticStudyScreen extends StatefulWidget {
  const ArithmeticStudyScreen({
    super.key,
    required this.initial,
    this.source,
    this.onSave,
  });
  final ArithmeticStudy initial;
  final String? source;
  final Future<void> Function(ExperimentSnapshot)? onSave;
  @override
  State<ArithmeticStudyScreen> createState() => _ArithmeticStudyScreenState();
}

class _ArithmeticStudyScreenState extends State<ArithmeticStudyScreen> {
  late final _a = TextEditingController(text: widget.initial.a.toString());
  late final _b = TextEditingController(text: widget.initial.b.toString());
  late ArithmeticOperation _op = widget.initial.operation;
  @override
  void dispose() {
    _a.dispose();
    _b.dispose();
    super.dispose();
  }

  void _step(TextEditingController c, int amount) {
    final value = int.tryParse(normalizeBanglaNumerals(c.text));
    if (value == null) return;
    setState(() => c.text = (value + amount).clamp(0, 100).toString());
  }

  Widget _field(TextEditingController c, String key, String label) => Row(
    children: [
      Expanded(
        child: TextField(
          key: ValueKey('arithmetic-$key'),
          controller: c,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText: label,
            border: const OutlineInputBorder(),
          ),
          onChanged: (_) => setState(() {}),
        ),
      ),
      IconButton(
        tooltip: 'Decrease $label',
        onPressed: () => _step(c, -1),
        icon: const Icon(Icons.remove_circle_outline),
      ),
      IconButton(
        tooltip: 'Increase $label',
        onPressed: () => _step(c, 1),
        icon: const Icon(Icons.add_circle_outline),
      ),
    ],
  );
  void _reset() => setState(() {
    _a.text = widget.initial.a.toString();
    _b.text = widget.initial.b.toString();
    _op = widget.initial.operation;
  });
  @override
  Widget build(BuildContext context) {
    ArithmeticStudy? study;
    String? issue;
    try {
      study = ArithmeticStudy(
        operation: _op,
        a: ArithmeticStudy.parseNumber(_a.text),
        b: ArithmeticStudy.parseNumber(_b.text),
      );
    } on FormatException catch (e) {
      issue = e.message;
    }
    final current = study;
    return Scaffold(
      appBar: AppBar(title: const Text('Whole-number arithmetic')),
      bottomNavigationBar: widget.source == null || widget.onSave == null
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: ExperimentSaveAction(
                  snapshot: null,
                  capture: current == null
                      ? null
                      : () => ExperimentSnapshot.arithmetic(
                          source: widget.source!,
                          study: current,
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
                  'See how numbers fit together',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const Text(
                  'Change the numbers, count the objects and check the result. This worksheet works with small whole numbers.',
                ),
                const SizedBox(height: 12),
                InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Operation',
                    border: OutlineInputBorder(),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<ArithmeticOperation>(
                      key: const ValueKey('arithmetic-operation'),
                      isExpanded: true,
                      value: _op,
                      items: [
                        for (final op in ArithmeticOperation.values)
                          DropdownMenuItem(
                            value: op,
                            child: Text('${op.symbol}  ${op.label}'),
                          ),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _op = v);
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                _field(_a, 'a', switch (_op) {
                  ArithmeticOperation.add => 'First amount',
                  ArithmeticOperation.subtract => 'Start with',
                  ArithmeticOperation.multiply => 'Rows',
                  ArithmeticOperation.divide => 'Objects to share',
                }),
                const SizedBox(height: 8),
                _field(_b, 'b', switch (_op) {
                  ArithmeticOperation.add => 'Add this many',
                  ArithmeticOperation.subtract => 'Take away',
                  ArithmeticOperation.multiply => 'Objects per row',
                  ArithmeticOperation.divide => 'Number of groups',
                }),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: _reset,
                    child: const Text('Reset original'),
                  ),
                ),
                if (current == null)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(
                        issue ?? 'No valid result.',
                        key: const ValueKey('arithmetic-invalid'),
                      ),
                    ),
                  )
                else ...[
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Result',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          SelectableText(
                            current.equation,
                            key: const ValueKey('arithmetic-result'),
                            style: Theme.of(context).textTheme.headlineMedium,
                          ),
                          Text(_explanation(current)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (current.operation == ArithmeticOperation.add ||
                      current.operation == ArithmeticOperation.subtract) ...[
                    Text(
                      'Count the objects in rows of ten',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text(
                      current.operation == ArithmeticOperation.add
                          ? 'Circles: first amount · Squares: added amount'
                          : 'Circles: remaining · Crossed-out squares: taken away',
                    ),
                    _CounterBoard(current),
                    Text(
                      'Tens and ones in the answer: ${current.result ~/ 10} tens + ${current.result % 10} ones',
                      key: const ValueKey('arithmetic-tens'),
                    ),
                  ] else if (current.operation ==
                      ArithmeticOperation.multiply) ...[
                    Text(
                      'Equal-row array',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text('${current.a} rows of ${current.b} objects'),
                    if (current.a == 0 || current.b == 0)
                      const Text(
                        'No objects: a zero factor gives a product of zero.',
                      )
                    else
                      _CounterBoard(current),
                  ] else ...[
                    Text(
                      'Share into ${current.b} equal groups',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    for (var i = 0; i < current.b; i++)
                      _group(
                        context,
                        'Group ${i + 1}: ${current.result} objects',
                        current.result,
                        key: ValueKey('arithmetic-group-$i'),
                      ),
                    _group(
                      context,
                      'Left over: ${current.remainder}',
                      current.remainder,
                      key: const ValueKey('arithmetic-remainder'),
                    ),
                    Text(
                      'Check: ${current.b} × ${current.result} + ${current.remainder} = ${current.a}',
                    ),
                  ],
                ],
                const SizedBox(height: 12),
                const Text(
                  'The arithmetic is exact within these bounds. Equal sharing shows the whole-number quotient and remainder, not a rounded decimal.',
                ),
                if (widget.source == null || widget.onSave == null)
                  const Text('Open from a notebook to save this study.'),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _explanation(ArithmeticStudy s) => switch (s.operation) {
    ArithmeticOperation.add =>
      'Start with ${s.a}. Put ${s.b} more beside them. Count the total: ${s.result}.',
    ArithmeticOperation.subtract =>
      'Start with ${s.a}. Cross out ${s.b}. Count what remains: ${s.result}.',
    ArithmeticOperation.multiply =>
      'Make ${s.a} equal rows with ${s.b} objects each. Count ${s.result} objects in total.',
    ArithmeticOperation.divide =>
      'Share ${s.a} objects among ${s.b} groups. Each gets ${s.result}; ${s.remainder} cannot be shared equally as whole objects.',
  };
  Widget _group(
    BuildContext context,
    String label,
    int count, {
    required Key key,
  }) => Card(
    key: key,
    child: Padding(
      padding: const EdgeInsets.all(10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(label, style: Theme.of(context).textTheme.titleSmall),
          if (count > 0)
            Semantics(
              label: '$count objects',
              child: Wrap(
                spacing: 4,
                runSpacing: 4,
                children: [
                  for (var i = 0; i < count; i++)
                    Icon(
                      Icons.circle,
                      size: 16,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                ],
              ),
            )
          else
            const Text('None'),
        ],
      ),
    ),
  );
}

class _CounterBoard extends StatelessWidget {
  const _CounterBoard(this.study);
  final ArithmeticStudy study;
  @override
  Widget build(BuildContext context) {
    final multiply = study.operation == ArithmeticOperation.multiply;
    final cols = multiply ? study.b : 10;
    final count = multiply
        ? study.result
        : (study.operation == ArithmeticOperation.add ? study.result : study.a);
    final rows = multiply ? study.a : math.max(1, (count / 10).ceil());
    return LayoutBuilder(
      builder: (context, c) {
        final cell = math.min(30.0, (c.maxWidth - 8) / math.max(1, cols));
        return Semantics(
          label: study.operation == ArithmeticOperation.add
              ? '${study.a} first objects and ${study.b} added, total ${study.result}'
              : study.operation == ArithmeticOperation.subtract
              ? '${study.result} remaining and ${study.b} crossed out'
              : '${study.a} rows of ${study.b}, total ${study.result}',
          child: SizedBox(
            key: const ValueKey('arithmetic-board'),
            height: rows * cell + 8,
            child: CustomPaint(
              painter: ArithmeticBoardPainter(
                study,
                Theme.of(context).colorScheme,
                cols,
                rows,
                cell,
              ),
            ),
          ),
        );
      },
    );
  }
}

class ArithmeticBoardPainter extends CustomPainter {
  const ArithmeticBoardPainter(
    this.study,
    this.colors,
    this.cols,
    this.rows,
    this.cell,
  );
  final ArithmeticStudy study;
  final ColorScheme colors;
  final int cols, rows;
  final double cell;
  @override
  void paint(Canvas canvas, Size size) {
    if (cell <= 0) return;
    final x0 = (size.width - cols * cell) / 2;
    const y0 = 4.0;
    final total = study.operation == ArithmeticOperation.subtract
        ? study.a
        : study.result;
    for (var i = 0; i < rows * cols; i++) {
      final p = Offset(
        x0 + (i % cols + .5) * cell,
        y0 + (i ~/ cols + .5) * cell,
      );
      final rect = Rect.fromCenter(
        center: p,
        width: cell - 2,
        height: cell - 2,
      );
      canvas.drawRect(
        rect,
        Paint()
          ..color = colors.outlineVariant
          ..style = PaintingStyle.stroke,
      );
      if (i >= total) continue;
      final secondary =
          study.operation == ArithmeticOperation.add && i >= study.a;
      final removed =
          study.operation == ArithmeticOperation.subtract && i >= study.result;
      if (secondary || removed) {
        final square = Rect.fromCenter(
          center: p,
          width: cell * .58,
          height: cell * .58,
        );
        canvas.drawRect(
          square,
          Paint()
            ..color = (removed ? colors.outline : colors.tertiary)
            ..style = (removed ? PaintingStyle.stroke : PaintingStyle.fill),
        );
        if (removed) {
          final paint = Paint()
            ..color = colors.error
            ..strokeWidth = 2;
          canvas.drawLine(square.topLeft, square.bottomRight, paint);
          canvas.drawLine(square.topRight, square.bottomLeft, paint);
        }
      } else
        canvas.drawCircle(p, cell * .29, Paint()..color = colors.primary);
    }
  }

  @override
  bool shouldRepaint(covariant ArithmeticBoardPainter old) =>
      old.study != study || old.colors != colors || old.cell != cell;
}
