import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'ridge_regression_study.dart';
import 'vector_span_study.dart';
import 'joint_probability_study.dart' show probabilityNumber;
import 'experiment_snapshot.dart';
import 'experiment_save_action.dart';

class RidgeRegressionScreen extends StatefulWidget {
  const RidgeRegressionScreen({
    super.key,
    required this.source,
    required this.initial,
    this.onSave,
  });
  final String source;
  final RidgeRegressionStudy initial;
  final Future<void> Function(ExperimentSnapshot)? onSave;
  @override
  State<RidgeRegressionScreen> createState() => _RidgeState();
}

class _RidgeState extends State<RidgeRegressionScreen> {
  late final _input = TextEditingController(text: widget.initial.request);
  RidgeRegressionStudy? _study;
  String? _error;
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

  void _calculate() {
    _study = null;
    _error = null;
    try {
      _study = RidgeRegressionStudy.parse(_input.text);
    } on FormatException catch (e) {
      _error = e.message;
    }
  }

  void _change(RidgeRegressionStudy s) {
    _study = s;
    _input.text = s.request;
    _error = null;
  }

  String val(SpanFraction x) =>
      '$x (≈ ${probabilityNumber(x).toStringAsPrecision(6)})';
  @override
  Widget build(BuildContext context) {
    final s = _study, c = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Ridge regularization')),
      bottomNavigationBar: widget.onSave == null
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
                child: ExperimentSaveAction(
                  snapshot: null,
                  capture: s == null
                      ? null
                      : () => ExperimentSnapshot.ridgeRegression(
                          source: widget.source,
                          study: s,
                        ),
                  onSave: widget.onSave!,
                ),
              ),
            ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Fit y = b + wx with an unpenalized intercept. Minimize training MSE + λw². Each candidate is fit only on the training prefix. Select λ with the smallest validation MSE; ties choose the smallest λ. Final test rows never choose the model.',
          ),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('ridge-input'),
            controller: _input,
            minLines: 3,
            maxLines: 6,
            decoration: const InputDecoration(
              labelText: 'Ridge request',
              border: OutlineInputBorder(),
            ),
            onChanged: (_) => setState(() {
              _study = null;
              _error = null;
            }),
          ),
          FilledButton(
            key: const ValueKey('ridge-calculate'),
            onPressed: () => setState(_calculate),
            child: const Text('Compare regularization'),
          ),
          if (_error != null) Text(_error!, style: TextStyle(color: c.error)),
          if (s == null) const Text('Recalculate before saving.'),
          if (s != null) ...[
            Text(s.summary),
            SelectableText(
              'Training mean x=${s.meanX}; mean y=${s.meanY}; variance=${s.variance}; covariance=${s.covariance}',
            ),
            const Text(
              'w = Cov(x,y)/(Var(x)+λ), b = mean(y) − w·mean(x). These population moments divide by training row count. The penalty depends on feature units; this is not standardized ridge.',
            ),
            Text(
              'Validation-only selection',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            SelectableText(
              'Chosen λ = ${s.chosen.lambda}; validation MSE = ${s.chosen.validationMse}',
              key: const ValueKey('ridge-chosen'),
            ),
            SelectableText(
              'Candidate λ = ${s.current.lambda}',
              key: const ValueKey('ridge-current'),
            ),
            if (s.candidates.length > 1)
              Slider(
                key: const ValueKey('ridge-slider'),
                value: s.selected.toDouble(),
                min: 0,
                max: (s.candidates.length - 1).toDouble(),
                divisions: s.candidates.length - 1,
                label: '${s.current.lambda}',
                onChanged: (v) =>
                    setState(() => _change(s.withView(at: v.round()))),
              ),
            SelectableText(
              'Slope w = ${val(s.current.slope)}; intercept b = ${val(s.current.intercept)}',
              key: const ValueKey('ridge-parameters'),
            ),
            SelectableText(
              'Training MSE = ${val(s.current.trainingMse)}',
              key: const ValueKey('ridge-train-mse'),
            ),
            SelectableText(
              'Validation MSE = ${val(s.current.validationMse)}',
              key: const ValueKey('ridge-validation-mse'),
            ),
            Text(
              'Penalty λw² = ${val(s.current.penalty)}; penalized objective = ${val(s.current.objective)}',
            ),
            const Text(
              'Candidate browsing does not change validation-selected λ. λ=0 is ordinary least squares. The final test is never drawn in the sweep.',
            ),
            Text(
              'Training and validation MSE versus λ',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            Semantics(
              label: 'Ridge candidate error curves; training circles, validation squares',
              child: SizedBox(
                height: 225,
                child: CustomPaint(painter: _RidgePainter(s, c, false)),
              ),
            ),
            const Text(
              'Training = circles; validation = squares. Points use actual λ coordinates. Connecting lines guide the eye, not additional fitted candidates.',
            ),
            Text(
              'Magnitude of slope versus λ',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            Semantics(
              label: 'Ridge slope magnitude by candidate lambda',
              child: SizedBox(
                height: 180,
                child: CustomPaint(painter: _RidgePainter(s, c, true)),
              ),
            ),
            for (final (i, r) in s.candidates.indexed)
              ListTile(
                dense: true,
                selected: i == s.selected,
                title: Text(
                  'λ=${r.lambda} ${i == s.bestIndex ? "· validation choice" : ""}',
                ),
                subtitle: Text(
                  'w=${r.slope}; train MSE ${r.trainingMse}; validation MSE ${r.validationMse}',
                ),
                onTap: () => setState(() => _change(s.withView(at: i))),
              ),
            Text(
              'Final test: fixed validation choice only',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const Text(
              'Reveal after selecting by validation. The original classroom data are visible in the request, so this is a demonstration of separation, not a secret benchmark. Re-editing candidates after looking at the test compromises its independence.',
            ),
            if (!s.revealed)
              FilledButton.tonal(
                key: const ValueKey('ridge-reveal-test'),
                onPressed: () =>
                    setState(() => _change(s.withView(revealed: true))),
                child: const Text('Evaluate fixed choice on final test'),
              )
            else
              SelectableText(
                'Final test at chosen λ=${s.chosen.lambda}: MSE = ${val(s.finalTestMse!)}',
                key: const ValueKey('ridge-test-mse'),
              ),
            const Text(
              'Regularization can help or hurt validation/test error; it does not guarantee better generalization. Positional split and small supplied dataset are not representative evidence.',
            ),
          ],
        ],
      ),
    );
  }
}

