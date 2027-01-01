import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:swordnote/core/theme/theme.dart';

import 'formula_engine.dart';
import 'study_result_section.dart';
import 'study_visual_frame.dart';
import 'interactive_formula_graph.dart';
import 'formula_study_explanation.dart';
import 'formula_solve_screen.dart';
import 'written_physics_problem.dart';
import 'bangla_numerals.dart';
import 'formula_change.dart';
import 'formula_change_screen.dart';
import 'formula_integral_screen.dart';
import 'formula_comparison_screen.dart';
import 'formula_snapshot.dart';
import 'experiment_snapshot.dart';

String _number(double n) {
  if (n.abs() >= 1e6 || (n != 0 && n.abs() < .001))
    return n.toStringAsExponential(3);
  return n.toStringAsFixed(3).replaceFirst(RegExp(r'\.?0+$'), '');
}

class FormulaVisualizationScreen extends StatefulWidget {
  const FormulaVisualizationScreen({
    super.key,
    required this.model,
    this.source,
    this.initialSnapshot,
    this.onSave,
    this.onSaveExperiment,
  });
  final FormulaModel model;
  final String? source;
  final FormulaSnapshot? initialSnapshot;
  final Future<void> Function(FormulaSnapshot)? onSave;
  final Future<void> Function(ExperimentSnapshot)? onSaveExperiment;
  @override
  State<FormulaVisualizationScreen> createState() =>
      _FormulaVisualizationScreenState();
}

