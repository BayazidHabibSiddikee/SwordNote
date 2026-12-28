import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'diffusion_study.dart';
import '../science_lab/experiment_snapshot.dart';
import '../science_lab/experiment_save_action.dart';

class DiffusionStudyScreen extends StatefulWidget {
  const DiffusionStudyScreen({
    super.key,
    required this.initial,
    this.source,
    this.initialStep = 0,
    this.onSave,
  });
  final DiffusionStudy initial;
  final String? source;
  final int initialStep;
  final Future<void> Function(ExperimentSnapshot)? onSave;

  @override
  State<DiffusionStudyScreen> createState() => _DiffusionStudyScreenState();
}

class _DiffusionStudyScreenState extends State<DiffusionStudyScreen> {
  late DiffusionStudy _study = widget.initial;
  late int _step = widget.initialStep;
  Timer? _play;

  void _stop() {
    _play?.cancel();
    _play = null;
  }

  @override
  void dispose() {
    _stop();
    super.dispose();
  }

  void _change({double? left, double? right, double? exchange}) {
    setState(() {
      _stop();
      _step = 0;
      _study = DiffusionStudy(
        left: left ?? _study.left,
        right: right ?? _study.right,
        exchange: exchange ?? _study.exchange,
      );
    });
  }

  void _toggle() {
    setState(() {
      if (_play != null) {
        _stop();
        return;
      }
      if (_step == DiffusionStudy.maxStep) _step = 0;
      _play = Timer.periodic(const Duration(milliseconds: 400), (_) {
        if (!mounted) return;
        setState(() {
          _step++;
          if (_step == DiffusionStudy.maxStep) _stop();
        });
      });
    });
  }

  String _n(double value) => value.toStringAsFixed(2);

