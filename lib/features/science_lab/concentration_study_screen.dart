import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'atomic_weight_reference.dart';
import 'concentration_study.dart';
import 'chemistry_snapshot.dart';
import 'chemistry_save_action.dart';
import 'written_chemistry_problem.dart';
import 'original_chemistry_question.dart';

String _number(double v) {
  if (v == 0) return '0';
  if (v.abs() < .001 || v.abs() >= 1e6) return v.toStringAsExponential(4);
  return double.parse(v.toStringAsPrecision(6))
      .toString()
      .replaceFirst(RegExp(r'\.0$'), '');
}

class ConcentrationStudyScreen extends StatefulWidget {
  const ConcentrationStudyScreen({
    super.key,
    required this.study,
    this.source,
    this.initialSnapshot,
    this.onSave,
  });
  final String? source;
  final ChemistrySnapshot? initialSnapshot;
  final Future<void> Function(ChemistrySnapshot)? onSave;
  final ConcentrationStudy study;
  @override
  State<ConcentrationStudyScreen> createState() =>
      _ConcentrationStudyScreenState();
}

class _ConcentrationStudyScreenState extends State<ConcentrationStudyScreen> {
  late final TextEditingController _amount, _before, _after;
  late AmountUnit _amountUnit;
  late SolutionVolumeUnit _beforeUnit, _afterUnit;
  late final WrittenChemistryProblem? _original;
  int _resetVersion = 0;

  @override
  void initState() {
    super.initState();
    final snapshot = widget.initialSnapshot;
    final written = WrittenChemistryProblem.tryParse(
      widget.source ?? snapshot?.source ?? '',
    );
    _original =
        written != null &&
            written.isConcentration &&
            written.composition.formula == widget.study.composition.formula
        ? written
        : null;
    _amount = TextEditingController(text: snapshot?.amount.toString() ?? '1');
    _before = TextEditingController(
      text: snapshot?.initialVolume.toString() ?? '1',
    );
    _after = TextEditingController(
      text: snapshot?.finalVolume.toString() ?? '2',
    );
    _amountUnit = snapshot?.amountUnit ?? AmountUnit.moles;
    _beforeUnit = snapshot?.initialUnit ?? SolutionVolumeUnit.litres;
    _afterUnit = snapshot?.finalUnit ?? SolutionVolumeUnit.litres;
  }

  void _resetQuestion() {
    final original = _original;
    if (original == null) return;
    setState(() {
      _amount.text = original.amount.toString();
      _before.text = original.initialVolume!.toString();
      _after.text = original.finalVolume!.toString();
      _amountUnit = original.amountUnit;
      _beforeUnit = original.initialUnit!;
      _afterUnit = original.finalUnit!;
      _resetVersion++;
    });
  }

