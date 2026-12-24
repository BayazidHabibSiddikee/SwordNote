import 'package:flutter/material.dart';

import 'formula_snapshot.dart';
import '../canvas/models/study_content.dart';
import 'study_report.dart';
import 'study_report_screen.dart';
import 'formula_visualization_screen.dart';
import 'formula_integral_screen.dart';
import 'text_visualization_screen.dart';
import 'vector_snapshot.dart';
import 'vector_study.dart';
import 'vector_study_screen.dart';
import 'chemistry_snapshot.dart';
import 'experiment_snapshot.dart';
import 'spring_oscillator_screen.dart';
import 'rc_charge_study_screen.dart';
import 'ideal_gas_study_screen.dart';
import 'ph_study_screen.dart';
import 'binomial_study_screen.dart';
import 'kinetics_study_screen.dart';
import '../biology/enzyme_study_screen.dart';
import '../biology/diffusion_study_screen.dart';
import '../study/data_analysis/data_study_screen.dart';
import 'chemical_composition_screen.dart';
import 'concentration_study.dart';
import 'concentration_study_screen.dart';

class VisualStudyLibraryScreen extends StatefulWidget {
  const VisualStudyLibraryScreen({
    super.key,
    required this.noteTitle,
    required this.load,
    required this.save,
    required this.remove,
    this.initialText = '',
    this.saveVector,
    this.saveChemistry,
    this.saveExperiment,
    this.onAddReport,
  });

  final String noteTitle, initialText;
  final Future<List<SavedFormulaPin>> Function() load;
  final Future<void> Function(FormulaSnapshot) save;
  final Future<void> Function(VectorSnapshot)? saveVector;
  final Future<void> Function(ChemistrySnapshot)? saveChemistry;
  final Future<void> Function(ExperimentSnapshot)? saveExperiment;
  final Future<void> Function(String) remove;
  final Future<void> Function(StudySection)? onAddReport;

  @override
  State<VisualStudyLibraryScreen> createState() =>
      _VisualStudyLibraryScreenState();
}

class _VisualStudyLibraryScreenState extends State<VisualStudyLibraryScreen> {
  late Future<List<SavedFormulaPin>> _pins = widget.load();
  bool _removing = false;

  void _reload() {
    if (!mounted) return;
    final next = widget.load();
    setState(() {
      _pins = next;
    });
  }

