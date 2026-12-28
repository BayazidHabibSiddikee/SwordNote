import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'ideal_gas_study.dart';
import 'experiment_snapshot.dart';
import 'experiment_save_action.dart';

class IdealGasStudyScreen extends StatefulWidget {
  const IdealGasStudyScreen({
    super.key,
    required this.initial,
    this.source,
    this.initialAxis = GasAxis.volume,
    this.onSave,
  });
  final IdealGasStudy initial;
  final String? source;
  final GasAxis initialAxis;
  final Future<void> Function(ExperimentSnapshot)? onSave;
  @override
  State<IdealGasStudyScreen> createState() => _IdealGasStudyScreenState();
}

class _IdealGasStudyScreenState extends State<IdealGasStudyScreen> {
  late IdealGasStudy _study = widget.initial;
  late GasAxis _axis = widget.initialAxis;
  String _n(double v) => v.toStringAsFixed(3);
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final maxPressure = math.max(
      _study.pressureAt(_axis, _axis.min),
      _study.pressureAt(_axis, _axis.max),
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Ideal gas study')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  'Pressure, volume and temperature',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const Text(
                  'Equilibrium ideal-gas model: PV = nRT. Temperature is absolute (K), pressure absolute (kPa), volume in litres. Changing a control compares equilibrium states, not a real compression or heating process.',
                ),
                if (widget.source != null && widget.onSave != null)
                  ExperimentSaveAction(
                    snapshot: ExperimentSnapshot.gas(
                      source: widget.source!,
                      study: _study,
                      axis: _axis,
                    ),
                    onSave: widget.onSave!,
                  ),
                const SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Pressure: ${_n(_study.pressure)} kPa',
                          key: const ValueKey('gas-pressure'),
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                        Text(
                          'Amount: ${_n(_study.amount)} mol · ${_n(_study.temperature)} K',
                        ),
                        Text('Volume: ${_n(_study.volume)} L'),
                        Semantics(
                          label:
                              'Schematic piston relative to graduation 0 to 100 litres. Current volume ${_study.volume} litres.',
                          child: SizedBox(
                            height: 140,
                            child: CustomPaint(
                              key: const ValueKey('gas-piston'),
                              painter: _Piston(
                                _study.volume,
                                colors.primary,
                                colors.outline,
                              ),
                            ),
                          ),
                        ),
                        const Text(
                          'Container schematic, not a physical pressure vessel.',
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Pressure against selected variable',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final axis in GasAxis.values)
                      ChoiceChip(
                        key: ValueKey('gas-axis-${axis.name}'),
                        label: Text(axis.label),
                        selected: _axis == axis,
                        onSelected: (_) => setState(() => _axis = axis),
                      ),
                  ],
                ),
                Text(
                  _axis == GasAxis.volume
                      ? 'Inverse relationship at fixed amount and temperature.'
                      : _axis == GasAxis.temperature
                      ? 'Linear relationship at fixed amount and volume.'
                      : 'Linear relationship at fixed temperature and volume.',
                ),
                Text('Pressure: 0–${_n(maxPressure)} kPa'),
                Semantics(
                  label:
                      'Calculated pressure graph for ${_axis.label}. Current pressure ${_n(_study.pressure)} kPa.',
                  child: SizedBox(
                    height: 180,
                    child: CustomPaint(
                      key: const ValueKey('gas-plot'),
                      painter: _GasPlot(
                        _study,
                        _axis,
                        maxPressure,
                        colors.primary,
                        colors.outline,
                      ),
                    ),
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(child: Text('${_axis.min} ${_axis.unit}')),
                    Expanded(
                      child: Text(
                        '${_axis.label} →',
                        textAlign: TextAlign.center,
                      ),
                    ),
                    Expanded(
                      child: Text(
                        '${_axis.max} ${_axis.unit}',
                        textAlign: TextAlign.end,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  'Change independent inputs',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                for (final axis in GasAxis.values)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${axis.label}: ${_n(_study.value(axis))} ${axis.unit}',
                      ),
                      Slider(
                        key: ValueKey('gas-input-${axis.name}'),
                        value: _study.value(axis),
                        min: axis.min,
                        max: axis.max,
                        divisions: axis == GasAxis.amount
                            ? 19
                            : axis == GasAxis.volume
                            ? 95
                            : 350,
                        label: _n(_study.value(axis)),
                        onChanged: (v) =>
                            setState(() => _study = _study.withValue(axis, v)),
                      ),
                    ],
                  ),
                OutlinedButton(
                  onPressed: () => setState(() {
                    _study = widget.initial;
                    _axis = widget.initialAxis;
                  }),
                  child: const Text('Reset inputs'),
                ),
                const Text(
                  'R = 8.31446261815324 kPa·L/(mol·K). The ideal equation assumes negligible molecular volume and interactions. Real gases can deviate, especially at high pressure or near condensation; this is not a material or equipment model.',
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

class _Piston extends CustomPainter {
  const _Piston(this.volume, this.color, this.axis);
  final double volume;
  final Color color, axis;
  @override
  void paint(Canvas canvas, Size size) {
    final left = size.width * .17,
        right = size.width * .83,
        top = 15.0,
        bottom = size.height - 15;
    final fill = bottom - (bottom - top) * volume / 100;
    final outline = Paint()
      ..color = axis
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    canvas.drawRect(
      Rect.fromLTRB(left, fill, right, bottom),
      Paint()..color = color.withValues(alpha: .2),
    );
    final walls = Path()
      ..moveTo(left, top)
      ..lineTo(left, bottom)
      ..lineTo(right, bottom)
      ..lineTo(right, top);
    canvas.drawPath(walls, outline);
    canvas.drawLine(
      Offset(left, fill),
      Offset(right, fill),
      Paint()
        ..color = color
        ..strokeWidth = 4,
    );
    canvas.drawLine(
      Offset((left + right) / 2, fill),
      Offset((left + right) / 2, 0),
      outline,
    );
    for (var i = 0; i <= 5; i++) {
      final y = bottom - (bottom - top) * i / 5;
      canvas.drawLine(Offset(left - 7, y), Offset(left, y), outline);
    }
  }

  @override
  bool shouldRepaint(_Piston old) =>
      volume != old.volume || color != old.color || axis != old.axis;
}

class _GasPlot extends CustomPainter {
  const _GasPlot(
    this.study,
    this.variable,
    this.maxPressure,
    this.color,
    this.axis,
  );
  final IdealGasStudy study;
  final GasAxis variable;
  final double maxPressure;
  final Color color, axis;
  @override
  void paint(Canvas canvas, Size size) {
    final w = math.max(0.0, size.width - 10),
        h = math.max(0.0, size.height - 10);
    double x(double v) =>
        5 + (v - variable.min) / (variable.max - variable.min) * w;
    double y(double p) => size.height - 5 - p / maxPressure * h;
    final grid = Paint()
      ..color = axis
      ..strokeWidth = 1;
    canvas.drawLine(Offset(5, 5), Offset(5, size.height - 5), grid);
    canvas.drawLine(
      Offset(5, size.height - 5),
      Offset(size.width - 5, size.height - 5),
      grid,
    );
    final curve = Path();
    for (var i = 0; i <= 120; i++) {
      final v = variable.min + (variable.max - variable.min) * i / 120;
      final p = Offset(x(v), y(study.pressureAt(variable, v)));
      if (i == 0)
        curve.moveTo(p.dx, p.dy);
      else
        curve.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(
      curve,
      Paint()
        ..color = color
        ..strokeWidth = 2
        ..style = PaintingStyle.stroke,
    );
    final point = Offset(x(study.value(variable)), y(study.pressure));
    canvas.drawCircle(point, 5, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_GasPlot old) =>
      study != old.study ||
      variable != old.variable ||
      maxPressure != old.maxPressure ||
      color != old.color ||
      axis != old.axis;
}
