import 'package:flutter/material.dart';

import '../../science_lab/formula_engine.dart';
import '../../science_lab/formula_snapshot.dart';
import '../../science_lab/formula_study_explanation.dart';
import '../../science_lab/formula_visualization_screen.dart';
import '../../science_lab/interactive_formula_graph.dart';

/// An ephemeral, reviewed formula alongside the original notebook. Sampling
/// and evaluation are delegated to the same offline engine as the full study.
class SmartVisualCard extends StatefulWidget {
  const SmartVisualCard({
    super.key,
    required this.source,
    required this.model,
    required this.onClose,
    required this.onExplore,
  });

  final String source;
  final FormulaModel model;
  final VoidCallback onClose;
  final ValueChanged<FormulaSnapshot> onExplore;

  @override
  State<SmartVisualCard> createState() => _SmartVisualCardState();
}

class _SmartVisualCardState extends State<SmartVisualCard> {
  late final Map<String, double> _values = widget.model.samples;
  late String _axis = widget.model.variables.first.symbol;
  bool _expanded = true;

  String _number(double value) => value.toStringAsPrecision(6);
  String _label(FormulaVariable v) =>
      '${v.symbol}${v.unit.isEmpty ? '' : ' (${v.unit})'}';

  @override
  Widget build(BuildContext context) {
    final model = widget.model;
    final axis = model.variables.firstWhere((v) => v.symbol == _axis);
    final result = model.evaluate(_values);
    final plot = _expanded ? model.plot(_axis, _values) : null;
    final unit = model.unit.isEmpty ? '' : ' ${model.unit}';
    return Material(
      key: const ValueKey('smart-visual-card'),
      color: Theme.of(context).colorScheme.surfaceContainerHigh,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  _expanded
                      ? 'Smart Visual'
                      : 'Smart Visual · ${model.equation}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              IconButton(
                tooltip: _expanded
                    ? 'Collapse Smart Visual'
                    : 'Expand Smart Visual',
                onPressed: () => setState(() => _expanded = !_expanded),
                icon: Icon(_expanded ? Icons.expand_more : Icons.expand_less),
              ),
              IconButton(
                tooltip: 'Close Smart Visual',
                onPressed: widget.onClose,
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          if (_expanded)
            Flexible(
              child: SingleChildScrollView(
                key: const ValueKey('smart-visual-scroll'),
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (plot != null)
                      InteractiveFormulaGraph(
                        label:
                            'Graph of ${model.output} against ${axis.symbol}, '
                            'from ${_number(plot.minX)} to ${_number(plot.maxX)}',
                        height: 144,
                        paintKey: const ValueKey('smart-visual-graph'),
                        painter: FormulaGraphPainter(
                          plot,
                          axis,
                          model.output,
                          model.unit,
                          result,
                          _values[_axis]!,
                        ),
                        onProbe: (value) =>
                            setState(() => _values[_axis] = value),
                      )
                    else
                      const Text('No finite graph in this range.'),
                    if (plot?.hasGaps == true)
                      const Text(
                        'Undefined or clipped intervals are not joined.',
                      ),
                    const SizedBox(height: 8),
                    Text(
                      model.equation,
                      key: const ValueKey('smart-visual-equation'),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text(
                      result == null
                          ? 'Undefined at these inputs'
                          : '${model.output} = ${_number(result)}$unit',
                      key: const ValueKey('smart-visual-result'),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      formulaStudyExplanation(model, _axis),
                      key: const ValueKey('smart-visual-explanation'),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Tap or drag across the graph to explore the axis value.',
                    ),
                    const Text(
                      'Reviewed equation · sample values, not measurements',
                    ),
                    if (model.variables.length > 1)
                      Wrap(
                        spacing: 6,
                        children: [
                          for (final v in model.variables)
                            ChoiceChip(
                              label: Text('Plot ${_label(v)}'),
                              selected: _axis == v.symbol,
                              onSelected: (_) =>
                                  setState(() => _axis = v.symbol),
                            ),
                        ],
                      ),
                    for (final v in model.variables) ...[
                      Text('${_label(v)} = ${_number(_values[v.symbol]!)}'),
                      Slider(
                        key: ValueKey('smart-visual-input-${v.symbol}'),
                        min: v.min,
                        max: v.max,
                        value: _values[v.symbol]!,
                        semanticFormatterCallback: (value) =>
                            '${_label(v)} = ${_number(value)}',
                        onChanged: (value) =>
                            setState(() => _values[v.symbol] = value),
                      ),
                    ],
                    OutlinedButton.icon(
                      onPressed: plot == null && result == null
                          ? null
                          : () {
                              widget.onExplore(
                                FormulaSnapshot.capture(
                                  source: widget.source,
                                  model: model,
                                  values: _values,
                                  axis: _axis,
                                  domainMin: axis.min,
                                  domainMax: axis.max,
                                ),
                              );
                            },
                      icon: const Icon(Icons.open_in_full),
                      label: const Text('Explore and save'),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
