import 'package:flutter/material.dart';

import 'dc_circuit_study.dart';
import 'dc_exam_practice_screen.dart';
import 'formula_visualization_screen.dart';
import 'interactive_formula_graph.dart';
import 'study_result_section.dart';

class DcCircuitScreen extends StatefulWidget {
  const DcCircuitScreen({super.key, required this.initial});
  final DcCircuitStudy initial;

  @override
  State<DcCircuitScreen> createState() => _DcCircuitScreenState();
}

class _DcCircuitScreenState extends State<DcCircuitScreen> {
  late DcCircuitStudy _study = widget.initial;
  late final _voltage = TextEditingController(text: _study.voltage.toString());
  late final _r1 = TextEditingController(text: _study.r1.toString());
  late final _r2 = TextEditingController(text: _study.r2.toString());
  String? _error;

  String _n(double number) => number.toStringAsPrecision(5);
  void _probe(double voltage) {
    setState(() {
      _study = _study.copyWith(voltage: voltage);
      _voltage.text = voltage.toString();
    });
  }

  void _apply() {
    final v = double.tryParse(_voltage.text);
    final a = double.tryParse(_r1.text);
    final b = double.tryParse(_r2.text);
    if (v == null || a == null || b == null) {
      setState(() => _error = 'Enter three valid numbers.');
      return;
    }
    try {
      final next = _study.copyWith(voltage: v, r1: a, r2: b);
      setState(() {
        _study = next;
        _error = null;
      });
      FocusScope.of(context).unfocus();
    } on FormatException catch (e) {
      setState(() => _error = e.message);
    }
  }

  void _reset() {
    setState(() {
      _study = widget.initial;
      _voltage.text = _study.voltage.toString();
      _r1.text = _study.r1.toString();
      _r2.text = _study.r2.toString();
      _error = null;
    });
  }

  @override
  void dispose() {
    _voltage.dispose();
    _r1.dispose();
    _r2.dispose();
    super.dispose();
  }

