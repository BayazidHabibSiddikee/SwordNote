import 'package:flutter/material.dart';

import 'formula_snapshot.dart';
import 'saved_study_index.dart';
import 'saved_study_comparison_screen.dart';
import '../canvas/models/study_content.dart';
import 'study_report.dart';
import 'study_report_screen.dart';
import 'formula_visualization_screen.dart';
import 'formula_integral_screen.dart';
import 'formula_solve_screen.dart';
import 'practice_attempt_review_screen.dart';
import 'text_visualization_screen.dart';
import 'vector_snapshot.dart';
import 'vector_study_screen.dart';
import 'vector_span_screen.dart';
import 'matrix_study_screen.dart';
import 'matrix_elimination_screen.dart';
import 'control_state_screen.dart';
import 'transfer_response_screen.dart';
import 'step_performance_screen.dart';
import 'block_algebra_screen.dart';
import 'root_locus_screen.dart';
import 'locus_geometry_screen.dart';
import 'z_transform_screen.dart';
import 'difference_equation_screen.dart';
import 'unit_circle_screen.dart';
import 'rc_sampling_screen.dart';
import 'joint_probability_screen.dart';
import 'ridge_regression_screen.dart';
import 'probability_calibration_screen.dart';
import 'logistic_training_screen.dart';
import 'ranking_curves_screen.dart';
import 'binary_classification_screen.dart';
import 'gradient_descent_screen.dart';
import 'weighted_comparison_screen.dart';
import 'binomial_interval_screen.dart';
import 'sampling_distribution_screen.dart';
import 'routh_stability_screen.dart';
import 'frequency_response_screen.dart';
import 'frequency_response_study.dart';
import 'nyquist_screen.dart';
import 'nyquist_criterion_screen.dart';
import 'resonance_screen.dart';
import 'margin_screen.dart';
import 'chemistry_snapshot.dart';
import 'experiment_snapshot.dart';
import 'spring_oscillator_screen.dart';
import 'rc_charge_study_screen.dart';
import 'ideal_gas_study_screen.dart';
import 'ph_study_screen.dart';
import 'binomial_study_screen.dart';
import 'kinetics_study_screen.dart';
import 'thermal_study_screen.dart';
import 'wave_superposition_screen.dart';
import 'unit_conversion_screen.dart';
import 'measurement_uncertainty_screen.dart';
import 'arithmetic_study_screen.dart';
import 'fraction_study_screen.dart';
import 'geometry_study_screen.dart';
import 'numeracy_study_screen.dart';
import 'category_counts_screen.dart';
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
    this.initialPinId,
    this.saveVector,
    this.saveChemistry,
    this.saveExperiment,
    this.onAddReport,
  });

  final String noteTitle, initialText;
  final String? initialPinId;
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
  late Future<List<SavedStudyEntry>> _entries = _load();
  final _search = TextEditingController();
  late String? _focusedPinId = widget.initialPinId;
  SavedStudySubject? _subject;
  SavedStudySort _sort = SavedStudySort.newest;
  bool _removing = false;

  Future<List<SavedStudyEntry>> _load() async => (await widget.load())
      .map(SavedStudyEntry.fromPin)
      .toList(growable: false);
  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _clearFilters() => setState(() {
    _search.clear();
    _focusedPinId = null;
    _subject = null;
    _sort = SavedStudySort.newest;
  });

  void _reload() {
    // A profile change may dismiss this route and its nested review at
    // once. Its state can remain mounted during the exit transition.
    if (!mounted || ModalRoute.of(context)?.isActive != true) return;
    final next = _load();
    // FutureBuilder will display errors if the route still exists. Attach
    // a handler now so a rejected owner check during a route transition
    // cannot escape before the next build subscribes to the future.
    next.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    setState(() {
      _entries = next;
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
          onSaveSpan: widget.saveExperiment,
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
        builder: (_) => snapshot.isRidgeRegression
            ? RidgeRegressionScreen(
                source: snapshot.source,
                initial: snapshot.ridgeRegression!,
                onSave: widget.saveExperiment,
              )
            : snapshot.isProbabilityCalibration
            ? ProbabilityCalibrationScreen(
                source: snapshot.source,
                initial: snapshot.probabilityCalibration!,
                onSave: widget.saveExperiment,
              )
            : snapshot.isLogisticTraining
            ? LogisticTrainingScreen(
                source: snapshot.source,
                initial: snapshot.logisticTraining!,
                onSave: widget.saveExperiment,
              )
            : snapshot.isRankingCurves
            ? RankingCurvesScreen(
                source: snapshot.source,
                initial: snapshot.rankingCurves!,
                onSave: widget.saveExperiment,
              )
            : snapshot.isBinaryClassification
            ? BinaryClassificationScreen(
                source: snapshot.source,
                initial: snapshot.binaryClassification!,
                onSave: widget.saveExperiment,
              )
            : snapshot.isGradientDescent
            ? GradientDescentScreen(
                source: snapshot.source,
                initial: snapshot.gradientDescent!,
                onSave: widget.saveExperiment,
              )
            : snapshot.isWeightedComparison
            ? WeightedComparisonScreen(
                source: snapshot.source,
                initial: snapshot.weightedComparison!,
                onSave: widget.saveExperiment,
              )
            : snapshot.isBinomialInterval
            ? BinomialIntervalScreen(
                source: snapshot.source,
                initial: snapshot.binomialInterval!,
                onSave: widget.saveExperiment,
              )
            : snapshot.isSamplingDistribution
            ? SamplingDistributionScreen(
                source: snapshot.source,
                initial: snapshot.samplingDistribution!,
                onSave: widget.saveExperiment,
              )
            : snapshot.isJointProbability
            ? JointProbabilityScreen(
                source: snapshot.source,
                initial: snapshot.jointProbability!,
                onSave: widget.saveExperiment,
              )
            : snapshot.isRcSampling
            ? RcSamplingScreen(
                source: snapshot.source,
                initial: snapshot.rcSampling!,
                onSave: widget.saveExperiment,
              )
            : snapshot.isUnitCircle
            ? UnitCircleScreen(
                source: snapshot.source,
                initial: snapshot.unitCircle!,
                onSave: widget.saveExperiment,
              )
            : snapshot.isDifferenceEquation
            ? DifferenceEquationScreen(
                source: snapshot.source,
                initial: snapshot.differenceEquation!,
                onSave: widget.saveExperiment,
              )
            : snapshot.isZTransform
            ? ZTransformScreen(
                source: snapshot.source,
                initial: snapshot.zTransform!,
                onSave: widget.saveExperiment,
              )
            : snapshot.isLocusGeometry
            ? LocusGeometryScreen(
                source: snapshot.source,
                initial: snapshot.locusGeometry!,
                onSave: widget.saveExperiment,
              )
            : snapshot.isRootLocus
            ? RootLocusScreen(
                source: snapshot.source,
                initial: snapshot.rootLocus!,
                onSave: widget.saveExperiment,
              )
            : snapshot.isFrequencyResponse
            ? (FrequencyResponseStudy.isMarginRequest(snapshot.source)
                  ? MarginScreen(
                      source: snapshot.source,
                      initial: snapshot.frequencyResponse!,
                      onSave: widget.saveExperiment,
                    )
                  : FrequencyResponseStudy.isResonanceRequest(snapshot.source)
                  ? ResonanceScreen(
                      source: snapshot.source,
                      initial: snapshot.frequencyResponse!,
                      onSave: widget.saveExperiment,
                    )
                  : FrequencyResponseStudy.isCriterionRequest(snapshot.source)
                  ? NyquistCriterionScreen(
                      source: snapshot.source,
                      initial: snapshot.frequencyResponse!,
                      onSave: widget.saveExperiment,
                    )
                  : FrequencyResponseStudy.isNyquistRequest(snapshot.source)
                  ? NyquistScreen(
                      source: snapshot.source,
                      initial: snapshot.frequencyResponse!,
                      onSave: widget.saveExperiment,
                    )
                  : FrequencyResponseScreen(
                      source: snapshot.source,
                      initial: snapshot.frequencyResponse!,
                      onSave: widget.saveExperiment,
                    ))
            : snapshot.isRouthStability
            ? RouthStabilityScreen(
                source: snapshot.source,
                initial: snapshot.routhStability!,
                onSave: widget.saveExperiment,
              )
            : snapshot.isBlockAlgebra
            ? BlockAlgebraScreen(
                source: snapshot.source,
                initial: snapshot.blockAlgebra!,
                onSave: widget.saveExperiment,
              )
            : snapshot.isStepPerformance
            ? StepPerformanceScreen(
                source: snapshot.source,
                initial: snapshot.stepPerformance!,
                onSave: widget.saveExperiment,
              )
            : snapshot.isTransferResponse
            ? TransferResponseScreen(
                source: snapshot.source,
                initial: snapshot.transferResponse!,
                onSave: widget.saveExperiment,
              )
            : snapshot.isControlState
            ? ControlStateScreen(
                source: snapshot.source,
                initial: snapshot.controlState!,
                onSave: widget.saveExperiment,
              )
            : snapshot.isElimination
            ? MatrixEliminationScreen(
                source: snapshot.source,
                initial: snapshot.elimination!,
                onSave: widget.saveExperiment,
              )
            : snapshot.isMatrix
            ? MatrixStudyScreen(
                source: snapshot.source,
                initial: snapshot.matrix!,
                onSave: widget.saveExperiment,
              )
            : snapshot.isVectorSpan
            ? VectorSpanScreen(
                source: snapshot.source,
                initial: snapshot.vectorSpan!,
                onSave: widget.saveExperiment,
              )
            : snapshot.isCategoryCounts
            ? CategoryCountsScreen(
                initial: snapshot.categoryCounts!,
                source: snapshot.source,
                onSave: widget.saveExperiment,
              )
            : snapshot.isNumeracy
            ? NumeracyStudyScreen(
                initial: snapshot.numeracy!,
                source: snapshot.source,
                onSave: widget.saveExperiment,
              )
            : snapshot.isGeometry
            ? GeometryStudyScreen(
                initial: snapshot.geometry!,
                source: snapshot.source,
                onSave: widget.saveExperiment,
              )
            : snapshot.isFractions
            ? FractionStudyScreen(
                initial: snapshot.fractions!,
                source: snapshot.source,
                onSave: widget.saveExperiment,
              )
            : snapshot.isArithmetic
            ? ArithmeticStudyScreen(
                initial: snapshot.arithmetic!,
                source: snapshot.source,
                onSave: widget.saveExperiment,
              )
            : snapshot.isUncertainty
            ? MeasurementUncertaintyScreen(
                initial: snapshot.uncertainty!,
                source: snapshot.source,
                onSave: widget.saveExperiment,
              )
            : snapshot.isUnits
            ? UnitConversionScreen(
                initial: snapshot.units!,
                source: snapshot.source,
                onSave: widget.saveExperiment,
              )
            : snapshot.isWaves
            ? WaveSuperpositionScreen(
                initial: snapshot.waves!,
                source: snapshot.source,
                initialFraction: snapshot.fraction!,
                initialProbe: snapshot.probe!,
                onSave: widget.saveExperiment,
              )
            : snapshot.isThermal
            ? ThermalStudyScreen(
                initial: snapshot.thermal!,
                source: snapshot.source,
                initialFraction: snapshot.fraction!,
                onSave: widget.saveExperiment,
              )
            : snapshot.isEnzyme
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
            : snapshot.isPractice
            ? PracticeAttemptReviewScreen(
                attempt: snapshot.practice!,
                onSave: widget.saveExperiment,
              )
            : snapshot.isSolve
            ? FormulaSolveScreen(
                model: snapshot.solve!.formula.model,
                axis: snapshot.solve!.formula.axis,
                values: snapshot.solve!.formula.values,
                lower: snapshot.solve!.formula.domainMin,
                upper: snapshot.solve!.formula.domainMax,
                initialStudy: snapshot.solve,
                source: snapshot.source,
                onSave: widget.saveExperiment,
                allowApply: false,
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

  Widget _controls(List<SavedStudyEntry> all, List<SavedStudyEntry> visible) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _search,
          key: const ValueKey('saved-study-search'),
          maxLength: 120,
          decoration: InputDecoration(
            labelText: 'Find saved studies',
            prefixIcon: const Icon(Icons.search),
            counterText: '',
            suffixIcon: _search.text.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Clear search',
                    onPressed: () => setState(_search.clear),
                    icon: const Icon(Icons.clear),
                  ),
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 8),
        DropdownButton<SavedStudySubject?>(
          key: const ValueKey('saved-study-subject'),
          value: _subject,
          isExpanded: true,
          items: [
            const DropdownMenuItem<SavedStudySubject?>(
              value: null,
              child: Text(
                'All subjects',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            for (final s in SavedStudySubject.values)
              DropdownMenuItem<SavedStudySubject?>(
                value: s,
                child: Text(
                  s.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged: (s) => setState(() => _subject = s),
        ),
        DropdownButton<SavedStudySort>(
          key: const ValueKey('saved-study-sort'),
          value: _sort,
          isExpanded: true,
          items: [
            for (final sort in SavedStudySort.values)
              DropdownMenuItem(
                value: sort,
                child: Text(
                  sort.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged: (s) {
            if (s != null) setState(() => _sort = s);
          },
        ),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              '${visible.length} of ${all.length} saved studies',
              key: const ValueKey('saved-study-count'),
            ),
            if (_focusedPinId != null ||
                _search.text.isNotEmpty ||
                _subject != null ||
                _sort != SavedStudySort.newest)
              TextButton(
                onPressed: _clearFilters,
                child: const Text('Clear filters'),
              ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Saved visualizations')),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: FutureBuilder<List<SavedStudyEntry>>(
            future: _entries,
            builder: (context, result) {
              final all =
                  result.connectionState == ConnectionState.done &&
                      !result.hasError
                  ? result.data ?? []
                  : <SavedStudyEntry>[];
              final visible = filterSavedStudies(
                _focusedPinId == null
                    ? all
                    : all.where((e) => e.pin.id == _focusedPinId),
                query: _search.text,
                subject: _subject,
                sort: _sort,
              );
              return ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: 1 + visible.length,
                itemBuilder: (context, index) {
                  if (index > 0) return _pinTile(visible[index - 1]);
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        widget.noteTitle,
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Your saved calculations and experiments stay with this note, on this device. Open a study to explore its exact inputs.',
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
                      else if (all.isEmpty)
                        const Card(
                          child: Padding(
                            padding: EdgeInsets.all(16),
                            child: Text(
                              'No visualizations saved yet. Open a formula, vector, chemistry or experiment study, adjust its values and save it here.',
                            ),
                          ),
                        )
                      else ...[
                        if (all.where((e) => e.available).length >= 2)
                          OutlinedButton.icon(
                            key: const ValueKey('compare-saved-studies'),
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => SavedStudyComparisonScreen(
                                  onAddReport: widget.onAddReport,
                                  entries: all
                                      .where((e) => e.available)
                                      .toList(growable: false),
                                ),
                              ),
                            ),
                            icon: const Icon(Icons.compare_arrows),
                            label: const Text('Compare saved studies'),
                          ),
                        if (_focusedPinId != null)
                          const Text(
                            'Showing the saved visualization selected in study search. Clear filters to see all studies.',
                          ),
                        _controls(all, visible),
                        if (visible.isEmpty)
                          const Card(
                            child: Padding(
                              padding: EdgeInsets.all(16),
                              child: Text(
                                'No saved studies match. Clear filters or change your search.',
                              ),
                            ),
                          ),
                      ],
                    ],
                  );
                },
              );
            },
          ),
        ),
      ),
    ),
  );

  Widget _pinTile(SavedStudyEntry entry) {
    final phoneLayout = MediaQuery.sizeOf(context).shortestSide < 600;
    final tile = Card(
      key: ValueKey('saved-study-${entry.pin.id}'),
      child: ListTile(
        title: Text(
          entry.title,
          maxLines: phoneLayout ? 2 : null,
          overflow: phoneLayout ? TextOverflow.ellipsis : null,
        ),
        subtitle: Text(
          '${entry.subject.label} · ${entry.subtitle}',
          maxLines: phoneLayout ? 2 : 4,
          overflow: TextOverflow.ellipsis,
        ),
        onTap: !entry.available
            ? null
            : () {
                if (entry.experiment != null) {
                  _openExperiment(entry.experiment!);
                } else if (entry.chemistry != null) {
                  _openChemistry(entry.chemistry!);
                } else if (entry.vector != null) {
                  _openVector(entry.vector!);
                } else if (entry.formula != null) {
                  _open(entry.formula!);
                }
              },
        trailing: phoneLayout && widget.onAddReport != null && entry.available
            ? PopupMenuButton<String>(
                tooltip: 'Saved visualization actions',
                onSelected: (action) {
                  if (action == 'report') _createReport(entry);
                  if (action == 'remove') _remove(entry.pin.id);
                },
                itemBuilder: (context) => [
                  const PopupMenuItem(
                    value: 'report',
                    child: Row(
                      children: [
                        Icon(Icons.description_outlined),
                        SizedBox(width: 12),
                        Text('Create study report'),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'remove',
                    enabled: !_removing,
                    child: const Row(
                      children: [
                        Icon(Icons.delete_outline),
                        SizedBox(width: 12),
                        Text('Remove visualization'),
                      ],
                    ),
                  ),
                ],
              )
            : IconButton(
                tooltip: 'Remove saved visualization',
                onPressed: _removing ? null : () => _remove(entry.pin.id),
                icon: const Icon(Icons.delete_outline),
              ),
      ),
    );
    if (widget.onAddReport == null || !entry.available) return tile;
    if (phoneLayout) return tile;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        tile,
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: TextButton.icon(
            key: ValueKey('study-report-${entry.pin.id}'),
            onPressed: () => _createReport(entry),
            icon: const Icon(Icons.description_outlined),
            label: const Text('Create study report'),
          ),
        ),
      ],
    );
  }

  Future<void> _createReport(SavedStudyEntry entry) async {
    final report = StudyReport.fromEntry(entry);
    if (report == null || widget.onAddReport == null) return;
    final added = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => StudyReportScreen(
          report: report,
          onSave: widget.onAddReport!,
        ),
      ),
    );
    if (mounted && added == true)
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Report added to typed study sections.')),
      );
  }
}
