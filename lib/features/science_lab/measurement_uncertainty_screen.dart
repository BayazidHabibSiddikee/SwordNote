import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'measurement_uncertainty.dart';
import 'written_measurement_problem.dart';
import 'original_measurement_question.dart';
import 'unit_conversion.dart';
import 'experiment_snapshot.dart';
import 'experiment_save_action.dart';

String _n(double? v) => v == null
    ? 'Unavailable'
    : v == 0
    ? '0'
    : v.abs() < .001 || v.abs() >= 1e6
    ? v.toStringAsExponential(6)
    : double.parse(v.toStringAsPrecision(8)).toString();

class MeasurementUncertaintyScreen extends StatefulWidget {
  const MeasurementUncertaintyScreen({
    super.key,
    required this.initial,
    this.source,
    this.onSave,
  });
  final MeasurementUncertainty initial;
  final String? source;
  final Future<void> Function(ExperimentSnapshot)? onSave;
  @override
  State<MeasurementUncertaintyScreen> createState() =>
      _MeasurementUncertaintyScreenState();
}

class _MeasurementUncertaintyScreenState
    extends State<MeasurementUncertaintyScreen> {
  late final _a = TextEditingController(text: widget.initial.a.toString());
  late final _ua = TextEditingController(text: widget.initial.ua.toString());
  late final _b = TextEditingController(text: widget.initial.b.toString());
  late final _ub = TextEditingController(text: widget.initial.ub.toString());
  late final _rho = TextEditingController(text: widget.initial.rho.toString());
  late UncertaintyOperation _operation = widget.initial.operation;
  late StudyUnit _unitA = widget.initial.unitA, _unitB = widget.initial.unitB;
  late final _original = WrittenMeasurementProblem.tryParse(
    widget.source ?? '',
  );
  @override
  void dispose() {
    _a.dispose();
    _ua.dispose();
    _b.dispose();
    _ub.dispose();
    _rho.dispose();
    super.dispose();
  }

  Widget _field(
    TextEditingController c,
    String key,
    String label,
    String unit,
  ) => TextField(
    controller: c,
    key: ValueKey('uncertainty-$key'),
    keyboardType: const TextInputType.numberWithOptions(
      decimal: true,
      signed: true,
    ),
    decoration: InputDecoration(labelText: label, suffixText: unit),
    onChanged: (_) => setState(() {}),
  );
  Widget _select<T>(
    String key,
    String label,
    T value,
    Iterable<T> values,
    String Function(T) format,
    void Function(T) choose,
  ) => InputDecorator(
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
          for (final v in values)
            DropdownMenuItem(
              value: v,
              child: Text(format(v), overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: (v) {
          if (v != null) choose(v);
        },
      ),
    ),
  );
  void _reset() {
    final s = _original?.uncertainty ?? widget.initial;
    setState(() {
      _a.text = s.a.toString();
      _ua.text = s.ua.toString();
      _b.text = s.b.toString();
      _ub.text = s.ub.toString();
      _rho.text = s.rho.toString();
      _operation = s.operation;
      _unitA = s.unitA;
      _unitB = s.unitB;
    });
  }

  Widget _bar(String label, double value, double limit, Color color) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text('$label: ${_n(value)}'),
      LinearProgressIndicator(
        value: limit == 0 ? 0 : value.abs() / limit,
        color: color,
        semanticsLabel: label,
      ),
      const SizedBox(height: 8),
    ],
  );
  @override
  Widget build(BuildContext context) {
    MeasurementUncertainty? current;
    String? issue;
    try {
      current = MeasurementUncertainty(
        operation: _operation,
        a: MeasurementUncertainty.parseNumber(_a.text),
        ua: MeasurementUncertainty.parseNumber(_ua.text),
        unitA: _unitA,
        b: MeasurementUncertainty.parseNumber(_b.text),
        ub: MeasurementUncertainty.parseNumber(_ub.text),
        unitB: _unitB,
        rho: MeasurementUncertainty.parseNumber(_rho.text),
      );
    } on FormatException catch (e) {
      issue = e.message;
    }
    final s = current, colors = Theme.of(context).colorScheme;
    final units = StudyUnit.values.where(
      (u) => u.quantity != UnitQuantity.absoluteTemperature,
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Measurement uncertainty')),
      bottomNavigationBar: widget.source == null || widget.onSave == null
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: ExperimentSaveAction(
                  snapshot: null,
                  capture: s == null
                      ? null
                      : () => ExperimentSnapshot.uncertainty(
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
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  'Propagate standard uncertainty',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                if (_original case final original?
                    when original.uncertainty != null)
                  OriginalMeasurementQuestion(problem: original),
                const Text(
                  'Supply both measured values and their standard uncertainties. Choose ρ=0 only when treating them as uncorrelated. The output is a first-order standard uncertainty, not a confidence interval.',
                ),
                const SizedBox(height: 12),
                _select<UncertaintyOperation>(
                  'uncertainty-operation',
                  'Operation',
                  _operation,
                  UncertaintyOperation.values,
                  (v) => '${v.label} (${v.expression})',
                  (v) => setState(() => _operation = v),
                ),
                const SizedBox(height: 12),
                _select<StudyUnit>(
                  'uncertainty-unit-a',
                  'Unit A',
                  _unitA,
                  units,
                  (v) => '${v.symbol} · ${v.quantity.label}',
                  (v) => setState(() => _unitA = v),
                ),
                _field(_a, 'a', 'Measured a', _unitA.symbol),
                const SizedBox(height: 8),
                _field(_ua, 'ua', 'Standard uncertainty u(a)', _unitA.symbol),
                const SizedBox(height: 12),
                _select<StudyUnit>(
                  'uncertainty-unit-b',
                  'Unit B',
                  _unitB,
                  units,
                  (v) => '${v.symbol} · ${v.quantity.label}',
                  (v) => setState(() => _unitB = v),
                ),
                _field(_b, 'b', 'Measured b', _unitB.symbol),
                const SizedBox(height: 8),
                _field(_ub, 'ub', 'Standard uncertainty u(b)', _unitB.symbol),
                const SizedBox(height: 8),
                _field(_rho, 'rho', 'Correlation ρ (−1 to 1)', ''),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final r in [-1, 0, 1])
                      OutlinedButton(
                        key: ValueKey('uncertainty-rho-$r'),
                        onPressed: () =>
                            setState(() => _rho.text = r.toString()),
                        child: Text('ρ = $r'),
                      ),
                    TextButton(
                      onPressed: _reset,
                      child: const Text('Reset original'),
                    ),
                  ],
                ),
                const Text(
                  'Use compatible quantity groups for addition/subtraction. Products and quotients show explicit canonical-unit expressions. Absolute temperatures are excluded; use Δ units for actual temperature differences.',
                ),
                if (_operation.nonlinear)
                  const Text(
                    'This worksheet restricts each relative input uncertainty to at most 20% for products and quotients. This is a teaching guard, not a guarantee of accuracy.',
                  ),
                const SizedBox(height: 12),
                if (s == null)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(
                        issue ?? 'No valid result.',
                        key: const ValueKey('uncertainty-invalid'),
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
                          Text(
                            'Result ± standard uncertainty',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          SelectableText(
                            '${_n(s.result)} ± ${_n(s.combinedUncertainty)} ${s.resultUnit}',
                            key: const ValueKey('uncertainty-result'),
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                          Text(
                            'Relative standard uncertainty: ${s.relativePercent == null ? 'Unavailable (zero result)' : '${_n(s.relativePercent)}%'}',
                            key: const ValueKey('uncertainty-relative'),
                          ),
                          Text(
                            'Canonical a: ${_n(s.canonicalA)} ± ${_n(s.canonicalUa)} ${s.unitA.quantity.canonicalSymbol}',
                          ),
                          Text(
                            'Canonical b: ${_n(s.canonicalB)} ± ${_n(s.canonicalUb)} ${s.unitB.quantity.canonicalSymbol}',
                          ),
                          Text(
                            'Sensitivity ∂f/∂a = ${_n(s.sensitivityA)}; ∂f/∂b = ${_n(s.sensitivityB)} (in canonical units)',
                          ),
                          const Text(
                            'u(f)² = cₐ² + cᵦ² + 2ρcₐcᵦ, with c equal to sensitivity × standard uncertainty.',
                          ),
                          Text(
                            'Variance terms: a = ${_n(s.varianceA)}; b = ${_n(s.varianceB)}; covariance = ${_n(s.covarianceTerm)}',
                          ),
                          const Text(
                            'The cross term can be negative. Zero combined value from first-order cancellation is not proof of perfect measurement.',
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Sensitivity-weighted input terms',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  _bar(
                    'cₐ (${s.resultUnit})',
                    s.contributionA,
                    math.max(s.contributionA.abs(), s.contributionB.abs()),
                    colors.primary,
                  ),
                  _bar(
                    'cᵦ (${s.resultUnit})',
                    s.contributionB,
                    math.max(s.contributionA.abs(), s.contributionB.abs()),
                    colors.tertiary,
                  ),
                  const Text(
                    'Bars show absolute magnitudes on a shared scale, not percentages of the combined variance.',
                  ),
                ],
                const SizedBox(height: 12),
                const Text(
                  'Assumptions: supplied standard uncertainties and correlation only; local linear approximation, no measurement-quality inference, distribution or coverage guarantee. Values displayed rounded; calculations retain double precision.',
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
