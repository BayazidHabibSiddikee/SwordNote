import 'package:flutter/material.dart';

import 'atomic_weight_reference.dart';
import 'chemical_composition.dart';
import 'concentration_study.dart';
import 'chemistry_snapshot.dart';
import 'chemistry_save_action.dart';
import 'written_chemistry_problem.dart';
import 'original_chemistry_question.dart';

String _number(double value) {
  if (value == 0) return '0';
  if (value.abs() < .001 || value.abs() >= 1e7)
    return value.toStringAsExponential(4);
  return double.parse(value.toStringAsPrecision(5)).toString();
}

enum _Conversion { gramsToMoles, molesToGrams }

class ChemicalCompositionScreen extends StatefulWidget {
  const ChemicalCompositionScreen({
    super.key,
    required this.composition,
    this.source,
    this.initialSnapshot,
    this.onSave,
  });
  final String? source;
  final ChemistrySnapshot? initialSnapshot;
  final Future<void> Function(ChemistrySnapshot)? onSave;
  final ChemicalComposition composition;
  @override
  State<ChemicalCompositionScreen> createState() =>
      _ChemicalCompositionScreenState();
}

class _ChemicalCompositionScreenState extends State<ChemicalCompositionScreen> {
  late final TextEditingController _quantity;
  late _Conversion _conversion;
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
            !written.isConcentration &&
            written.composition.formula == widget.composition.formula
        ? written
        : null;
    _quantity = TextEditingController(text: snapshot?.amount.toString() ?? '1');
    _conversion = snapshot?.amountUnit == AmountUnit.moles
        ? _Conversion.molesToGrams
        : _Conversion.gramsToMoles;
  }

  void _resetQuestion() {
    final original = _original;
    if (original == null) return;
    setState(() {
      _quantity.text = original.amount.toString();
      _conversion = original.amountUnit == AmountUnit.grams
          ? _Conversion.gramsToMoles
          : _Conversion.molesToGrams;
      _resetVersion++;
    });
  }

  @override
  void dispose() {
    _quantity.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.composition;
    final colors = Theme.of(context).colorScheme;
    final grams = _conversion == _Conversion.gramsToMoles;
    final input = ConcentrationStudy.parseNumber(_quantity.text);
    final converted = input == null
        ? null
        : grams
        ? c.gramsToMoles(input)
        : c.molesToGrams(input);
    final result = input != null && input != 0 && converted == 0
        ? null
        : converted;
    ChemistrySnapshot? pin;
    final source = widget.source ?? widget.initialSnapshot?.source;
    if (source != null &&
        widget.onSave != null &&
        input != null &&
        result != null) {
      try {
        pin = ChemistrySnapshot.composition(
          source: source,
          amount: input,
          amountUnit: grams ? AmountUnit.grams : AmountUnit.moles,
        );
      } on FormatException {
        // Keep the save button disabled if input cannot be represented.
      }
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Chemical composition')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                c.formula,
                key: const ValueKey('composition-formula'),
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              if (_original case final original?)
                OriginalChemistryQuestion(
                  problem: original,
                  onReset: _resetQuestion,
                ),
              const SizedBox(height: 8),
              Text(
                '${c.totalAtoms} atoms per formula unit · ${c.elements.length} element types',
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text('Estimated molar mass'),
                      Text(
                        '≈ ${_number(c.molarMass)} g/mol',
                        key: const ValueKey('composition-molar-mass'),
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Indicative combined reference variation: ± ${_number(c.referenceVariation)} g/mol (sum of count × tabulated uncertainties; not a statistically guaranteed bound).',
                      ),
                      const Text(
                        'Normal isotopic composition assumed. Actual sample composition may differ.',
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Element mass contributions',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 6),
              const Text(
                'Each bar represents its share of formula-unit mass, not atom size or molecular geometry.',
              ),
              for (final e in c.elements)
                Card(
                  key: ValueKey('composition-element-${e.symbol}'),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          '${e.symbol} · ${e.count} atoms',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        Text(
                          '${e.count} × ${_number(e.weight.value)} ≈ ${_number(e.mass)} g/mol',
                        ),
                        const SizedBox(height: 8),
                        Semantics(
                          label:
                              '${e.symbol} mass percentage ${_number(c.percent(e))} percent',
                          child: LinearProgressIndicator(
                            value: (c.percent(e) / 100).clamp(0.0, 1.0),
                            color: colors.primary,
                            backgroundColor: colors.surfaceContainerHighest,
                            minHeight: 10,
                          ),
                        ),
                        Text(
                          '≈ ${_number(c.percent(e))}% by mass',
                          key: ValueKey('composition-percent-${e.symbol}'),
                        ),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 14),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Mass and amount of substance',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 8),
                      KeyedSubtree(
                        key: ValueKey('composition-reset-$_resetVersion'),
                        child: DropdownButtonFormField<_Conversion>(
                          key: const ValueKey('composition-conversion'),
                          initialValue: _conversion,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Conversion direction',
                          ),
                          items: const [
                            DropdownMenuItem(
                              value: _Conversion.gramsToMoles,
                              child: Text('Grams → moles'),
                            ),
                            DropdownMenuItem(
                              value: _Conversion.molesToGrams,
                              child: Text('Moles → grams'),
                            ),
                          ],
                          onChanged: (value) {
                            if (value != null)
                              setState(() => _conversion = value);
                          },
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _original == null
                            ? 'Edit the sample quantity. Switching direction keeps the number as a new input, not as a conversion result.'
                            : 'Edit the question quantity. Switching direction reinterprets the number as a new input.',
                      ),
                      TextField(
                        key: const ValueKey('composition-quantity'),
                        controller: _quantity,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: InputDecoration(
                          labelText: grams ? 'Mass' : 'Amount',
                          suffixText: grams ? 'g' : 'mol',
                          errorText: result == null
                              ? 'Enter a finite quantity from 0 to 1000000'
                              : null,
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                      const SizedBox(height: 12),
                      Text(grams ? 'n = m / M' : 'm = n × M'),
                      Text(
                        result == null
                            ? 'No valid result'
                            : '≈ ${_number(result)} ${grams ? 'mol' : 'g'}',
                        key: const ValueKey('composition-result'),
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ],
                  ),
                ),
              ),
              if (widget.onSave != null)
                ChemistrySaveAction(snapshot: pin, onSave: widget.onSave!),
              const SizedBox(height: 10),
              Text(
                atomicWeightEdition,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SelectableText(atomicWeightSource),
              const Text(
                'Reference values are stored locally. The worksheet does not identify a substance, its structure, or a reaction; it calculates only the supplied formula composition. Your saved study note is unchanged.',
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}
