import 'package:flutter/material.dart';

import 'balance_derivation.dart';
import 'algebra_tutor.dart';
import 'physics_tutor.dart';
import 'algebra_practice_screen.dart';
import 'formula_engine.dart';
import 'formula_solve.dart';
import 'formula_solve_graph.dart';
import 'formula_solve_graph_view.dart';
import 'study_result_section.dart';
import 'formula_snapshot.dart';
import 'solve_snapshot.dart';
import 'written_solve_problem.dart';
import 'experiment_snapshot.dart';
import 'experiment_save_action.dart';
import 'unit_conversion.dart';

typedef FormulaSolveSelection = ({String symbol, double value});

String _fmt(double v) {
  if (v == 0) return '0';
  return double.parse(v.toStringAsPrecision(10)).toString();
}

String _unit(String unit) => unit.isEmpty ? '' : ' $unit';

class FormulaSolveScreen extends StatefulWidget {
  const FormulaSolveScreen({
    super.key,
    required this.model,
    required this.axis,
    required this.values,
    required this.lower,
    required this.upper,
    this.source,
    this.initialStudy,
    this.written,
    this.onSave,
    this.allowApply = true,
  });
  final FormulaModel model;
  final String axis;
  final Map<String, double> values;
  final double lower, upper;
  final String? source;
  final SolveStudySnapshot? initialStudy;
  final WrittenSolveProblem? written;
  final Future<void> Function(ExperimentSnapshot)? onSave;
  final bool allowApply;

  @override
  State<FormulaSolveScreen> createState() => _FormulaSolveScreenState();
}

class _FormulaSolveScreenState extends State<FormulaSolveScreen> {
  late final WrittenSolveProblem? _written =
      widget.written ??
      WrittenSolveProblem.tryParse(widget.initialStudy?.question ?? '');
  late final Map<String, double> _fixed = Map.unmodifiable(widget.values);
  late final PracticeTutor? _physicsTutor = PhysicsTutor.fromProblem(_written);
  bool _fitGraph = false;
  bool _showAlgebra = false;
  late String _axis = widget.initialStudy?.unknown ?? widget.axis;
  late final _target = TextEditingController(
    text:
        widget.initialStudy?.target.toString() ??
        _written?.target.toString() ??
        widget.model.evaluate(_fixed)?.toString() ??
        '',
  );
  late final _lower = TextEditingController(
    text: (widget.initialStudy?.lower ?? widget.lower).toString(),
  );
  late final _upper = TextEditingController(
    text: (widget.initialStudy?.upper ?? widget.upper).toString(),
  );

  FormulaVariable get _unknown =>
      widget.model.variables.firstWhere((v) => v.symbol == _axis);

  @override
  void dispose() {
    _target.dispose();
    _lower.dispose();
    _upper.dispose();
    super.dispose();
  }

  void _choose(String symbol) => setState(() {
    _axis = symbol;
    _fitGraph = false;
    _lower.text = _unknown.min.toString();
    _upper.text = _unknown.max.toString();
  });

  Widget _field(
    String key,
    TextEditingController controller,
    String label, {
    bool readOnly = false,
  }) => TextField(
    key: ValueKey(key),
    controller: controller,
    readOnly: readOnly,
    keyboardType: const TextInputType.numberWithOptions(
      decimal: true,
      signed: true,
    ),
    decoration: InputDecoration(
      labelText: label,
      border: const OutlineInputBorder(),
    ),
    onChanged: (_) => setState(() => _fitGraph = false),
  );