  @override
  Widget build(BuildContext context) {
    final state = _study.at(_step);
    final colors = Theme.of(context).colorScheme;
    final scale = math.max(1.0, math.max(_study.left, _study.right));
    final gradient = state.left - state.right;
    final leftColor = colors.primary;
    final rightColor = colors.tertiary;
    return Scaffold(
      appBar: AppBar(title: const Text('Diffusion study')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  'From gradient to equilibrium',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const Text(
                  'Two one-litre compartments exchange a solute through an ideal permeable boundary. No active transport, reactions, or volume changes. Steps are model iterations, not seconds.',
                ),
                if (widget.onSave != null && widget.source != null)
                  ExperimentSaveAction(
                    snapshot: ExperimentSnapshot.diffusion(
                      source: widget.source!,
                      study: _study,
                      step: _step,
                    ),
                    onSave: (snapshot) async {
                      setState(_stop);
                      await widget.onSave!(snapshot);
                    },
                  ),
                const SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Step $_step of ${DiffusionStudy.maxStep}',
                          key: const ValueKey('diffusion-step'),
                        ),
                        const SizedBox(height: 8),
                        _level('Left', state.left, scale, leftColor),
                        const SizedBox(height: 12),
                        _level('Right', state.right, scale, rightColor),
                        const SizedBox(height: 12),
                        Text(
                          _study.exchange == 0 || gradient.abs() < 1e-9
                              ? 'No net exchange in the current step.'
                              : gradient > 0
                              ? 'Net exchange: left → right'
                              : 'Net exchange: right → left',
                          key: const ValueKey('diffusion-direction'),
                        ),
                        Text('Total solute: ${_n(_study.totalMmol)} mmol'),
                        Text(
                          'Equal-concentration target: ${_n(_study.equilibrium)} mmol/L',
                        ),
                        Slider(
                          key: const ValueKey('diffusion-step-slider'),
                          value: _step.toDouble(),
                          max: DiffusionStudy.maxStep.toDouble(),
                          divisions: DiffusionStudy.maxStep,
                          label: 'Step $_step',
                          onChanged: (v) => setState(() {
                            _stop();
                            _step = v.round();
                          }),
                        ),
                        Wrap(
                          spacing: 8,
                          children: [
                            FilledButton.icon(
                              key: const ValueKey('diffusion-play'),
                              onPressed: _toggle,
                              icon: Icon(
                                _play == null ? Icons.play_arrow : Icons.pause,
                              ),
                              label: Text(_play == null ? 'Play' : 'Pause'),
                            ),
                            OutlinedButton(
                              onPressed: () => setState(() {
                                _stop();
                                _step = 0;
                              }),
                              child: const Text('Reset step'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Concentration against model step',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Text('Left (solid) · Right (dashed) · 0–${_n(scale)} mmol/L'),
                Semantics(
                  label:
                      'Concentration graph with both compartments from step 0 to 20. Current step $_step: left ${_n(state.left)}, right ${_n(state.right)} mmol/L.',
                  child: SizedBox(
                    height: 180,
                    child: CustomPaint(
                      painter: _DiffusionPlot(
                        _study,
                        _step,
                        leftColor,
                        rightColor,
                        colors.outline,
                      ),
                      key: const ValueKey('diffusion-plot'),
                    ),
                  ),
                ),
                const Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [Text('0'), Text('Model step'), Text('20')],
                ),
                const SizedBox(height: 16),
                Text(
                  'Change the starting conditions',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                _control(
                  'Left concentration',
                  'diffusion-left-input',
                  _study.left,
                  1000,
                  '${_n(_study.left)} mmol/L',
                  (v) => _change(left: v),
                ),
                _control(
                  'Right concentration',
                  'diffusion-right-input',
                  _study.right,
                  1000,
                  '${_n(_study.right)} mmol/L',
                  (v) => _change(right: v),
                ),
                _control(
                  'Exchange fraction (default 15%)',
                  'diffusion-exchange',
                  _study.exchange,
                  .5,
                  '${_n(_study.exchange * 100)}%',
                  (v) => _change(exchange: v),
                ),
                const Text(
                  'Each step: L′ = L − f(L − R), R′ = R + f(L − R). Total solute is conserved; the gradient shrinks by 1 − 2f. With f = 0 the concentrations remain unchanged. This is an illustrative compartment model, not measured membrane kinetics.',
                ),
                const SizedBox(height: 8),
                if (widget.onSave == null || widget.source == null)
                  const Text(
                    'This experiment is temporary. Open from a notebook to save it.',
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _level(String name, double value, double max, Color color) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        '$name: ${_n(value)} mmol/L',
        key: ValueKey('diffusion-${name.toLowerCase()}'),
      ),
      LinearProgressIndicator(
        value: value / max,
        color: color,
        minHeight: 12,
        semanticsLabel: '$name concentration, ${_n(value)} mmol/L',
      ),
    ],
  );

  Widget _control(
    String label,
    String key,
    double value,
    double max,
    String display,
    ValueChanged<double> onChanged,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text('$label: $display'),
      Slider(
        key: ValueKey(key),
        value: value,
        max: max,
        divisions: 100,
        label: display,
        onChanged: onChanged,
      ),
    ],
  );
}

class _DiffusionPlot extends CustomPainter {
  const _DiffusionPlot(this.study, this.step, this.left, this.right, this.axis);
  final DiffusionStudy study;
  final int step;
  final Color left, right, axis;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(
      8,
      8,
      math.max(1, size.width - 16),
      math.max(1, size.height - 16),
    );
    final scale = math.max(1.0, math.max(study.left, study.right));
    final grid = Paint()
      ..color = axis
      ..strokeWidth = 1;
    canvas.drawRect(rect, grid..style = PaintingStyle.stroke);
    Offset point(int i, double y) => Offset(
      rect.left + rect.width * i / DiffusionStudy.maxStep,
      rect.bottom - rect.height * y / scale,
    );
    final lp = Paint()
      ..color = left
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke;
    final rp = Paint()
      ..color = right
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    for (var i = 1; i <= DiffusionStudy.maxStep; i++) {
      final a = study.at(i - 1), b = study.at(i);
      canvas.drawLine(point(i - 1, a.left), point(i, b.left), lp);
      final start = point(i - 1, a.right), end = point(i, b.right);
      canvas.drawLine(start, Offset.lerp(start, end, .65)!, rp);
    }
    final x = point(step, 0).dx;
    canvas.drawLine(Offset(x, rect.top), Offset(x, rect.bottom), grid);
    final current = study.at(step);
    canvas.drawCircle(point(step, current.left), 4, Paint()..color = left);
    canvas.drawCircle(point(step, current.right), 3, Paint()..color = right);
  }

  @override
  bool shouldRepaint(covariant _DiffusionPlot oldDelegate) =>
      oldDelegate.study != study ||
      oldDelegate.step != step ||
      oldDelegate.left != left ||
      oldDelegate.right != right ||
      oldDelegate.axis != axis;
}