  Widget _input(String label, TextEditingController controller, String key) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: TextField(
          key: ValueKey(key),
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: label,
            border: const OutlineInputBorder(),
          ),
        ),
      );

  Widget _readout(String label, String text, String key) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Text('$label: $text', key: ValueKey(key)),
  );

  @override
  Widget build(BuildContext context) {
    final s = _study;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Electrical computation'),
        actions: [
          IconButton(
            tooltip: 'Circuit exam practice',
            icon: const Icon(Icons.quiz_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (practiceContext) => DcExamPracticeScreen(
                  openCircuit: (circuit) => Navigator.of(practiceContext).push(
                    MaterialPageRoute<void>(
                      builder: (_) => DcCircuitScreen(initial: circuit),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              padding: const EdgeInsets.all(12),
              children: [
                StudyResultSection(
                  key: const ValueKey('dc-graph-section'),
                  title: 'Current vs supply voltage',
                  children: [
                    InteractiveFormulaGraph(
                      paintKey: const ValueKey('dc-graph'),
                      label:
                          'Current versus applied voltage for ${s.topology.name}.',
                      painter: FormulaGraphPainter(
                        s.plot,
                        DcCircuitStudy.voltageAxis,
                        'I',
                        'A',
                        s.totalCurrent,
                        s.voltage,
                      ),
                      onProbe: _probe,
                      height: 200,
                    ),
                    const Text(
                      'Tap or drag along the plot. The vertical scale stays fixed when switching topology.',
                    ),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final topology in DcTopology.values)
                          ChoiceChip(
                            key: ValueKey('dc-${topology.name}'),
                            label: Text(
                              topology == DcTopology.series
                                  ? 'Series'
                                  : 'Parallel',
                            ),
                            selected: s.topology == topology,
                            onSelected: (_) => setState(
                              () => _study = s.copyWith(topology: topology),
                            ),
                          ),
                      ],
                    ),
                    Text(
                      'Supply: ${_n(s.voltage)} V · Current: ${_n(s.totalCurrent)} A',
                      key: const ValueKey('dc-probe'),
                    ),
                    Slider(
                      key: const ValueKey('dc-voltage-slider'),
                      min: 0,
                      max: 12,
                      value: s.voltage,
                      semanticFormatterCallback: (x) => '${_n(x)} volts',
                      onChanged: _probe,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                StudyResultSection(
                  key: const ValueKey('dc-equation-section'),
                  title: 'Equation and results',
                  children: [
                    Text(
                      s.isSeries ? 'Rₑq = R₁ + R₂' : '1/Rₑq = 1/R₁ + 1/R₂',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const Text('I = V / Rₑq    P = VI'),
                    _readout(
                      'Equivalent resistance',
                      '${_n(s.equivalentResistance)} Ω',
                      'dc-resistance',
                    ),
                    _readout(
                      'Total current',
                      '${_n(s.totalCurrent)} A',
                      'dc-current',
                    ),
                    _readout(
                      'Total power',
                      '${_n(s.totalPower)} W',
                      'dc-power',
                    ),
                    const Divider(),
                    _readout(
                      'R₁',
                      '${_n(s.r1)} Ω · ${_n(s.first.voltage)} V · ${_n(s.first.current)} A · ${_n(s.first.power)} W',
                      'dc-branch1',
                    ),
                    _readout(
                      'R₂',
                      '${_n(s.r2)} Ω · ${_n(s.second.voltage)} V · ${_n(s.second.current)} A · ${_n(s.second.power)} W',
                      'dc-branch2',
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                StudyResultSection(
                  key: const ValueKey('dc-explanation-section'),
                  title: 'What it means',
                  children: [
                    Text(
                      s.isSeries
                          ? 'One current flows through both resistors. The voltage divides across them in proportion to resistance.'
                          : 'Both resistors see the same voltage. Their branch currents add, and the smaller resistance draws more current.',
                    ),
                    const Text(
                      'Ideal mathematical model only. Real components have current, power and temperature limits.',
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                StudyResultSection(
                  title: 'Circuit diagram',
                  children: [
                    Semantics(
                      label: s.isSeries
                          ? 'Two resistors in series across an ideal voltage source.'
                          : 'Two resistors in parallel across an ideal voltage source.',
                      child: SizedBox(
                        height: 148,
                        child: CustomPaint(
                          painter: _CircuitPainter(
                            s.isSeries,
                            Theme.of(context).colorScheme.onSurface,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                StudyResultSection(
                  title: 'Change circuit values',
                  children: [
                    _input('Supply voltage (V)', _voltage, 'dc-input-v'),
                    _input('R₁ (Ω)', _r1, 'dc-input-r1'),
                    _input('R₂ (Ω)', _r2, 'dc-input-r2'),
                    if (_error != null)
                      Text(
                        _error!,
                        key: const ValueKey('dc-error'),
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    FilledButton(
                      onPressed: _apply,
                      child: const Text('Apply values'),
                    ),
                    TextButton(
                      onPressed: _reset,
                      child: const Text('Reset example'),
                    ),
                    const Text(
                      'Explore-only preview; notebook saving for this circuit model is not supported yet.',
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Ideal closed circuit with a battery symbol, two rectangular resistors and
/// topology-dependent wires. Numeric branch results are displayed separately.
class _CircuitPainter extends CustomPainter {
  const _CircuitPainter(this.series, this.color);
  final bool series;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    final left = 25.0,
        right = size.width - 25,
        top = 24.0,
        bottom = size.height - 24;
    final mid = (top + bottom) / 2;
    if (right - left < 75) return;
    void line(double x, double y, double a, double b) =>
        canvas.drawLine(Offset(x, y), Offset(a, b), p);
    void label(String text, Offset point) {
      final tp = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(color: color, fontSize: 14),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, point);
    }

    // Battery/source vertical on left.
    line(left, top, left, mid - 5);
    line(left - 10, mid - 5, left + 10, mid - 5);
    line(left - 6, mid + 5, left + 6, mid + 5);
    line(left, mid + 5, left, bottom);
    label('V', Offset(left + 13, mid - 9));
    line(left, bottom, right, bottom);
    if (series) {
      final w = (right - left) / 5;
      final a = left + w, b = left + 3 * w;
      line(left, top, a, top);
      canvas.drawRect(Rect.fromLTWH(a, top - 8, w, 16), p);
      line(a + w, top, b, top);
      canvas.drawRect(Rect.fromLTWH(b, top - 8, w, 16), p);
      line(b + w, top, right, top);
      line(right, top, right, bottom);
      label('R₁', Offset(a, top + 12));
      label('R₂', Offset(b, top + 12));
    } else {
      final a = left + (right - left) * .53;
      line(left, top, right, top);
      for (final entry in [(a, 'R₁'), (right, 'R₂')]) {
        final x = entry.$1;
        line(x, top, x, mid - 18);
        canvas.drawRect(Rect.fromLTWH(x - 8, mid - 18, 16, 36), p);
        line(x, mid + 18, x, bottom);
        label(entry.$2, Offset(x - 32, mid - 10));
      }
    }
  }

  @override
  bool shouldRepaint(covariant _CircuitPainter oldDelegate) =>
      oldDelegate.series != series || oldDelegate.color != color;
}