  ExperimentSnapshot _capture() => ExperimentSnapshot.solve(
    study: SolveStudySnapshot.capture(
      formula:
          widget.initialStudy?.formula ??
          FormulaSnapshot.capture(
            source: widget.source ?? widget.model.equation,
            model: widget.model,
            values: _fixed,
            axis: widget.axis,
            domainMin: widget.lower,
            domainMax: widget.upper,
          ),
      unknown: _axis,
      question: _written?.source,
      target: UnitConversion.parseNumber(_target.text),
      lower: UnitConversion.parseNumber(_lower.text),
      upper: UnitConversion.parseNumber(_upper.text),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final m = widget.model, v = _unknown;
    FormulaSolveResult solved;
    FormulaSolveGraph? graph;
    try {
      graph = FormulaSolveGraph.evaluate(
        model: m,
        axis: _axis,
        values: _fixed,
        target: UnitConversion.parseNumber(_target.text),
        lower: UnitConversion.parseNumber(_lower.text),
        upper: UnitConversion.parseNumber(_upper.text),
        fit: _fitGraph,
      );
      solved = graph.result;
    } on FormatException catch (e) {
      solved = FormulaSolveResult(FormulaSolveStatus.invalid, e.message);
    }
    final physicsTutor = _physicsTutor;
    final derivation = graph == null
        ? null
        : BalanceDerivation.tryBuild(
            problem: _written,
            result: solved,
            lower: graph.lower,
            upper: graph.upper,
          );
    final summary = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StudyResultSection(
          key: const ValueKey('solve-equation-section'),
          title: 'Equation',
          children: [
            SelectableText(
              m.equation,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            if (_written case final question?) ...[
              const SizedBox(height: 8),
              SelectableText(
                question.source,
                key: const ValueKey('solve-original-question'),
              ),
            ],
          ],
        ),
        const SizedBox(height: 10),
        StudyResultSection(
          key: const ValueKey('solve-explanation-section'),
          title: 'What it means',
          children: [
            Text(
              _written?.isBalance == true
                  ? 'Solutions occur where the two sides agree.'
                  : 'Solutions occur where the curve meets the required output.',
            ),
            const SizedBox(height: 6),
            Text(solved.message, key: const ValueKey('solve-status')),
            for (final (i, root) in solved.solutions.indexed) ...[
              const SizedBox(height: 12),
              SelectableText(
                '${v.symbol} ≈ ${_fmt(root.value)}${_unit(v.unit)}',
                key: ValueKey('solve-root-$i'),
              ),
              Text('Check: ${m.output} ≈ ${_fmt(root.output)}${_unit(m.unit)}'),
              if (_fmt(root.value) != root.value.toString())
                Text('Numeric value: ${root.value}'),
              if (widget.allowApply)
                OutlinedButton(
                  key: ValueKey('solve-use-$i'),
                  onPressed: () => Navigator.pop(context, (
                    symbol: v.symbol,
                    value: root.value,
                  )),
                  child: const Text('Use this value in formula'),
                ),
            ],
            if (solved.coefficients case final c?)
              ExpansionTile(
                key: const ValueKey('solve-coefficient-details'),
                title: const Text('Calculation details'),
                children: [
                  Text(
                    solved.balanceDenominator != null &&
                            solved.balanceDenominator! > 1
                        ? 'Exact integer coefficients after multiplying the difference by ${solved.balanceDenominator}:'
                        : _written?.isBalance == true
                        ? 'Polynomial coefficients of left side minus right side:'
                        : 'Equation coefficients after moving target to the left (a quadratic or cross-multiplied quotient):',
                  ),
                  Text(
                    'c₀ = ${_fmt(c[0])} · c₁ = ${_fmt(c[1])} · c₂ = ${_fmt(c[2])}',
                    key: const ValueKey('solve-coefficients'),
                  ),
                  const Text(
                    'c₂x² + c₁x + c₀ = 0, where x stands for the selected unknown. Each candidate is checked in the original formula.',
                  ),
                ],
              ),
          ],
        ),
      ],
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Solve for an unknown')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (graph != null &&
                      solved.status != FormulaSolveStatus.invalid)
                    FormulaSolveGraphView(
                      graph: graph,
                      model: m,
                      values: _fixed,
                      variable: v,
                      output: m.output,
                      unit: m.unit,
                      onToggleFit: () => setState(() => _fitGraph = !_fitGraph),
                      balance: _written?.isBalance == true ? _written : null,
                      studySummary: summary,
                    )
                  else
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const StudyResultSection(
                          key: ValueKey('solve-graph-section'),
                          title: 'Graph intersections',
                          children: [
                            Text(
                              'Graph unavailable until the inputs are valid.',
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        summary,
                      ],
                    ),
                  if (_written case final question?) ...[
                    Text(
                      question.isBalance
                          ? 'Subtract the right side from the left. The equation is balanced when that difference is zero. Only the interval may be edited; the original equation stays unchanged.'
                          : 'Original question stays unchanged. The target and interval below may be edited for further investigation.',
                    ),
                    TextButton(
                      key: const ValueKey('solve-reset-question'),
                      onPressed: () => setState(() {
                        _fitGraph = false;
                        _target.text = question.target.toString();
                        _lower.text = question.lower.toString();
                        _upper.text = question.upper.toString();
                      }),
                      child: const Text('Reset to written question'),
                    ),
                  ],
                  const SizedBox(height: 8),
                  const Text(
                    'Choose one unknown and give the required output. Other inputs stay fixed at the values from your formula. This bounded solver supports linear/quadratic equations and a single quotient of them; it is not a general symbolic solver.',
                  ),
                  const SizedBox(height: 12),
                  InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Unknown input',
                      border: OutlineInputBorder(),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        key: const ValueKey('solve-unknown'),
                        isExpanded: true,
                        value: _axis,
                        items: [
                          for (final x in m.variables)
                            DropdownMenuItem(
                              value: x.symbol,
                              child: Text(
                                '${x.symbol} · ${x.label}${_unit(x.unit)}',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: _written != null
                            ? null
                            : (s) {
                                if (s != null) _choose(s);
                              },
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  _field(
                    'solve-target',
                    _target,
                    _written?.isBalance == true
                        ? 'Required difference (left − right)'
                        : 'Required ${m.output}${_unit(m.unit)}',
                    readOnly: _written?.isBalance == true,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Search interval for ${v.symbol}${_unit(v.unit)} (model: ${_fmt(v.min)} to ${_fmt(v.max)})',
                  ),
                  const SizedBox(height: 8),
                  _field('solve-lower', _lower, 'Lower bound'),
                  const SizedBox(height: 8),
                  _field('solve-upper', _upper, 'Upper bound'),
                  const SizedBox(height: 12),
                  const Text('Other inputs (fixed)'),
                  for (final x in m.variables.where((x) => x.symbol != _axis))
                    Text(
                      '${x.symbol} = ${_fmt(_fixed[x.symbol]!)}${_unit(x.unit)}',
                    ),
                  if (m.variables.length == 1) const Text('No other inputs.'),
                  const SizedBox(height: 12),
                  if (derivation != null || physicsTutor != null) ...[
                    OutlinedButton.icon(
                      key: const ValueKey('solve-open-practice'),
                      icon: const Icon(Icons.school_outlined),
                      label: const Text(
                        'Practice the original question with hints',
                      ),
                      onPressed: () {
                        final tutor =
                            physicsTutor ?? AlgebraTutor.fromProblem(_written);
                        if (tutor == null) return;
                        Navigator.push<void>(
                          context,
                          MaterialPageRoute(
                            builder: (_) => AlgebraPracticeScreen(
                              tutor: tutor,
                              onSave: widget.onSave,
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                  if (derivation != null)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            OutlinedButton.icon(
                              key: const ValueKey('solve-algebra-steps'),
                              icon: Icon(
                                _showAlgebra
                                    ? Icons.expand_less
                                    : Icons.expand_more,
                              ),
                              label: Text(
                                _showAlgebra
                                    ? 'Hide algebraic steps'
                                    : 'Show algebraic steps',
                              ),
                              onPressed: () =>
                                  setState(() => _showAlgebra = !_showAlgebra),
                            ),
                            const Text(
                              'Exact transformations, then interval verification',
                            ),
                            if (_showAlgebra)
                              for (final (i, step) in derivation.steps.indexed)
                                Padding(
                                  padding: const EdgeInsets.only(top: 12),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      Text(
                                        '${i + 1}. ${step.title}',
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleMedium,
                                      ),
                                      SelectableText(
                                        step.expression,
                                        key: ValueKey(
                                          'solve-algebra-expression-$i',
                                        ),
                                      ),
                                      Text(step.explanation),
                                    ],
                                  ),
                                ),
                          ],
                        ),
                      ),
                    ),
                  if (widget.onSave != null) ...[
                    ExperimentSaveAction(
                      snapshot: null,
                      capture: SolveStudySnapshot.canSave(solved.status)
                          ? _capture
                          : null,
                      onSave: widget.onSave!,
                    ),
                    if (!SolveStudySnapshot.canSave(solved.status))
                      const Text(
                        'Resolve the equation and interval before saving.',
                      ),
                  ],
                  Text(
                    widget.allowApply
                        ? 'Approximate real numeric solutions within the chosen interval; no change is made until you choose a value.'
                        : 'Reopened study. Editing or saving a copy does not apply any root to the original formula.',
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
