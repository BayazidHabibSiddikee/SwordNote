import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'ph_study.dart';
import 'experiment_snapshot.dart';
import 'experiment_save_action.dart';

class PhStudyScreen extends StatefulWidget {
  const PhStudyScreen({
    super.key,
    required this.initial,
    this.source,
    this.onSave,
  });
  final PhStudy initial;
  final String? source;
  final Future<void> Function(ExperimentSnapshot)? onSave;
  @override
  State<PhStudyScreen> createState() => _PhStudyScreenState();
}

class _PhStudyScreenState extends State<PhStudyScreen> {
  late PhStudy _study = widget.initial;
  void _set({PhKind? kind, double? c, double? factor}) => setState(
    () => _study = PhStudy(
      kind: kind ?? _study.kind,
      concentration: c ?? _study.concentration,
      dilution: factor ?? _study.dilution,
    ),
  );
  String _n(double v) => v.toStringAsFixed(3);
  String _sci(double v) => v.toStringAsExponential(4);
  @override
  Widget build(BuildContext context) {
    final initial = _study.at(1),
        now = _study.at(_study.dilution),
        colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('pH and dilution')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  'Acidity and dilution',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const Text(
                  'Ideal aqueous strong monoprotic acid or monobasic base at 25 °C. Complete dissociation and water autoionization (Kw = 10⁻¹⁴) included. This is a calculation, not a chemical handling or mixing procedure.',
                ),
                if (widget.source != null && widget.onSave != null)
                  ExperimentSaveAction(
                    snapshot: ExperimentSnapshot.ph(
                      source: widget.source!,
                      study: _study,
                    ),
                    onSave: widget.onSave!,
                  ),
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          _study.kind.label,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        Text(
                          'pH: ${_n(now.ph)}',
                          key: const ValueKey('ph-result'),
                          style: Theme.of(context).textTheme.headlineMedium,
                        ),
                        Text(
                          'Initial pH: ${_n(initial.ph)} · pOH: ${_n(now.poh)}',
                        ),
                        Text(
                          'Formal concentration: ${_sci(_study.finalConcentration)} mol/L',
                          key: const ValueKey('ph-concentration'),
                        ),
                        Text('[H⁺]: ${_sci(now.hydrogen)} mol/L'),
                        Text('[OH⁻]: ${_sci(now.hydroxide)} mol/L'),
                        const SizedBox(height: 10),
                        Semantics(
                          label:
                              'pH scale 0 to 14, neutral at 7. Current pH ${_n(now.ph)}.',
                          child: SizedBox(
                            height: 44,
                            child: CustomPaint(
                              painter: _PhScale(now.ph, colors.onSurface),
                            ),
                          ),
                        ),
                        const Row(
                          children: [
                            Expanded(child: Text('0 · acid')),
                            Expanded(
                              child: Text(
                                '7 · neutral',
                                textAlign: TextAlign.center,
                              ),
                            ),
                            Expanded(
                              child: Text(
                                '14 · base',
                                textAlign: TextAlign.end,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'pH against logarithmic dilution factor',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const Text(
                  'Horizontal axis: dilution ×1, ×10, ×100, ×1000. Dashed line marks pH 7. Vertical scale 0–14.',
                ),
                Semantics(
                  label: 'Calculated pH against dilution. pH approaches seven as dilution increases.',
                  child: SizedBox(
                    height: 170,
                    child: CustomPaint(
                      key: const ValueKey('ph-plot'),
                      painter: _PhPlot(_study, colors.primary, colors.outline),
                    ),
                  ),
                ),
                const Row(
                  children: [
                    Expanded(child: Text('1×')),
                    Expanded(child: Text('10×', textAlign: TextAlign.center)),
                    Expanded(child: Text('100×', textAlign: TextAlign.center)),
                    Expanded(child: Text('1000×', textAlign: TextAlign.end)),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  'Model inputs',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final kind in PhKind.values)
                      ChoiceChip(
                        key: ValueKey('ph-kind-${kind.name}'),
                        label: Text(kind.label),
                        selected: _study.kind == kind,
                        onSelected: (_) => _set(kind: kind),
                      ),
                  ],
                ),
                Text(
                  'Starting formal concentration: ${_sci(_study.concentration)} mol/L',
                ),
                Slider(
                  key: const ValueKey('ph-log-c'),
                  min: -9,
                  max: -1,
                  divisions: 80,
                  value: (math.log(_study.concentration) / math.ln10)
                      .clamp(-9.0, -1.0)
                      .toDouble(),
                  label: _sci(_study.concentration),
                  onChanged: (v) => _set(
                    c: math.pow(10, v).toDouble().clamp(1e-9, .1).toDouble(),
                  ),
                ),
                Text('Dilution factor: ${_n(_study.dilution)}×'),
                Slider(
                  key: const ValueKey('ph-log-factor'),
                  min: 0,
                  max: 3,
                  divisions: 60,
                  value: (math.log(_study.dilution) / math.ln10)
                      .clamp(0.0, 3.0)
                      .toDouble(),
                  label: _n(_study.dilution),
                  onChanged: (v) => _set(
                    factor: math
                        .pow(10, v)
                        .toDouble()
                        .clamp(1.0, 1000.0)
                        .toDouble(),
                  ),
                ),
                OutlinedButton(
                  onPressed: () => setState(() => _study = widget.initial),
                  child: const Text('Reset inputs'),
                ),
                const Text(
                  'Formal concentration after dilution is c/f. Water equilibrium requires [H⁺][OH⁻] = Kw. pH = −log₁₀[H⁺]; pOH = −log₁₀[OH⁻]. This approximation uses concentration rather than activity and excludes weak acids, mixtures, buffers and temperature changes.',
                ),
                if (widget.source == null || widget.onSave == null)
                  const Text(
                    'This worksheet is temporary. Open from a notebook to save it.',
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PhScale extends CustomPainter {
  const _PhScale(this.ph, this.ink);
  final double ph;
  final Color ink;
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTRB(5, 10, size.width - 5, size.height - 10);
    final gradient = LinearGradient(
      colors: [
        Colors.red.shade700,
        Colors.amber.shade600,
        Colors.green.shade600,
        Colors.blue.shade700,
        Colors.purple.shade700,
      ],
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(5)),
      Paint()..shader = gradient.createShader(rect),
    );
    final x = rect.left + rect.width * ph / 14;
    canvas.drawLine(
      Offset(x, 2),
      Offset(x, size.height - 2),
      Paint()
        ..color = ink
        ..strokeWidth = 3,
    );
    canvas.drawCircle(Offset(x, 5), 3, Paint()..color = ink);
  }

  @override
  bool shouldRepaint(_PhScale old) => ph != old.ph || ink != old.ink;
}

class _PhPlot extends CustomPainter {
  const _PhPlot(this.study, this.color, this.axis);
  final PhStudy study;
  final Color color, axis;
  @override
  void paint(Canvas canvas, Size size) {
    final w = math.max(0.0, size.width - 10),
        h = math.max(0.0, size.height - 10);
    double y(double ph) => size.height - 5 - ph / 14 * h;
    final guide = Paint()
      ..color = axis
      ..strokeWidth = 1;
    canvas.drawLine(Offset(5, 5), Offset(5, size.height - 5), guide);
    canvas.drawLine(
      Offset(5, size.height - 5),
      Offset(size.width - 5, size.height - 5),
      guide,
    );
    for (double x = 5; x < size.width - 5; x += 10) {
      canvas.drawLine(
        Offset(x, y(7)),
        Offset(math.min(x + 5, size.width - 5), y(7)),
        guide,
      );
    }
    final path = Path();
    for (var i = 0; i <= 120; i++) {
      final log = i / 120 * 3, factor = math.pow(10, log).toDouble();
      final p = Offset(5 + w * i / 120, y(study.at(factor).ph));
      if (i == 0)
        path.moveTo(p.dx, p.dy);
      else
        path.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..strokeWidth = 2
        ..style = PaintingStyle.stroke,
    );
    final log = math.log(study.dilution) / math.ln10;
    canvas.drawCircle(
      Offset(5 + w * log / 3, y(study.at(study.dilution).ph)),
      5,
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_PhPlot old) =>
      study != old.study || color != old.color || axis != old.axis;
}
