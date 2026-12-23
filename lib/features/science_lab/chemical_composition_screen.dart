import 'package:flutter/material.dart';
import 'atomic_weight_reference.dart';
import 'chemical_composition.dart';

String _number(double value) {
  if (value == 0) return '0';
  if (value.abs() < .001 || value.abs() >= 1e7)
    return value.toStringAsExponential(4);
  return double.parse(value.toStringAsPrecision(5)).toString();
}

enum _Conversion { gramsToMoles, molesToGrams }

class ChemicalCompositionScreen extends StatefulWidget {
  const ChemicalCompositionScreen({super.key, required this.composition});
  final ChemicalComposition composition;
  @override
  State<ChemicalCompositionScreen> createState() =>
      _ChemicalCompositionScreenState();
}

class _ChemicalCompositionScreenState extends State<ChemicalCompositionScreen> {
  final _quantity = TextEditingController(text: '1');
  _Conversion _conversion = _Conversion.gramsToMoles;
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
    final input = double.tryParse(_quantity.text.trim());
    final result = input == null
        ? null
        : grams
        ? c.gramsToMoles(input)
        : c.molesToGrams(input);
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
                      DropdownButtonFormField<_Conversion>(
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
                      const SizedBox(height: 8),
                      const Text(
                        'Edit the sample quantity. Switching direction keeps the number as a new input, not as a conversion result.',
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
