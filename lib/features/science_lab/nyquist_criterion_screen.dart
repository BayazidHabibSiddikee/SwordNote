import 'package:flutter/material.dart';

import 'block_algebra_study.dart';
import 'experiment_save_action.dart';
import 'experiment_snapshot.dart';
import 'frequency_response_study.dart';
import 'nyquist_criterion_study.dart';
import 'nyquist_screen.dart';
import 'routh_stability_screen.dart';
import 'routh_stability_study.dart';

class NyquistCriterionScreen extends StatefulWidget {
  const NyquistCriterionScreen({
    super.key,
    required this.source,
    required this.initial,
    this.onSave,
  });
  final String source;
  final FrequencyResponseStudy initial;
  final Future<void> Function(ExperimentSnapshot)? onSave;
  @override
  State<NyquistCriterionScreen> createState() => _CriterionState();
}

class _CriterionState extends State<NyquistCriterionScreen> {
  late final _input = TextEditingController(
    text: widget.initial.request.replaceFirst('Bode:', 'Nyquist criterion:'),
  );
  NyquistCriterionStudy? _study;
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
    _snapshot = null;
    _error = null;
    _dirty = true;
  }

  void _calculate() {
    _invalidate();
    _dirty = false;
    try {
      final s = FrequencyResponseStudy.parse(_input.text),
          a = NyquistCriterionStudy(s);
      a.verify();
      a.contourIssue;
      _study = a;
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

  void _openRouth(BlockPolynomial p) {
    try {
      final study = RouthStabilityStudy.fromPolynomial(p);
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => RouthStabilityScreen(
            source: study.request,
            initial: study,
            onSave: widget.onSave,
          ),
        ),
      );
    } on FormatException catch (e) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = _study,
        c = Theme.of(context).colorScheme,
        title = Theme.of(context).textTheme.titleMedium;
    return Scaffold(
      appBar: AppBar(title: const Text('Nyquist criterion')),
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
            'Argument principle: exact root counts',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const Text(
            'Classroom assumption: a proper rational loop L(s)=N(s)/D(s) with unity negative feedback. The abstract equation is 1+L(s)=0, so the unreduced characteristic polynomial is D+N. This is an algebraic exercise, not a realization or physical system.',
          ),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('criterion-input'),
            controller: _input,
            minLines: 3,
            maxLines: 6,
            decoration: const InputDecoration(
              labelText: 'Nyquist criterion request',
              border: OutlineInputBorder(),
            ),
            onChanged: (_) => setState(_invalidate),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            key: const ValueKey('criterion-calculate'),
            onPressed: () {
              FocusScope.of(context).unfocus();
              setState(_calculate);
            },
            icon: const Icon(Icons.calculate_outlined),
            label: const Text('Calculate exact criterion'),
          ),
          if (_dirty) const Text('Inputs changed. Recalculate before saving.'),
          if (_error != null) Text(_error!, style: TextStyle(color: c.error)),
          if (a != null) ...[
            const SizedBox(height: 16),
            Text('Original polynomials', style: title),
            SelectableText('D(s) = ${a.loop.denominator.text}'),
            SelectableText('N(s) = ${a.loop.numerator.text}'),
            SelectableText(
              'D(s)+N(s) = ${a.originalCharacteristic.text}',
              key: const ValueKey('criterion-original-polynomial'),
            ),
            SelectableText(
              '1 + L(∞) = ${a.limitOnePlusLoop}',
              key: const ValueKey('criterion-infinity'),
            ),
            Text(
              a.wellPosed
                  ? 'Direct-feedthrough algebra is nonsingular.'
                  : 'Direct-feedthrough algebra is singular.',
              key: const ValueKey('criterion-well-posed'),
            ),
            _counts(
              'Original denominator',
              a.originalOpen,
              a.loop.denominator,
              'criterion-original-open',
            ),
            _counts(
              'Original characteristic polynomial',
              a.originalClosed,
              a.originalCharacteristic,
              'criterion-original-closed',
            ),
            if (a.loop.canceled) ...[
              const SizedBox(height: 8),
              SelectableText('Common factor: ${a.loop.common.text}'),
              Text(
                'Canceled factor roots: ${a.canceledRoots.summary}',
                key: const ValueKey('criterion-canceled'),
              ),
              const Text(
                'The original denominator and characteristic polynomial both contain these factors. They are not poles/zeros of the reduced external rational function. An unstable or boundary factor may be hidden by cancellation; internal stability cannot be inferred.',
              ),
            ],
            const SizedBox(height: 12),
            Text('Reduced external rational function', style: title),
            SelectableText('Dᵣ(s) = ${a.loop.reducedDenominator.text}'),
            SelectableText('Dᵣ(s)+Nᵣ(s) = ${a.reducedCharacteristic.text}'),
            _counts(
              'Reduced denominator P',
              a.reducedOpen,
              a.loop.reducedDenominator,
              'criterion-reduced-open',
            ),
            _counts(
              'Reduced characteristic Z',
              a.reducedClosed,
              a.reducedCharacteristic,
              'criterion-reduced-closed',
            ),
            const SizedBox(height: 16),
            Text('Contour conditions and winding', style: title),
            const Text(
              'Use the clockwise right-half-plane contour: traverse the imaginary axis from −j∞ to +j∞, then close through the right half-plane. With no poles or zeros on it and a finite nonzero limit of 1+L at infinity, the argument principle gives clockwise encirclements Ncw = Z − P. Counterclockwise winding has the opposite sign.',
            ),
            if (a.originalAxisCancellation)
              const Text(
                'The original expression is singular at a canceled axis factor. Only the reduced continuation is eligible for the simple contour.',
                key: ValueKey('criterion-axis-cancellation'),
              ),
            if (a.contourIssue != null)
              SelectableText(
                'Winding withheld: ${a.contourIssue}',
                key: const ValueKey('criterion-winding'),
              )
            else ...[
              SelectableText(
                'P = ${a.reducedOpen.right}; Z = ${a.reducedClosed!.right}; Ncw = Z − P = ${a.clockwise}',
                key: const ValueKey('criterion-winding'),
              ),
              Text(
                'Algebraic net winding: ${a.clockwise! > 0
                    ? "${a.clockwise} clockwise"
                    : a.clockwise! < 0
                    ? "${-a.clockwise!} counterclockwise"
                    : "zero net"} encirclement(s) of −1 for the reduced transfer.',
              ),
              _WindingBadge(a: a),
              const Text(
                'This signed count is derived algebraically from exact Routh root counts and the argument principle. It is not a measured winding from a sampled Nyquist curve.',
              ),
            ],
            SelectableText(
              a.interpretation,
              key: const ValueKey('criterion-interpretation'),
              style: title,
            ),
            if (a.loop.canceled && a.originalClosed != null)
              Text(
                'Unreduced characteristic roots: ${a.originalClosed!.summary}.',
              ),
            const Text(
              'Even a strictly Hurwitz reduced characteristic polynomial does not establish internal stability of an unspecified realization. Boundary-pole contour indentations are outside this worksheet.',
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              key: const ValueKey('criterion-open-nyquist'),
              icon: const Icon(Icons.show_chart),
              label: const Text('Explore the frequency locus separately'),
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => NyquistScreen(
                      source: a.loop.request.replaceFirst('Bode:', 'Nyquist:'),
                      initial: a.loop,
                      onSave: widget.onSave,
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 24),
          ],
        ],
      ),
    );
  }

  Widget _counts(
    String text,
    PolynomialRootCounts? count,
    BlockPolynomial p,
    String k,
  ) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(text, style: Theme.of(context).textTheme.titleSmall),
            SelectableText(
              count?.summary ?? 'Identically zero: no finite root count.',
              key: ValueKey(k),
            ),
            if (count != null && p.degree > 0)
              OutlinedButton(
                key: ValueKey('$k-routh'),
                onPressed: () => _openRouth(p),
                child: const Text('Show exact Routh table'),
              ),
          ],
        ),
      ),
    );
  }
}

/// An arithmetic visual, deliberately not an invented Nyquist curve.
class _WindingBadge extends StatelessWidget {
  const _WindingBadge({required this.a});
  final NyquistCriterionStudy a;
  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme.titleMedium;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            Text('Z = ${a.reducedClosed!.right}', style: text),
            const Text('−'),
            Text('P = ${a.reducedOpen.right}', style: text),
            const Text('='),
            Text('Ncw = ${a.clockwise}', style: text),
          ],
        ),
      ),
    );
  }
}