  Future<void> _new() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TextVisualizationScreen(
          initialText: widget.initialText,
          onSaveFormula: widget.save,
          onSaveVector: widget.saveVector,
          onSaveChemistry: widget.saveChemistry,
          onSaveExperiment: widget.saveExperiment,
        ),
      ),
    );
    _reload();
  }

  Future<void> _open(FormulaSnapshot snapshot) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => FormulaVisualizationScreen(
          model: snapshot.model,
          source: snapshot.source,
          initialSnapshot: snapshot,
          onSave: widget.save,
          onSaveExperiment: widget.saveExperiment,
        ),
      ),
    );
    _reload();
  }

  Future<void> _openVector(VectorSnapshot snapshot) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => VectorStudyScreen(
          initial: snapshot.model,
          source: snapshot.source,
          onSave: widget.saveVector,
        ),
      ),
    );
    _reload();
  }

  Future<void> _openChemistry(ChemistrySnapshot snapshot) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => snapshot.isDilution
            ? ConcentrationStudyScreen(
                study: ConcentrationStudy(snapshot.composition),
                initialSnapshot: snapshot,
                onSave: widget.saveChemistry,
              )
            : ChemicalCompositionScreen(
                composition: snapshot.composition,
                initialSnapshot: snapshot,
                onSave: widget.saveChemistry,
              ),
      ),
    );
    _reload();
  }

  Future<void> _openExperiment(ExperimentSnapshot snapshot) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => snapshot.isEnzyme
            ? EnzymeStudyScreen(
                initial: snapshot.enzyme!,
                source: snapshot.source,
                onSave: widget.saveExperiment,
              )
            : snapshot.isKinetics
            ? KineticsStudyScreen(
                initial: snapshot.kinetics!,
                source: snapshot.source,
                initialFraction: snapshot.fraction!,
                onSave: widget.saveExperiment,
              )
            : snapshot.isIntegral
            ? FormulaIntegralScreen(
                relationship: snapshot.integral!.relationship,
                initialStudy: snapshot.integral,
                source: snapshot.source,
                onSave: widget.saveExperiment,
              )
            : snapshot.isBinomial
            ? BinomialStudyScreen(
                initial: snapshot.binomial!,
                source: snapshot.source,
                onSave: widget.saveExperiment,
              )
            : snapshot.isPh
            ? PhStudyScreen(
                initial: snapshot.ph!,
                source: snapshot.source,
                onSave: widget.saveExperiment,
              )
            : snapshot.isGas
            ? IdealGasStudyScreen(
                initial: snapshot.gas!,
                source: snapshot.source,
                initialAxis: snapshot.gasAxis!,
                onSave: widget.saveExperiment,
              )
            : snapshot.isRc
            ? RcChargeStudyScreen(
                initial: snapshot.rc!,
                source: snapshot.source,
                initialFraction: snapshot.fraction!,
                onSave: widget.saveExperiment,
              )
            : snapshot.isSpring
            ? SpringOscillatorScreen(
                initial: snapshot.spring!,
                source: snapshot.source,
                initialPhase: snapshot.phase!,
                onSave: widget.saveExperiment,
              )
            : snapshot.isDiffusion
            ? DiffusionStudyScreen(
                initial: snapshot.diffusion!,
                source: snapshot.source,
                initialStep: snapshot.step!,
                onSave: widget.saveExperiment,
              )
            : DataStudyScreen(
                source: snapshot.source,
                initialSnapshot: snapshot,
                onSave: widget.saveExperiment,
              ),
      ),
    );
    _reload();
  }

  Future<void> _remove(String id) async {
    if (_removing) return;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove saved visualization?'),
        content: const Text('Your original note and ink stay unchanged.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (!mounted || confirm != true) return;
    setState(() => _removing = true);
    try {
      await widget.remove(id);
      _reload();
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Unable to remove visualization. Try again.'),
          ),
        );
    } finally {
      if (mounted) setState(() => _removing = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Saved visualizations')),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: FutureBuilder<List<SavedFormulaPin>>(
            future: _pins,
            builder: (context, result) => ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  widget.noteTitle,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Keep experiments with this note. Saved equations, integral, vector, chemistry, diffusion, spring, RC, ideal gas, pH, probability, kinetics, enzyme and data studies stay on this device. Other science animations can be explored but not saved yet.',
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _new,
                  icon: const Icon(Icons.add),
                  label: const Text('New visualization'),
                ),
                const SizedBox(height: 12),
                if (result.connectionState != ConnectionState.done)
                  const Center(child: CircularProgressIndicator())
                else if (result.hasError)
                  TextButton(
                    onPressed: _reload,
                    child: const Text(
                      'Could not load saved visualizations. Retry',
                    ),
                  )
                else if ((result.data ?? []).isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Text(
                        'No visualizations saved yet. Open a formula, vector, chemistry or experiment study, adjust its values and save it here.',
                      ),
                    ),
                  )
                else
                  for (final pin in result.data!) _pinTile(pin),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  Widget _pinTile(SavedFormulaPin pin) {
    final tile = _visualTile(pin);
    final report = widget.onAddReport == null ? null : StudyReport.fromPin(pin);
    if (report == null) return tile;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        tile,
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: TextButton.icon(
            key: ValueKey('study-report-${pin.id}'),
            onPressed: () async {
              final added = await Navigator.of(context).push<bool>(
                MaterialPageRoute(
                  builder: (_) => StudyReportScreen(
                    report: report,
                    onSave: widget.onAddReport!,
                  ),
                ),
              );
              if (mounted && added == true) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Report added to typed study sections.'),
                  ),
                );
              }
            },
            icon: const Icon(Icons.description_outlined),
            label: const Text('Create study report'),
          ),
        ),
      ],
    );
  }

  Widget _visualTile(SavedFormulaPin pin) {
    final snapshot = pin.snapshot;
    final vector = pin.vectorSnapshot;
    final chemistry = pin.chemistrySnapshot;
    final experiment = pin.experimentSnapshot;
    if (experiment != null) {
      return Card(
        child: ListTile(
          title: Text(
            experiment.isEnzyme
                ? 'Enzyme saturation experiment'
                : experiment.isKinetics
                ? 'Reaction kinetics experiment'
                : experiment.isIntegral
                ? 'Definite integral study'
                : experiment.isBinomial
                ? 'Binomial probability experiment'
                : experiment.isPh
                ? 'pH dilution experiment'
                : experiment.isGas
                ? 'Ideal gas experiment'
                : experiment.isRc
                ? 'RC charging experiment'
                : experiment.isSpring
                ? 'Spring oscillator experiment'
                : experiment.isDiffusion
                ? 'Diffusion experiment'
                : 'Data analysis experiment',
          ),
          subtitle: Text(
            experiment.isEnzyme
                ? 'S = ${experiment.enzyme!.substrate} mM · Km = ${experiment.enzyme!.km} mM\nVmax = ${experiment.enzyme!.vmax} mM/s · range ${experiment.enzyme!.range} mM'
                : experiment.isKinetics
                ? '${experiment.kinetics!.order.label} · A0 = ${experiment.kinetics!.initialConcentration} mol/L\nk = ${experiment.kinetics!.rateConstant} ${experiment.kinetics!.order.rateConstantUnit} · t = ${experiment.kinetics!.atFraction(experiment.fraction!).time} s'
                : experiment.isIntegral
                ? '${experiment.source}\n${experiment.integral!.formula.axis}: ${experiment.integral!.start} to ${experiment.integral!.end} · ${experiment.integral!.rectangles} rectangles'
                : experiment.isBinomial
                ? '${experiment.source}\n n = ${experiment.binomial!.trials} · p = ${experiment.binomial!.probability} · interval ${experiment.binomial!.lower}–${experiment.binomial!.upper}'
                : experiment.isPh
                ? '${experiment.source}\n${experiment.ph!.kind.label} · ${experiment.ph!.concentration} mol/L · factor ${experiment.ph!.dilution}'
                : experiment.isGas
                ? '${experiment.source}\nn = ${experiment.gas!.amount} mol · T = ${experiment.gas!.temperature} K · V = ${experiment.gas!.volume} L'
                : experiment.isRc
                ? '${experiment.source}\nV = ${experiment.rc!.voltage} V · R = ${experiment.rc!.resistance} ohm · C = ${experiment.rc!.capacitanceUf} uF'
                : experiment.isSpring
                ? '${experiment.source}\nm = ${experiment.spring!.mass} kg · k = ${experiment.spring!.stiffness} N/m · A = ${experiment.spring!.amplitude} m'
                : experiment.isDiffusion
                ? '${experiment.source}\nStep ${experiment.step} · exchange ${experiment.diffusion!.exchange * 100}%'
                : '${experiment.xLabel} / ${experiment.yLabel}\n${experiment.source}',
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
          ),
          onTap: () => _openExperiment(experiment),
          trailing: IconButton(
            tooltip: 'Remove saved visualization',
            onPressed: _removing ? null : () => _remove(pin.id),
            icon: const Icon(Icons.delete_outline),
          ),
        ),
      );
    }
    if (chemistry != null) {
      final unit = chemistry.amountUnit == AmountUnit.grams ? 'g' : 'mol';
      return Card(
        child: ListTile(
          title: Text(
            chemistry.isDilution
                ? 'Dilution · ${chemistry.composition.formula}'
                : 'Composition · ${chemistry.composition.formula}',
          ),
          subtitle: Text(
            '${chemistry.source}\nAmount: ${chemistry.amount} $unit',
          ),
          onTap: () => _openChemistry(chemistry),
          trailing: IconButton(
            tooltip: 'Remove saved visualization',
            onPressed: _removing ? null : () => _remove(pin.id),
            icon: const Icon(Icons.delete_outline),
          ),
        ),
      );
    }
    if (vector != null) {
      final v = vector.model;
      return Card(
        child: ListTile(
          title: const Text('Cartesian vector study'),
          subtitle: Text(
            '${vector.source}\nA = (${vectorNumber(v.a.x)}, ${vectorNumber(v.a.y)}) · B = (${vectorNumber(v.b.x)}, ${vectorNumber(v.b.y)})',
          ),
          onTap: () => _openVector(vector),
          trailing: IconButton(
            tooltip: 'Remove saved visualization',
            onPressed: _removing ? null : () => _remove(pin.id),
            icon: const Icon(Icons.delete_outline),
          ),
        ),
      );
    }
    return Card(
      child: ListTile(
        title: Text(
          snapshot?.model.equation ?? 'Unavailable saved visualization',
        ),
        subtitle: Text(
          snapshot == null
              ? 'Unsupported or invalid saved data. You can remove this item.'
              : '${snapshot.model.title}\n${snapshot.values.entries.map((v) => '${v.key} = ${v.value}').join(' · ')}\nGraph: ${snapshot.axis} · ${snapshot.domainMin}–${snapshot.domainMax}',
        ),
        isThreeLine: true,
        onTap: snapshot == null ? null : () => _open(snapshot),
        trailing: IconButton(
          tooltip: 'Remove saved visualization',
          onPressed: _removing ? null : () => _remove(pin.id),
          icon: const Icon(Icons.delete_outline),
        ),
      ),
    );
  }
}
