import 'package:flutter/material.dart';

import 'experiment_save_action.dart';
import 'experiment_snapshot.dart';
import 'frequency_crossover_study.dart';
import 'frequency_response_study.dart';
import 'frequency_response_screen.dart';
import 'nyquist_criterion_screen.dart';

String _n(double? v, {int precision = 7}) {
  if (v == null) return 'withheld';
  if (!v.isFinite || v == 0 && precision == 12)
    return 'outside numeric display';
  return v == 0 ? '0' : v.toStringAsPrecision(precision);
}

class MarginScreen extends StatefulWidget {
  const MarginScreen({
    super.key,
    required this.source,
    required this.initial,
    this.onSave,
  });
  final String source;
  final FrequencyResponseStudy initial;
  final Future<void> Function(ExperimentSnapshot)? onSave;
  @override
  State<MarginScreen> createState() => _MarginState();
}

class _MarginState extends State<MarginScreen> {
  late final _input = TextEditingController(
    text: widget.initial.request.replaceFirst('Bode:', 'Margins:'),
  );
  FrequencyResponseStudy? _study;
  MarginAnalysis? _analysis;
  ExperimentSnapshot? _snapshot;
  String? _error;
  bool _dirty = false;
  @override
  void initState() {
    super.initState();
    _calculate();
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _invalidate() {
    _study = null;
    _analysis = null;
    _snapshot = null;
    _error = null;
    _dirty = true;
  }

  void _calculate() {
    _invalidate();
    _dirty = false;
    try {
      final s = FrequencyResponseStudy.parse(_input.text),
          a = MarginAnalysis.compute(s);
      s.samples;
      _study = s;
      _analysis = a;
      if (widget.onSave != null)
        _snapshot = ExperimentSnapshot.frequencyResponse(
          source: widget.source,
          study: s,
        );
    } on FormatException catch (e) {
      _study = null;
      _error = e.message;
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = _study,
        a = _analysis,
        c = Theme.of(context).colorScheme,
        title = Theme.of(context).textTheme.titleMedium;
    return Scaffold(
      appBar: AppBar(title: const Text('Gain and phase margins')),
      bottomNavigationBar: widget.onSave == null
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
                child: ExperimentSaveAction(
                  snapshot: _snapshot,
                  onSave: widget.onSave!,
                ),
              ),
            ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Frequency margin mathematics',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const Text(
            'Abstract unity negative-feedback loop L(s), proper real rational coefficients. Exact global positive-frequency root isolation identifies crossover candidates. A single margin is reported only under the conservative classroom conditions below.',
          ),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('margin-input'),
            controller: _input,
            minLines: 3,
            maxLines: 6,
            decoration: const InputDecoration(
              labelText: 'Margins request',
              border: OutlineInputBorder(),
            ),
            onChanged: (_) => setState(_invalidate),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            key: const ValueKey('margin-calculate'),
            onPressed: () {
              FocusScope.of(context).unfocus();
              setState(_calculate);
            },
            icon: const Icon(Icons.calculate_outlined),
            label: const Text('Calculate margin candidates'),
          ),
          if (_dirty) const Text('Inputs changed. Recalculate before saving.'),
          if (_error != null) Text(_error!, style: TextStyle(color: c.error)),
          if (s != null && a != null) ...[
            const SizedBox(height: 12),
            SelectableText(
              'Reduced L(s) = (${s.reducedNumerator.text}) / (${s.reducedDenominator.text})',
            ),
            if (s.canceled)
              const Text(
                'Original common factors were canceled; only the reduced external interpretation is used.',
              ),
            Text('Conventional classroom summary', style: title),
            SelectableText(
              'Gain margin: ${a.conventionalGainAvailable ? "≈ ${_n(a.conventionalGainDb)} dB (factor ${_n(a.gain.single.factor)})" : "withheld"}',
              key: const ValueKey('margin-gain-summary'),
            ),
            SelectableText(
              'Phase margin: ${a.conventionalPhaseAvailable ? "≈ ${_n(a.conventionalPhaseDegrees)}°" : "withheld"}',
              key: const ValueKey('margin-phase-summary'),
            ),
            Text(
              a.summaryIssue ?? 'Strictly proper, positive-DC phase anchor and strictly stable reduced rational baseline. Multiple, absent, tangent, or degenerate crossover candidates are not collapsed into one margin.',
              key: const ValueKey('margin-condition'),
            ),
            const Text(
              'For this classroom summary, require a single simple crossing of the relevant kind with the expected direction and a compatible continuous phase branch. Withheld does not mean zero or infinity.',
            ),
            const SizedBox(height: 10),
            Text('Endpoint and contour checks', style: title),
            Text(
              'DC unity: ${a.dcUnity}; DC negative real: ${a.dcNegative}. Limit unity: ${a.infinityUnity}; limit negative real: ${a.infinityNegative}.',
            ),
            Text(
              a.criterion.contourIssue ?? 'The reduced ordinary Nyquist contour has no axis-pole/critical-point obstruction. This is a separate algebraic check.',
            ),
            Text(
              a.phaseAnchor
                  ? 'Exact phase branch anchor: φ(0)=0°, no reduced frequency-axis zeros or poles.'
                  : 'Continuous DC-anchored phase unavailable. Principal angles alone do not determine phase margin.',
              key: const ValueKey('margin-phase-anchor'),
            ),
            const SizedBox(height: 12),
            Text('Gain-margin candidates', style: title),
            Text(
              a.realContinuum
                  ? 'Real-axis continuum or zero transfer: no isolated phase-crossover interpretation.'
                  : '${a.gain.length} global positive negative-real root(s), ${a.gain.where((p) => p.inView).length} in the displayed range.',
              key: const ValueKey('margin-gain-count'),
            ),
            if (!a.realContinuum)
              Text(
                'Positive-real excluded: ${a.positiveReal}; zero/pole excluded: ${a.excludedPhase}.',
              ),
            const Text(
              'At an isolated negative-real point, candidate gain factor is 1/|L(jω)|; dB is −20 log₁₀|L|. A critical −1 hit has factor 1, but the ordinary stability margin is withheld.',
            ),
            for (final (i, p) in a.gain.indexed)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SelectableText(
                        'ω ≈ ${_n(p.interval.omega, precision: 12)} rad/s · ${p.inView ? "in range" : "outside range"}',
                        key: ValueKey('margin-gain-$i'),
                      ),
                      Text(p.direction.label),
                      SelectableText(
                        'Candidate: ${_n(p.gainMarginDb)} dB; factor ${_n(p.factor)}',
                      ),
                      if (p.critical)
                        const Text(
                          'Exact −1 critical hit; not a conventional stable-loop margin.',
                        ),
                      if (p.originalUndefined)
                        const Text(
                          'Original expression undefined here; reduced continuation only.',
                        ),
                      ExpansionTile(
                        title: const Text('Certified t = ω² interval'),
                        children: [SelectableText(p.interval.label)],
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 12),
            Text('Phase-margin candidates', style: title),
            Text(
              a.unityContinuum
                  ? 'Unity-gain continuum: no isolated gain-crossover interpretation.'
                  : '${a.phase.length} global positive unity-gain root(s), ${a.phase.where((p) => p.inView).length} in the displayed range.',
              key: const ValueKey('margin-phase-count'),
            ),
            const Text(
              'When anchored at 0°, count exact preceding negative-real crossings to lift the principal angle continuously. The branch-relative textbook offset is 180° + φ. A principal-angle-only estimate is not substituted for it.',
            ),
            for (final (i, p) in a.phase.indexed)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SelectableText(
                        'ω ≈ ${_n(p.interval.omega, precision: 12)} rad/s · ${p.inView ? "in range" : "outside range"}',
                        key: ValueKey('margin-phase-$i'),
                      ),
                      Text(p.direction.label),
                      SelectableText(
                        'Principal angle: ${_n(p.principalPhase)}°; anchored phase: ${_n(p.continuousPhase)}°; branch-relative offset: ${_n(p.phaseMargin)}°',
                      ),
                      if (p.critical)
                        const Text(
                          'Exact −1 critical hit: contour boundary, conventional margin withheld.',
                        ),
                      if (p.originalUndefined)
                        const Text(
                          'Original expression undefined here; reduced continuation only.',
                        ),
                      ExpansionTile(
                        title: const Text('Certified t = ω² interval'),
                        children: [SelectableText(p.interval.label)],
                      ),
                    ],
                  ),
                ),
              ),
            const Text(
              'All root counts are global, not extrapolated from the Bode viewport. Numerical gain and phase at isolated roots are approximate and may be withheld. Neither candidate margins nor the conservative summary establishes arbitrary feedback or internal stability.',
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              key: const ValueKey('margin-open-bode'),
              icon: const Icon(Icons.show_chart),
              label: const Text('Explore Bode frequency response'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => FrequencyResponseScreen(
                    source: s.request,
                    initial: s,
                    onSave: widget.onSave,
                  ),
                ),
              ),
            ),
            OutlinedButton.icon(
              key: const ValueKey('margin-open-criterion'),
              icon: const Icon(Icons.calculate_outlined),
              label: const Text('Compare exact Nyquist criterion'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => NyquistCriterionScreen(
                    source: s.request.replaceFirst(
                      'Bode:',
                      'Nyquist criterion:',
                    ),
                    initial: s,
                    onSave: widget.onSave,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 24),
          ],
        ],
      ),
    );
  }
}