  @override
  void dispose() {
    _amount.dispose();
    _before.dispose();
    _after.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ConcentrationResult? result;
    String? issue;
    ChemistrySnapshot? pin;
    try {
      final a = ConcentrationStudy.parseNumber(_amount.text);
      final b = ConcentrationStudy.parseNumber(_before.text);
      final c = ConcentrationStudy.parseNumber(_after.text);
      if (a == null || b == null || c == null)
        throw const FormatException(
          'Enter three valid finite numeric quantities.',
        );
      result = widget.study.calculate(
        amount: a,
        amountUnit: _amountUnit,
        initialVolume: b,
        initialUnit: _beforeUnit,
        finalVolume: c,
        finalUnit: _afterUnit,
      );
      final source = widget.source ?? widget.initialSnapshot?.source;
      if (source != null && widget.onSave != null) {
        pin = ChemistrySnapshot.dilution(
          source: source,
          amount: a,
          amountUnit: _amountUnit,
          initialVolume: b,
          initialUnit: _beforeUnit,
          finalVolume: c,
          finalUnit: _afterUnit,
        );
      }
    } on FormatException catch (e) {
      issue = e.message;
    }
    final r = result;
    final formula = widget.study.composition;
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Concentration & dilution')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  formula.formula,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                Text(
                  'Estimated molar mass ≈ ${_number(formula.molarMass)} g/mol',
                ),
                const Text(
                  'Theoretical homogeneous solution: solute amount remains constant as total solution volume changes. No solubility, reactions, pH, or experimental procedure is predicted.',
                ),
                if (_original case final original?)
                  OriginalChemistryQuestion(
                    problem: original,
                    onReset: _resetQuestion,
                  ),
                const SizedBox(height: 12),
                Text(
                  _original == null
                      ? 'Editable example values. Changing a unit reinterprets the entered number; it does not convert the field.'
                      : 'Editable question values. A single concentration has equal initial/final volumes. Changing a unit reinterprets the entered number.',
                ),
                _field('Solute amount', 'concentration-amount', _amount),
                KeyedSubtree(
                  key: ValueKey('concentration-amount-reset-$_resetVersion'),
                  child: DropdownButtonFormField<AmountUnit>(
                    key: const ValueKey('concentration-amount-unit'),
                    initialValue: _amountUnit,
                    decoration: const InputDecoration(labelText: 'Amount unit'),
                    items: const [
                      DropdownMenuItem(
                        value: AmountUnit.moles,
                        child: Text('mol'),
                      ),
                      DropdownMenuItem(
                        value: AmountUnit.grams,
                        child: Text('g'),
                      ),
                    ],
                    onChanged: (u) {
                      if (u != null) setState(() => _amountUnit = u);
                    },
                  ),
                ),
                const SizedBox(height: 12),
                _field(
                  'Initial total solution volume',
                  'concentration-before',
                  _before,
                ),
                _volumeUnit(
                  'Initial volume unit',
                  'concentration-before-unit',
                  _beforeUnit,
                  (u) => _beforeUnit = u,
                ),
                const SizedBox(height: 12),
                _field(
                  'Final total solution volume',
                  'concentration-after',
                  _after,
                ),
                _volumeUnit(
                  'Final volume unit',
                  'concentration-after-unit',
                  _afterUnit,
                  (u) => _afterUnit = u,
                ),
                const SizedBox(height: 12),
                if (widget.onSave != null)
                  ChemistrySaveAction(snapshot: pin, onSave: widget.onSave!),
                if (r == null)
                  Text(
                    issue!,
                    key: const ValueKey('concentration-invalid'),
                    style: TextStyle(color: colors.error),
                  )
                else ...[
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Conserved solute',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          Text(
                            'n ≈ ${_number(r.moles)} mol · m ≈ ${_number(r.grams)} g',
                            key: const ValueKey('concentration-solute'),
                          ),
                          Text(
                            'Initial V = ${_number(r.initialLitres)} L · Final V = ${_number(r.finalLitres)} L',
                          ),
                          Text(
                            'Dilution factor: ${_number(r.dilutionFactor)}×',
                            key: const ValueKey('concentration-factor'),
                          ),
                          const Text('c = n / V;  c₁V₁ = c₂V₂'),
                        ],
                      ),
                    ),
                  ),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Molar concentration',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          Text(
                            'Initial ≈ ${_number(r.initialMolarity)} mol/L',
                            key: const ValueKey('concentration-initial'),
                          ),
                          if (r.moles > 0)
                            const LinearProgressIndicator(
                              value: 1,
                              semanticsLabel:
                                  'Initial concentration relative to itself',
                            ),
                          const SizedBox(height: 8),
                          Text(
                            'Final ≈ ${_number(r.finalMolarity)} mol/L',
                            key: const ValueKey('concentration-final'),
                          ),
                          if (r.moles > 0)
                            LinearProgressIndicator(
                              value: (1 / r.dilutionFactor)
                                  .clamp(0, 1)
                                  .toDouble(),
                              semanticsLabel:
                                  'Final concentration relative to initial',
                            ),
                          if (r.moles == 0)
                            const Text(
                              'Both concentrations are zero; relative bars are undefined.',
                            ),
                          const SizedBox(height: 8),
                          Text(
                            'Mass concentration: ${_number(r.initialMassConcentration)} → ${_number(r.finalMassConcentration)} g/L',
                          ),
                        ],
                      ),
                    ),
                  ),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Concentration vs total volume',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          if (r.initialLitres == r.finalLitres)
                            const Text(
                              'The volumes are equal: one point, no dilution interval.',
                            )
                          else ...[
                            Text(
                              'Horizontal domain: ${_number(r.initialLitres)}–${_number(r.finalLitres)} L; vertical scale: 0–${_number(r.initialMolarity == 0 ? 1 : r.initialMolarity)} mol/L.',
                            ),
                            Semantics(
                              label:
                                  'Ideal concentration curve from ${_number(r.initialMolarity)} to ${_number(r.finalMolarity)} mol per litre.',
                              child: SizedBox(
                                height: 200,
                                child: CustomPaint(
                                  key: const ValueKey('concentration-curve'),
                                  painter: _ConcentrationPainter(r, colors),
                                ),
                              ),
                            ),
                            const Text(
                              'Inverse relationship c(V) = n/V; sampled display, not a reaction simulation.',
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Text(atomicWeightEdition),
                const SelectableText(atomicWeightSource),
                const Text(
                  'Formula and reference mass are not proof of a substance dissolving at these values. Notebook input is unchanged. Saving creates a separate study experiment.',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _field(String label, String key, TextEditingController controller) =>
      TextField(
        key: ValueKey(key),
        controller: controller,
        maxLength: 32,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(labelText: label, counterText: ''),
        onChanged: (_) => setState(() {}),
      );

  Widget _volumeUnit(
    String label,
    String key,
    SolutionVolumeUnit value,
    void Function(SolutionVolumeUnit) update,
  ) => KeyedSubtree(
    key: ValueKey('$key-reset-$_resetVersion'),
    child: DropdownButtonFormField<SolutionVolumeUnit>(
      key: ValueKey(key),
      initialValue: value,
      decoration: InputDecoration(labelText: label),
      items: const [
        DropdownMenuItem(value: SolutionVolumeUnit.litres, child: Text('L')),
        DropdownMenuItem(
          value: SolutionVolumeUnit.millilitres,
          child: Text('mL'),
        ),
      ],
      onChanged: (u) {
        if (u != null) setState(() => update(u));
      },
    ),
  );
}

class _ConcentrationPainter extends CustomPainter {
  _ConcentrationPainter(this.r, this.colors);
  final ConcentrationResult r;
  final ColorScheme colors;
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTRB(12, 12, size.width - 12, size.height - 12);
    if (rect.width <= 0 || rect.height <= 0) return;
    final axis = Paint()
      ..color = colors.outline
      ..strokeWidth = 1;
    canvas.drawLine(rect.bottomLeft, rect.bottomRight, axis);
    canvas.drawLine(rect.bottomLeft, rect.topLeft, axis);
    final scale = r.initialMolarity == 0 ? 1.0 : r.initialMolarity;
    Offset point(double t) => Offset(
      rect.left + rect.width * t,
      rect.bottom - rect.height * (r.molarityAtFraction(t) / scale),
    );
    final path = Path()..moveTo(point(0).dx, point(0).dy);
    for (var i = 1; i <= 128; i++) {
      // Sample logarithmically in volume, but keep the horizontal axis
      // linear; this resolves the steep region at large dilution factors.
      final volume = r.initialLitres * math.pow(r.dilutionFactor, i / 128);
      final fraction =
          ((volume - r.initialLitres) / (r.finalLitres - r.initialLitres))
              .clamp(0.0, 1.0)
              .toDouble();
      final p = point(i == 128 ? 1 : fraction);
      path.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = colors.primary
        ..strokeWidth = 2.5
        ..style = PaintingStyle.stroke,
    );
    final dots = Paint()..color = colors.tertiary;
    canvas.drawCircle(point(0), 4, dots);
    canvas.drawCircle(point(1), 4, dots);
  }

  @override
  bool shouldRepaint(covariant _ConcentrationPainter oldDelegate) =>
      oldDelegate.r != r || oldDelegate.colors != colors;
}
