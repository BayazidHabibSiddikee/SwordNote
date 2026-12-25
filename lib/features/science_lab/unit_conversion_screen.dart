import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'unit_conversion.dart';
import 'written_measurement_problem.dart';
import 'original_measurement_question.dart';
import 'experiment_snapshot.dart';
import 'experiment_save_action.dart';

String _n(double value) => value == 0
    ? '0'
    : value.abs() < .001 || value.abs() >= 1e6
    ? value.toStringAsExponential(8)
    : double.parse(value.toStringAsPrecision(10)).toString();

class UnitConversionScreen extends StatefulWidget {
  const UnitConversionScreen({
    super.key,
    required this.initial,
    this.source,
    this.onSave,
  });
  final UnitConversion initial;
  final String? source;
  final Future<void> Function(ExperimentSnapshot)? onSave;
  @override
  State<UnitConversionScreen> createState() => _UnitConversionScreenState();
}

class _UnitConversionScreenState extends State<UnitConversionScreen> {
  late final _value = TextEditingController(
    text: widget.initial.value.toString(),
  );
  late UnitQuantity _quantity = widget.initial.quantity;
  late StudyUnit _from = widget.initial.from, _to = widget.initial.to;
  late final _original = WrittenMeasurementProblem.tryParse(
    widget.source ?? '',
  );
  @override
  void dispose() {
    _value.dispose();
    super.dispose();
  }

  Widget _select<T>({
    required String key,
    required String label,
    required T value,
    required Iterable<T> choices,
    required String Function(T) format,
    required void Function(T) choose,
  }) => InputDecorator(
    decoration: InputDecoration(
      labelText: label,
      border: const OutlineInputBorder(),
    ),
    child: DropdownButtonHideUnderline(
      child: DropdownButton<T>(
        key: ValueKey(key),
        isExpanded: true,
        value: value,
        items: [
          for (final v in choices)
            DropdownMenuItem(value: v, child: Text(format(v))),
        ],
        onChanged: (v) {
          if (v != null) choose(v);
        },
      ),
    ),
  );
  void _changeQuantity(UnitQuantity q) {
    setState(() {
      _quantity = q;
      _from = q.units.first;
      _to = q.units[1];
    });
  }

  void _reset() {
    final initial = _original?.conversion ?? widget.initial;
    setState(() {
      _value.text = initial.value.toString();
      _quantity = initial.quantity;
      _from = initial.from;
      _to = initial.to;
    });
  }

  @override
  Widget build(BuildContext context) {
    UnitConversion? conversion;
    String? error;
    try {
      conversion = UnitConversion(
        value: UnitConversion.parseNumber(_value.text),
        from: _from,
        to: _to,
      );
    } on FormatException catch (e) {
      error = e.message;
    }
    final current = conversion;
    return Scaffold(
      appBar: AppBar(title: const Text('Unit conversion')),
      bottomNavigationBar: widget.source == null || widget.onSave == null
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: ExperimentSaveAction(
                  snapshot: null,
                  capture: current == null
                      ? null
                      : () => ExperimentSnapshot.units(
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
                  'Convert measurements',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const Text(
                  'Choose an explicit quantity group. Only compatible units can be combined; no unknown units or compound expressions are inferred.',
                ),
                if (_original case final original?
                    when original.conversion != null)
                  OriginalMeasurementQuestion(problem: original),
                const SizedBox(height: 16),
                _select<UnitQuantity>(
                  key: 'unit-quantity',
                  label: 'Quantity',
                  value: _quantity,
                  choices: UnitQuantity.values,
                  format: (q) => q.label,
                  choose: _changeQuantity,
                ),
                const SizedBox(height: 12),
                TextField(
                  key: const ValueKey('unit-value'),
                  controller: _value,
                  maxLength: 64,
                  maxLengthEnforcement: MaxLengthEnforcement.none,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                    signed: true,
                  ),
                  decoration: InputDecoration(
                    labelText: 'Input value',
                    errorText: error,
                    errorMaxLines: 4,
                  ),
                  onChanged: (_) => setState(() {}),
                ),
                _select<StudyUnit>(
                  key: 'unit-from',
                  label: 'From',
                  value: _from,
                  choices: _quantity.units,
                  format: (u) => u.symbol,
                  choose: (u) => setState(() => _from = u),
                ),
                const SizedBox(height: 8),
                _select<StudyUnit>(
                  key: 'unit-to',
                  label: 'To',
                  value: _to,
                  choices: _quantity.units,
                  format: (u) => u.symbol,
                  choose: (u) => setState(() => _to = u),
                ),
                const SizedBox(height: 12),
                if (current == null)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(12),
                      child: Text(
                        'No valid conversion.',
                        key: ValueKey('unit-invalid'),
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
                            'Converted result',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          SelectableText(
                            '${_n(current.result)} ${current.to.symbol}',
                            key: const ValueKey('unit-result'),
                            style: Theme.of(context).textTheme.headlineMedium,
                          ),
                          Text(
                            'Canonical value: ${_n(current.canonical)} ${current.quantity.canonicalSymbol}',
                            key: const ValueKey('unit-canonical'),
                          ),
                          const Text('Conversion path (unrounded values)'),
                          SelectableText(
                            'Canonical = (${current.value} + ${current.from.shift}) × ${current.from.scale} = ${current.canonical} ${current.quantity.canonicalSymbol}',
                          ),
                          SelectableText(
                            'Target = ${current.targetExpression} = ${current.result} ${current.to.symbol}',
                          ),
                          const Text(
                            'Displayed result is rounded for readability. Calculations use finite double-precision values.',
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      key: const ValueKey('unit-swap'),
                      onPressed: current != null && current.canSwap
                          ? () {
                              final swapped = current.swapped();
                              setState(() {
                                _from = swapped.from;
                                _to = swapped.to;
                                _value.text = swapped.value.toString();
                              });
                            }
                          : null,
                      icon: const Icon(Icons.swap_horiz),
                      label: const Text('Swap and convert result'),
                    ),
                    OutlinedButton(
                      onPressed: _reset,
                      child: const Text('Reset original'),
                    ),
                  ],
                ),
                if (_quantity == UnitQuantity.absoluteTemperature)
                  const Text(
                    'Absolute temperature uses an offset. 0 K is absolute zero; below-zero kelvin is rejected.',
                  ),
                if (_quantity == UnitQuantity.temperatureDifference)
                  const Text(
                    'Temperature differences use scale only. A change of 1 Δ°C is 1 ΔK, not 274.15 K; 18 Δ°F = 10 Δ°C.',
                  ),
                const SizedBox(height: 12),
                const Text(
                  'This is a bounded educational conversion registry using defined scale factors. It does not validate experimental quantities, infer material properties, or apply a physical law.',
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
}