class _FormulaVisualizationScreenState
    extends State<FormulaVisualizationScreen> {
  late Map<String, double> _values;
  late String _axis;
  late RangeValues _domain;
  late final Map<String, TextEditingController> _controllers;
  final Map<String, String> _errors = {};
  final _scrollController = ScrollController();
  bool _saving = false;
  late final WrittenPhysicsProblem? _originalPhysics;
  FormulaModel get model => widget.initialSnapshot?.model ?? widget.model;
  @override
  void initState() {
    super.initState();
    final original = WrittenPhysicsProblem.tryParse(
      widget.source ?? widget.initialSnapshot?.source ?? '',
    );
    _originalPhysics =
        original != null &&
            original.model.equation == model.equation &&
            original.model.scene == model.scene
        ? original
        : null;
    _values = model.samples;
    _axis = switch (model.scene) {
      FormulaScene.kinetic || FormulaScene.momentum => 'v',
      FormulaScene.potential => 'h',
      FormulaScene.circuit || FormulaScene.power => 'I',
      FormulaScene.elastic => 'x',
      _ => model.variables.first.symbol,
    };
    _resetDomain();
    final saved = widget.initialSnapshot;
    if (saved != null) {
      _values = Map.of(saved.values);
      _axis = saved.axis;
      _domain = RangeValues(saved.domainMin, saved.domainMax);
    }
    _controllers = {
      for (final v in model.variables)
        v.symbol: TextEditingController(
          text: saved == null
              ? _number(v.initial)
              : saved.values[v.symbol]!.toString(),
        ),
    };
  }

  void _resetDomain() {
    final v = model.variables.firstWhere((v) => v.symbol == _axis);
    _domain = RangeValues(v.min, v.max);
  }

  @override
  void dispose() {
    for (final c in _controllers.values) c.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _exact(FormulaVariable v, String text) {
    final value = double.tryParse(
      normalizeBanglaNumerals(text).trim().replaceAll('−', '-'),
    );
    setState(() {
      if (value == null || !value.isFinite || value < v.min || value > v.max) {
        _errors[v.symbol] = 'Use ${_number(v.min)} to ${_number(v.max)}';
      } else {
        _errors.remove(v.symbol);
        _values[v.symbol] = value;
      }
    });
  }

  void _slide(FormulaVariable v, double value) {
    setState(() {
      _errors.remove(v.symbol);
      final shown = double.tryParse(_number(value)) ?? value;
      _values[v.symbol] = shown.clamp(v.min, v.max).toDouble();
      _controllers[v.symbol]!.text = _number(_values[v.symbol]!);
    });
  }

  void _reset() {
    setState(() {
      _errors.clear();
      _values = _originalPhysics == null
          ? model.samples
          : Map.of(_originalPhysics.values);
      _resetDomain();
      for (final v in model.variables) {
        _controllers[v.symbol]!.text = _originalPhysics == null
            ? _number(v.initial)
            : _values[v.symbol]!.toString();
      }
    });
  }

  Future<void> _solve() async {
    if (_errors.isNotEmpty) return;
    final selected = await Navigator.of(context).push<FormulaSolveSelection>(
      MaterialPageRoute(
        builder: (_) => FormulaSolveScreen(
          model: model,
          axis: _axis,
          values: Map.of(_values),
          lower: _domain.start,
          upper: _domain.end,
          source:
              widget.source ?? widget.initialSnapshot?.source ?? model.equation,
          onSave: widget.onSaveExperiment,
        ),
      ),
    );
    if (!mounted || selected == null) return;
    final v = model.variables.firstWhere((v) => v.symbol == selected.symbol);
    final raw = selected.value.toString();
    _controllers[v.symbol]!.text = raw;
    _exact(v, raw);
  }

  Future<void> _save() async {
    if (_saving || widget.onSave == null || _errors.isNotEmpty) return;
    setState(() => _saving = true);
    try {
      final snapshot = FormulaSnapshot.capture(
        source:
            widget.source ?? widget.initialSnapshot?.source ?? model.equation,
        model: model,
        values: _values,
        axis: _axis,
        domainMin: _domain.start,
        domainMax: _domain.end,
      );
      await widget.onSave!(snapshot);
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Visualization saved to notebook on this device.'),
          ),
        );
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not save visualization. Check your inputs or notebook and retry.',
            ),
          ),
        );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final result = _errors.isEmpty ? model.evaluate(_values) : null;
    final plot = _errors.isEmpty
        ? model.plot(
            _axis,
            _values,
            domainMin: _domain.start,
            domainMax: _domain.end,
            sampleCount: 161,
          )
        : null;
    final axis = model.variables.firstWhere((v) => v.symbol == _axis);
    final phoneLayout = MediaQuery.sizeOf(context).shortestSide < 600;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Formula visualization'),
        actions: [
          if (widget.onSave != null)
            IconButton(
              tooltip: 'Save visualization to notebook',
              onPressed:
                  _saving ||
                      _errors.isNotEmpty ||
                      (result == null && plot == null)
                  ? null
                  : _save,
              icon: _saving
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.bookmark_add_outlined),
            ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: SingleChildScrollView(
              controller: _scrollController,
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.symmetric(
                horizontal: phoneLayout ? 10 : 12,
                vertical: phoneLayout ? 8 : 12,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  StudyResultSection(
                    key: const ValueKey('formula-graph-section'),
                    title: 'Relationship graph',
                    children: [
                      Text(
                        '${model.output} vs ${axis.label} ($_axis)',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 8),
                      if (plot == null)
                        const Text(
                          'No finite graph in the selected input range.',
                        )
                      else ...[
                        StudyVisualFrame(
                          aspectRatio: phoneLayout ? 2.25 : 1.4,
                          child: InteractiveFormulaGraph(
                            label:
                                'Graph of ${model.output} versus $_axis; ${plot.hasGaps ? 'undefined or clipped samples are not joined' : 'sampled relationship'}',
                            painter: FormulaGraphPainter(
                              plot,
                              axis,
                              model.output,
                              model.unit,
                              result,
                              _values[_axis]!,
                            ),
                            onProbe: (value) => _slide(axis, value),
                            height: phoneLayout ? 132 : 160,
                            paintKey: const ValueKey('formula-graph-plot'),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Domain shown: ${_number(plot.minX)} to ${_number(plot.maxX)} ${axis.unit}.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        Text(
                          'Tap or drag across the graph to inspect a value.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        if (result != null &&
                            _values[_axis]! >= plot.minX &&
                            _values[_axis]! <= plot.maxX &&
                            result >= plot.minY &&
                            result <= plot.maxY)
                          Text(
                            'Gold dot: your current values.',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        if (plot.hasGaps)
                          const Text(
                            'Undefined, out-of-window, or discontinuous samples are split into separate curves.',
                          ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 10),
                  StudyResultSection(
                    key: const ValueKey('formula-equation-section'),
                    title: 'Equation',
                    children: [
                      Text(
                        model.title,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 4),
                      SelectableText(
                        model.equation,
                        style: phoneLayout
                            ? Theme.of(context).textTheme.titleLarge
                            : Theme.of(context).textTheme.headlineSmall,
                      ),
                      const Divider(height: 20),
                      if (result == null)
                        Text(
                          'No valid result for the current input',
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        )
                      else
                        Wrap(
                          spacing: 12,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text('Calculated ${model.output}'),
                            Text(
                              '${_number(result)}${model.unit.isEmpty ? '' : ' ${model.unit}'}',
                              key: const ValueKey('formula-readout'),
                              style: Theme.of(context).textTheme.titleLarge
                                  ?.copyWith(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .primary,
                                  ),
                            ),
                          ],
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  StudyResultSection(
                    key: const ValueKey('formula-explanation-section'),
                    title: 'What it means',
                    children: [
                      Text(
                        formulaStudyExplanation(model, _axis),
                        style: (phoneLayout
                                ? Theme.of(context).textTheme.bodyMedium
                                : Theme.of(context).textTheme.bodyLarge)
                            ?.copyWith(height: 1.5),
                      ),
                      if (model.variables.length > 1) ...[
                        const SizedBox(height: 6),
                        Text(
                          'The curve varies ${axis.label}; other inputs stay fixed.',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ],
                      const SizedBox(height: 6),
                      Text(
                        'The graph is a sampled approximation.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                  if (_originalPhysics case final original?) ...[
                    const SizedBox(height: 12),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'Original question',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            SelectableText(
                              original.source,
                              key: const ValueKey('original-physics-question'),
                            ),
                            Text(
                              original.request,
                              key: const ValueKey('original-physics-values'),
                            ),
                            const Text(
                              'The live result uses the editable values below. Reset question values to return to these original inputs.',
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Input variables',
                                  style: Theme.of(context).textTheme.titleLarge,
                                ),
                              ),
                              Flexible(
                                child: TextButton(
                                  onPressed: _reset,
                                  child: Text(
                                    _originalPhysics == null
                                        ? 'Reset samples'
                                        : 'Reset question values',
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          Text(
                            _originalPhysics != null
                                ? 'These are editable study values. Reset to the original question at any time.'
                                : widget.initialSnapshot == null
                                ? 'Starting values are samples. Edit them to match your problem.'
                                : 'Restored your saved values. Edit or reset to samples.',
                          ),
                          if (widget.onSave != null)
                            const Text(
                              'Use the bookmark button to save a local snapshot.',
                            ),
                          const SizedBox(height: 12),
                          for (final v in model.variables) ...[
                            Text(
                              '${v.label} (${v.symbol})${v.unit.isEmpty ? '' : ' · ${v.unit}'}',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 6),
                            TextField(
                              key: ValueKey('formula-input-${v.symbol}'),
                              controller: _controllers[v.symbol],
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                    signed: true,
                                  ),
                              decoration: InputDecoration(
                                labelText: '${v.label} value',
                                suffixText: v.unit.isEmpty ? null : v.unit,
                                errorText: _errors[v.symbol],
                              ),
                              onChanged: (text) => _exact(v, text),
                            ),
                            Slider(
                              key: ValueKey('formula-slider-${v.symbol}'),
                              min: v.min,
                              max: v.max,
                              value: _values[v.symbol]!,
                              label: _number(_values[v.symbol]!),
                              onChanged: (value) => _slide(v, value),
                            ),
                            const SizedBox(height: 8),
                          ],
                          TextButton.icon(
                            key: const ValueKey('formula-back-to-graph'),
                            onPressed: () {
                              FocusScope.of(context).unfocus();
                              if (_scrollController.hasClients) {
                                _scrollController.animateTo(
                                  0,
                                  duration: const Duration(milliseconds: 250),
                                  curve: Curves.easeOut,
                                );
                              }
                            },
                            icon: const Icon(Icons.show_chart),
                            label: const Text('View updated graph'),
                          ),
                        ],
                      ),
                    ),
                  ),

                  if (result != null &&
                      model.scene != FormulaScene.generic) ...[
                    const SizedBox(height: 12),
                    Card(
                      margin: EdgeInsets.zero,
                      child: ExpansionTile(
                        title: Text(_sceneTitle(model.scene)),
                        subtitle: const Text('Illustration'),
                        childrenPadding: const EdgeInsets.fromLTRB(
                          14,
                          0,
                          14,
                          14,
                        ),
                        children: [
                          StudyVisualFrame(
                            aspectRatio: 1.65,
                            child: Semantics(
                              label:
                                  '${model.title} diagram with result ${_number(result)} ${model.unit}',
                              child: CustomPaint(
                                painter: _FormulaScenePainter(
                                  model,
                                  _values,
                                  result,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Schematic illustration; labels carry numerical values.',
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  StudyResultSection(
                    key: const ValueKey('formula-tools-section'),
                    title: 'Explore further',
                    children: [
                      Text(
                        'Change the graph range, solve, compare or calculate the slope and area.',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        isExpanded: true,
                        initialValue: _axis,
                        decoration: const InputDecoration(
                          labelText: 'Horizontal-axis variable',
                        ),
                        items: [
                          for (final v in model.variables)
                            DropdownMenuItem(
                              value: v.symbol,
                              child: Text(
                                '${v.label}${v.unit.isEmpty ? '' : ' (${v.unit})'}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: (next) {
                          if (next != null)
                            setState(() {
                              _axis = next;
                              _resetDomain();
                            });
                        },
                      ),
                      Wrap(
                        spacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            'Graph range: ${_number(_domain.start)} to ${_number(_domain.end)}',
                          ),
                          TextButton(
                            onPressed: () => setState(_resetDomain),
                            child: const Text('Reset domain'),
                          ),
                        ],
                      ),
                      RangeSlider(
                        key: const ValueKey('formula-domain'),
                        min: axis.min,
                        max: axis.max,
                        values: _domain,
                        labels: RangeLabels(
                          _number(_domain.start),
                          _number(_domain.end),
                        ),
                        onChanged: (next) {
                          if (next.end - next.start >=
                              (axis.max - axis.min) / 1000)
                            setState(() => _domain = next);
                        },
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        key: const ValueKey('solve-formula-input'),
                        onPressed: _errors.isNotEmpty ? null : _solve,
                        icon: const Icon(Icons.calculate_outlined),
                        label: const Text('Solve for an unknown'),
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        key: const ValueKey('explore-formula-change'),
                        onPressed: _errors.isNotEmpty
                            ? null
                            : () {
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => FormulaChangeScreen(
                                      analyzer: FormulaChangeAnalyzer(
                                        model: model,
                                        axis: _axis,
                                        values: _values,
                                        min: _domain.start,
                                        max: _domain.end,
                                      ),
                                    ),
                                  ),
                                );
                              },
                        icon: const Icon(Icons.trending_up),
                        label: const Text('Explore change and slope'),
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        key: const ValueKey('explore-formula-integral'),
                        onPressed: _errors.isNotEmpty
                            ? null
                            : () {
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => FormulaIntegralScreen(
                                      source:
                                          widget.source ??
                                          widget.initialSnapshot?.source ??
                                          model.equation,
                                      onSave: widget.onSaveExperiment,
                                      relationship: FormulaChangeAnalyzer(
                                        model: model,
                                        axis: _axis,
                                        values: _values,
                                        min: _domain.start,
                                        max: _domain.end,
                                      ),
                                    ),
                                  ),
                                );
                              },
                        icon: const Icon(Icons.area_chart),
                        label: const Text('Explore integral and area'),
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        key: const ValueKey('compare-formula-curves'),
                        onPressed: _errors.isNotEmpty
                            ? null
                            : () {
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => FormulaComparisonScreen(
                                      model: model,
                                      axis: _axis,
                                      values: Map.of(_values),
                                      domainMin: _domain.start,
                                      domainMax: _domain.end,
                                    ),
                                  ),
                                );
                              },
                        icon: const Icon(Icons.show_chart),
                        label: const Text('Compare curves'),
                      ),

                      if (plot != null)
                        ExpansionTile(
                          title: const Text('Computed value table'),
                          subtitle: const Text(
                            'Five evenly spaced domain samples',
                          ),
                          children: [
                            for (var i = 0; i <= 4; i++)
                              _tableRow(
                                axis,
                                _domain.start +
                                    (_domain.end - _domain.start) * i / 4,
                              ),
                          ],
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _tableRow(FormulaVariable axis, double x) {
    final y = model.evaluate({..._values, _axis: x});
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: Row(
        children: [
          Expanded(child: Text('${axis.symbol} = ${_number(x)} ${axis.unit}')),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              y == null
                  ? 'Undefined'
                  : '${model.output} = ${_number(y)} ${model.unit}',
              textAlign: TextAlign.end,
            ),
          ),
        ],
      ),
    );
  }

  String _sceneTitle(FormulaScene scene) => switch (scene) {
    FormulaScene.weight => 'Weight acts downward',
    FormulaScene.force => 'Net force and acceleration',
    FormulaScene.kinetic || FormulaScene.momentum => 'Motion relationship',
    FormulaScene.potential => 'Height above reference',
    FormulaScene.circuit ||
    FormulaScene.power => 'Ideal electrical relationship',
    FormulaScene.density => 'Mass in a volume',
    FormulaScene.speed => 'Distance and elapsed time',
    FormulaScene.elastic => 'Restoring force',
    FormulaScene.pressure => 'Force spread over area',
    FormulaScene.wave => 'Wavelength and frequency',
    FormulaScene.frequency => 'Period and frequency',
    FormulaScene.concentration => 'Solute per solution volume (schematic)',
    FormulaScene.amount => 'Mass, molar mass and amount',
    FormulaScene.generic => 'Mathematical relationship',
  };
}

void _label(
  Canvas c,
  String value,
  Offset at, {
  Color color = AppTheme.muted,
  double font = 12,
}) {
  final p = TextPainter(
    text: TextSpan(
      text: value,
      style: TextStyle(
        color: color,
        fontSize: font,
        fontWeight: FontWeight.w600,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  p.paint(c, at);
  p.dispose();
}

class _FormulaScenePainter extends CustomPainter {
  const _FormulaScenePainter(this.model, this.values, this.result);
  final FormulaModel model;
  final Map<String, double> values;
  final double result;
  @override
  void paint(Canvas canvas, Size s) {
    if (s.isEmpty) return;
    final fill = Paint()..color = const Color(0xFF0B1727);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & s, const Radius.circular(14)),
      fill,
    );
    final line = Paint()
      ..color = AppTheme.accentText
      ..strokeWidth = 2.8
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final block = Paint()..color = const Color(0xFF234760);
    void arrow(Offset a, Offset b) {
      canvas.drawLine(a, b, line);
      final d = b - a;
      if (d.distance < 1) return;
      final u = d / d.distance, n = Offset(-u.dy, u.dx);
      canvas.drawLine(b, b - u * 11 + n * 6, line);
      canvas.drawLine(b, b - u * 11 - n * 6, line);
    }

    final cx = s.width / 2, cy = s.height / 2;
    final label = '${_number(result)} ${model.unit}';
    switch (model.scene) {
      case FormulaScene.weight:
        final box = Rect.fromCenter(
          center: Offset(cx, cy * .66),
          width: 88,
          height: 46,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(box, const Radius.circular(10)),
          block,
        );
        _label(
          canvas,
          '${_number(values['m']!)} kg',
          Offset(box.left + 15, box.top + 15),
          color: AppTheme.onSurface,
        );
        final dy = 16 + (s.height * .30) * (result / (result + 100));
        arrow(
          Offset(cx, box.bottom),
          Offset(cx, math.min(s.height - 15, box.bottom + dy)),
        );
        _label(
          canvas,
          label,
          Offset(cx + 12, box.bottom + 10),
          color: AppTheme.accentText,
        );
      case FormulaScene.force:
      case FormulaScene.elastic:
        final box = Rect.fromCenter(
          center: Offset(cx, cy),
          width: 85,
          height: 48,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(box, const Radius.circular(10)),
          block,
        );
        canvas.drawLine(
          Offset(12, box.bottom + 12),
          Offset(s.width - 12, box.bottom + 12),
          Paint()
            ..color = AppTheme.border
            ..strokeWidth = 2,
        );
        _label(
          canvas,
          model.scene == FormulaScene.force
              ? '${_number(values['m']!)} kg'
              : 'Spring',
          Offset(box.left + 17, box.top + 15),
          color: AppTheme.onSurface,
        );
        final direction = model.scene == FormulaScene.elastic ? -1.0 : 1.0;
        final start = Offset(cx + direction * 43, cy);
        final end = Offset(
          (start.dx +
                  direction * (14 + (s.width * .20) * result / (result + 80)))
              .clamp(10.0, s.width - 10),
          cy,
        );
        arrow(start, end);
        _label(canvas, label, Offset(12, 12), color: AppTheme.accentText);
      case FormulaScene.kinetic:
      case FormulaScene.momentum:
      case FormulaScene.speed:
        final ground = s.height * .74;
        final body = Rect.fromLTWH(cx - 54, ground - 34, 92, 28);
        canvas.drawRRect(
          RRect.fromRectAndRadius(body, const Radius.circular(9)),
          block,
        );
        for (final x in [body.left + 16, body.right - 16]) {
          canvas.drawCircle(
            Offset(x, ground),
            8,
            Paint()..color = AppTheme.muted,
          );
        }
        canvas.drawLine(
          Offset(12, ground + 10),
          Offset(s.width - 12, ground + 10),
          Paint()
            ..color = AppTheme.border
            ..strokeWidth = 2,
        );
        final speed = values['v'] ?? result;
        arrow(
          Offset(cx - 45, ground - 56),
          Offset(
            (cx + 45 + speed * 1.2).clamp(cx + 45, s.width - 14),
            ground - 56,
          ),
        );
        _label(
          canvas,
          'v = ${_number(speed)} m/s',
          Offset(cx - 55, ground - 76),
          color: AppTheme.accentText,
        );
        _label(canvas, label, const Offset(14, 10), color: AppTheme.onSurface);
      case FormulaScene.potential:
        final base = s.height - 22;
        canvas.drawLine(Offset(12, base), Offset(s.width - 12, base), line);
        final height = values['h']!;
        final y = base - 18 - (s.height - 64) * height / 20;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset(cx, y), width: 76, height: 30),
            const Radius.circular(8),
          ),
          block,
        );
        arrow(Offset(cx + 55, base), Offset(cx + 55, y));
        _label(
          canvas,
          'h = ${_number(height)} m',
          Offset(14, 12),
          color: AppTheme.accentText,
        );
        _label(canvas, label, Offset(14, base - 18));
      case FormulaScene.circuit:
      case FormulaScene.power:
        final left = 25.0,
            right = s.width - 25,
            top = s.height * .25,
            bottom = s.height * .69;
        final center = Offset(cx, top);
        canvas.drawPath(
          Path()
            ..moveTo(left, top)
            ..lineTo(right, top)
            ..lineTo(right, bottom)
            ..lineTo(left, bottom)
            ..close(),
          line,
        );
        canvas.drawRect(
          Rect.fromCenter(center: center, width: 64, height: 27),
          block,
        );
        canvas.drawRect(
          Rect.fromCenter(center: center, width: 64, height: 27),
          line,
        );
        arrow(Offset(left + 14, bottom), Offset(cx - 18, bottom));
        _label(
          canvas,
          'I = ${_number(values['I']!)} A',
          Offset(left, bottom + 10),
          color: AppTheme.accentText,
        );
        _label(
          canvas,
          model.scene == FormulaScene.circuit
              ? 'R = ${_number(values['R']!)} Ω'
              : 'V = ${_number(values['V']!)} V',
          Offset(cx - 34, top + 19),
        );
        _label(canvas, label, const Offset(12, 9), color: AppTheme.onSurface);
      case FormulaScene.density:
        final box = Rect.fromLTRB(cx - 55, cy - 45, cx + 55, cy + 45);
        canvas.drawRect(box, line);
        for (var i = 0; i < 12; i++)
          canvas.drawCircle(
            Offset(box.left + 14 + (i % 4) * 25, box.top + 15 + (i ~/ 4) * 28),
            5,
            block..color = AppTheme.accentText,
          );
        _label(
          canvas,
          'V = ${_number(values['V']!)} m³',
          Offset(cx - 44, box.bottom + 9),
        );
        _label(canvas, label, const Offset(12, 9), color: AppTheme.accentText);
      case FormulaScene.pressure:
        final width = 42 + 80 * (values['A']! / 5);
        final contact = Rect.fromCenter(
          center: Offset(cx, cy + 12),
          width: width,
          height: 32,
        );
        canvas.drawRect(contact, block);
        canvas.drawLine(
          Offset(12, contact.bottom + 2),
          Offset(s.width - 12, contact.bottom + 2),
          line,
        );
        if (values['F']! > 0)
          arrow(Offset(cx, 14), Offset(cx, contact.top - 2));
        _label(
          canvas,
          'F = ${_number(values['F']!)} N',
          const Offset(10, 10),
          color: AppTheme.accentText,
        );
        _label(
          canvas,
          'A = ${_number(values['A']!)} m²',
          Offset(cx - 44, contact.bottom + 12),
        );
        _label(
          canvas,
          label,
          Offset(12, s.height - 25),
          color: AppTheme.accentText,
        );
      case FormulaScene.wave:
      case FormulaScene.frequency:
        final graph = Path();
        final left = 14.0, width = s.width - 28;
        // Two cycles for illustration: relative horizontal span represents λ or T.
        for (var i = 0; i <= 120; i++) {
          final x = left + width * i / 120;
          final y = cy + math.sin(4 * math.pi * i / 120) * s.height * .19;
          if (i == 0) {
            graph.moveTo(x, y);
          } else {
            graph.lineTo(x, y);
          }
        }
        canvas.drawPath(graph, line);
        final y = s.height - 28;
        arrow(Offset(left, y), Offset(left + width / 2, y));
        final caption = model.scene == FormulaScene.wave
            ? 'λ = ${_number(values['L']!)} m'
            : 'T = ${_number(values['T']!)} s';
        _label(canvas, caption, Offset(left, y - 18));
        _label(canvas, label, const Offset(12, 10), color: AppTheme.accentText);
      case FormulaScene.concentration:
        final vessel = Rect.fromCenter(
          center: Offset(cx, cy),
          width: 104,
          height: 82,
        );
        canvas.drawRect(vessel, line);
        canvas.drawRect(
          Rect.fromLTRB(
            vessel.left + 2,
            vessel.top + 16,
            vessel.right - 2,
            vessel.bottom - 2,
          ),
          block,
        );
        final dots = (16 * result / (result + 2)).round();
        for (var i = 0; i < dots; i++) {
          canvas.drawCircle(
            Offset(
              vessel.left + 13 + (i % 4) * 25,
              vessel.top + 24 + (i ~/ 4) * 15,
            ),
            3.5,
            Paint()..color = AppTheme.accentText,
          );
        }
        _label(
          canvas,
          'V = ${_number(values['V']!)} L',
          Offset(cx - 39, vessel.bottom + 8),
        );
        _label(canvas, label, const Offset(12, 10), color: AppTheme.accentText);
      case FormulaScene.amount:
        final balance = Rect.fromCenter(
          center: Offset(cx, cy + 12),
          width: 100,
          height: 40,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(balance, const Radius.circular(8)),
          block,
        );
        canvas.drawLine(
          Offset(cx - 63, balance.top - 3),
          Offset(cx + 63, balance.top - 3),
          line,
        );
        _label(
          canvas,
          label,
          Offset(cx - 39, balance.top + 12),
          color: AppTheme.accentText,
        );
        _label(
          canvas,
          'M = ${_number(values['M']!)} g/mol',
          const Offset(12, 10),
        );
      case FormulaScene.generic:
        break;
    }
  }

  @override
  bool shouldRepaint(covariant _FormulaScenePainter old) => true;
}

class FormulaGraphPainter extends CustomPainter {
  const FormulaGraphPainter(
    this.plot,
    this.axis,
    this.output,
    this.unit,
    this.result,
    this.x,
  );
  final FormulaPlot plot;
  final FormulaVariable axis;
  final String output, unit;
  final double? result;
  final double x;
  static Rect plotRect(Size size) =>
      Rect.fromLTRB(54, 18, size.width - 16, size.height - 38);
  @override
  void paint(Canvas c, Size s) {
    final rect = plotRect(s);
    if (rect.width <= 0 || rect.height <= 0) return;
    c.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & s, const Radius.circular(14)),
      Paint()..color = const Color(0xFF0B1727),
    );
    final grid = Paint()
      ..color = AppTheme.border
      ..strokeWidth = .8;
    Offset p(double a, double b) => Offset(
      rect.left + (a - plot.minX) / (plot.maxX - plot.minX) * rect.width,
      rect.bottom - (b - plot.minY) / (plot.maxY - plot.minY) * rect.height,
    );
    for (var i = 0; i <= 4; i++) {
      final x = rect.left + rect.width * i / 4,
          y = rect.top + rect.height * i / 4;
      c.drawLine(Offset(x, rect.top), Offset(x, rect.bottom), grid);
      c.drawLine(Offset(rect.left, y), Offset(rect.right, y), grid);
    }
    if (plot.minY <= 0 && plot.maxY >= 0)
      c.drawLine(
        p(plot.minX, 0),
        p(plot.maxX, 0),
        Paint()..color = AppTheme.muted,
      );
    if (plot.minX <= 0 && plot.maxX >= 0)
      c.drawLine(
        p(0, plot.minY),
        p(0, plot.maxY),
        Paint()..color = AppTheme.muted,
      );
    c.save();
    c.clipRect(rect);
    final pen = Paint()
      ..color = AppTheme.primary
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    for (final segment in plot.segments) {
      if (segment.length < 2) continue;
      final start = p(segment.first.x, segment.first.y),
          path = Path()..moveTo(start.dx, start.dy);
      for (final point in segment.skip(1)) {
        final xy = p(point.x, point.y);
        path.lineTo(xy.dx, xy.dy);
      }
      c.drawPath(path, pen);
    }
    if (result != null &&
        x >= plot.minX &&
        x <= plot.maxX &&
        result! >= plot.minY &&
        result! <= plot.maxY)
      c.drawCircle(p(x, result!), 5, Paint()..color = const Color(0xFFFBBF24));
    c.restore();
    _label(c, _number(plot.minY), Offset(4, rect.bottom - 7), font: 10);
    _label(c, _number(plot.maxY), Offset(4, rect.top - 5), font: 10);
    _label(c, _number(plot.minX), Offset(rect.left, rect.bottom + 5), font: 10);
    _label(
      c,
      _number(plot.maxX),
      Offset(rect.right - 27, rect.bottom + 5),
      font: 10,
    );
    _label(
      c,
      '${axis.symbol}${axis.unit.isEmpty ? '' : ' (${axis.unit})'}',
      Offset(rect.left, rect.bottom + 21),
      font: 10,
    );
    _label(
      c,
      '$output${unit.isEmpty ? '' : ' ($unit)'}',
      const Offset(4, 2),
      font: 10,
    );
  }

  @override
  bool shouldRepaint(covariant FormulaGraphPainter old) => true;
}