class _RidgePainter extends CustomPainter {
  const _RidgePainter(this.s, this.colors, this.weight);
  final RidgeRegressionStudy s;
  final ColorScheme colors;
  final bool weight;
  @override
  void paint(Canvas c, Size z) {
    if (z.width < 60 || z.height < 60) return;
    final rect = Rect.fromLTRB(30, 14, z.width - 18, z.height - 30);
    final x = s.candidates.map((r) => probabilityNumber(r.lambda)).toList();
    final a = s.candidates
        .map(
          (r) => weight
              ? probabilityNumber(r.slope).abs()
              : probabilityNumber(r.trainingMse),
        )
        .toList();
    final b = s.candidates
        .map((r) => probabilityNumber(r.validationMse))
        .toList();
    final hiX = math.max(1e-12, x.last),
        hiY = math.max(1e-12, [...a, if (!weight) ...b].reduce(math.max));
    Offset at(int i, double y) => Offset(
      rect.left + rect.width * x[i] / hiX,
      rect.bottom - rect.height * y / hiY,
    );
    c.drawRect(
      rect,
      Paint()
        ..color = colors.outlineVariant
        ..style = PaintingStyle.stroke,
    );
    void series(List<double> values, Color color, bool squares) {
      final paint = Paint()
        ..color = color
        ..strokeWidth = 2;
      for (var i = 1; i < values.length; i++)
        c.drawLine(at(i - 1, values[i - 1]), at(i, values[i]), paint);
      for (var i = 0; i < values.length; i++) {
        final p = at(i, values[i]), radius = i == s.selected ? 5.0 : 3.0;
        if (squares)
          c.drawRect(
            Rect.fromCenter(center: p, width: radius * 2, height: radius * 2),
            paint,
          );
        else
          c.drawCircle(p, radius, paint);
      }
    }

    series(a, colors.primary, false);
    if (!weight) series(b, colors.tertiary, true);
    void text(String label, Offset o) {
      final t = TextPainter(
        text: TextSpan(
          text: label,
          style: TextStyle(color: colors.onSurface, fontSize: 10),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
        ellipsis: '…',
      )..layout(maxWidth: z.width * .45);
      t.paint(c, Offset(o.dx.clamp(0.0, math.max(0, z.width - t.width)), o.dy));
    }

    text(hiY.toStringAsPrecision(4), const Offset(1, 1));
    text('0', Offset(2, rect.bottom));
    text('λ=0', Offset(rect.left, rect.bottom + 8));
    text('λ=${s.lambdas.last}', Offset(z.width * .58, rect.bottom + 8));
  }

  @override
  bool shouldRepaint(covariant _RidgePainter old) =>
      old.s != s || old.colors != colors || old.weight != weight;
}
