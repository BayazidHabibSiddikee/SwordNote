import 'package:flutter/material.dart';

import 'enzyme_study.dart';
import '../science_lab/experiment_snapshot.dart';
import '../science_lab/experiment_save_action.dart';

String _n(double n) {
  if (n == 0) return '0';
  if (n.abs() < .001 || n.abs() >= 1e6) return n.toStringAsExponential(4);
  return double.parse(n.toStringAsPrecision(6)).toString();
}

class EnzymeStudyScreen extends StatefulWidget {
  const EnzymeStudyScreen({
    super.key,
    required this.initial,
    this.source,
    this.onSave,
  });
  final EnzymeStudy initial;
  final String? source;
  final Future<void> Function(ExperimentSnapshot)? onSave;
  @override
  State<EnzymeStudyScreen> createState() => _EnzymeStudyScreenState();
}

class _EnzymeStudyScreenState extends State<EnzymeStudyScreen> {
  late final _s = TextEditingController(
    text: widget.initial.substrate.toString(),
  );
  late final _km = TextEditingController(text: widget.initial.km.toString());
  late final _vmax = TextEditingController(
    text: widget.initial.vmax.toString(),
  );
  late final _range = TextEditingController(
    text: widget.initial.range.toString(),
  );
  late EnzymeStudy? _study = widget.initial;
  @override
  void dispose() {
    _s.dispose();
    _km.dispose();
    _vmax.dispose();
    _range.dispose();
    super.dispose();
  }

  void _update() => setState(() {
    try {
      _study = EnzymeStudy(
        substrate: double.parse(_s.text.trim()),
        km: double.parse(_km.text.trim()),
        vmax: double.parse(_vmax.text.trim()),
        range: double.parse(_range.text.trim()),
      );
    } on FormatException {
      _study = null;
    }
  });
  ExperimentSnapshot _capture() {
    final s = _study;
    if (s == null) throw const FormatException('Invalid enzyme input.');
    return ExperimentSnapshot.enzyme(source: widget.source!, study: s);
  }

  Widget _field(
    TextEditingController c,
    String key,
    String label,
    String unit,
    double min,
    double max,
  ) {
    final value = double.tryParse(c.text.trim());
    final valid = value != null && EnzymeStudy.valid(value, min, max);
    return TextField(
      controller: c,
      key: ValueKey(key),
      keyboardType: const TextInputType.numberWithOptions(
        decimal: true,
        signed: true,
      ),
      decoration: InputDecoration(
        labelText: label,
        suffixText: unit,
        errorText: valid ? null : 'Use $min–$max',
      ),
      onChanged: (_) => _update(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final study = _study;
    final state = study?.at(study.substrate);
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Enzyme saturation')),
      bottomNavigationBar: widget.source == null || widget.onSave == null
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: ExperimentSaveAction(
                  snapshot: null,
                  capture: study == null ? null : _capture,
                  onSave: widget.onSave!,
                ),
              ),
            ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Initial-rate relationship',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const Text('v = Vmax × [S] / (Km + [S])'),
                  const Text(
                    'Explore an abstract single-substrate Michaelis–Menten model. Each concentration is a separate initial-rate calculation, not a reaction time course.',
                  ),
                  const SizedBox(height: 12),
                  _field(
                    _s,
                    'enzyme-substrate',
                    'Substrate [S]',
                    'mM',
                    0,
                    1000,
                  ),
                  const SizedBox(height: 8),
                  _field(
                    _km,
                    'enzyme-km',
                    'Half-max concentration Km',
                    'mM',
                    .01,
                    100,
                  ),
                  const SizedBox(height: 8),
                  _field(
                    _vmax,
                    'enzyme-vmax',
                    'Limiting initial rate Vmax',
                    'mM/s',
                    .01,
                    100,
                  ),
                  const SizedBox(height: 8),
                  _field(_range, 'enzyme-range', 'Graph range', 'mM', .1, 1000),
                  const SizedBox(height: 12),
                  if (study == null || state == null)
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Text(
                          'No valid result. Check numeric bounds and make sure substrate does not exceed the graph range.',
                          key: ValueKey('enzyme-invalid'),
                        ),
                      ),
                    )
                  else ...[
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'Initial rate: ${_n(state.rate)} mM/s',
                              key: const ValueKey('enzyme-rate'),
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            Text(
                              '${_n(100 * state.fractionOfMax)}% of Vmax',
                              key: const ValueKey('enzyme-fraction'),
                            ),
                            LinearProgressIndicator(
                              value: state.fractionOfMax,
                              semanticsLabel:
                                  'Fraction of maximum initial rate',
                            ),
                            Text(
                              'Local rate slope: ${_n(state.slope)} 1/s',
                              key: const ValueKey('enzyme-slope'),
                            ),
                            const Text(
                              'How quickly the modeled rate changes with substrate; not binding-site occupancy.',
                            ),
                            Slider(
                              key: const ValueKey('enzyme-slider'),
                              min: 0,
                              max: study.range,
                              value: study.substrate,
                              label: '${_n(study.substrate)} mM',
                              onChanged: (v) {
                                _s.text = v
                                    .clamp(0, study.range)
                                    .toDouble()
                                    .toString();
                                _update();
                              },
                            ),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                OutlinedButton(
                                  onPressed: () {
                                    _s.text = '0';
                                    _update();
                                  },
                                  child: const Text('At zero'),
                                ),
                                OutlinedButton(
                                  onPressed: study.km > study.range
                                      ? null
                                      : () {
                                          _s.text = study.km.toString();
                                          _update();
                                        },
                                  child: const Text('At Km'),
                                ),
                                OutlinedButton(
                                  onPressed:
                                      study.ninetyPercentSubstrate > study.range
                                      ? null
                                      : () {
                                          _s.text = study.ninetyPercentSubstrate
                                              .toString();
                                          _update();
                                        },
                                  child: const Text('At 90% of Vmax'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Initial rate versus substrate',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text(
                      'Solid: calculated v · dashed: Vmax limit · circle: selected [S]',
                    ),
                    Semantics(
                      label:
                          'Calculated saturation curve; current rate ${_n(state.rate)} mM/s, ${_n(100 * state.fractionOfMax)} percent of limiting rate.',
                      child: SizedBox(
                        height: 190,
                        child: CustomPaint(
                          key: const ValueKey('enzyme-plot'),
                          painter: EnzymePlot(study, colors),
                        ),
                      ),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('0 mM'),
                        const Text('[S] →'),
                        Text('${_n(study.range)} mM'),
                      ],
                    ),
                    Text('Vertical rate scale: 0–${_n(study.vmax)} mM/s'),
                    Text(
                      'At Km = ${_n(study.halfMaxSubstrate)} mM, rate is half of Vmax. At 9Km = ${_n(study.ninetyPercentSubstrate)} mM, rate is 90% of Vmax.',
                    ),
                    if (study.km > study.range)
                      const Text(
                        'Km lies beyond the displayed graph. Increase the range to see the half-maximum point.',
                      ),
                    if (study.ninetyPercentSubstrate > study.range)
                      const Text(
                        'The 90% point lies beyond the displayed graph.',
                      ),
                  ],
                  const SizedBox(height: 12),
                  const Text(
                    'Assumptions: single-substrate, steady-state initial-rate model with constant parameters and no cooperative, inhibited or competing pathways. Km is the half-max concentration in this model, not automatically a binding dissociation constant. Vmax is approached asymptotically. The curves are theoretical and do not describe a particular enzyme, organism or experimental procedure.',
                  ),
                  if (widget.source == null || widget.onSave == null)
                    const Text('Open from a notebook to save the study.'),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class EnzymePlot extends CustomPainter {
  const EnzymePlot(this.study, this.colors);
  final EnzymeStudy study;
  final ColorScheme colors;
  @override
  void paint(Canvas canvas, Size size) {
    final r = Rect.fromLTWH(8, 8, size.width - 16, size.height - 16);
    if (r.width <= 0 || r.height <= 0) return;
    Offset point(double s, double v) => Offset(
      r.left + s / study.range * r.width,
      r.bottom - v / study.vmax * r.height,
    );
    canvas.drawRect(r, Paint()..color = colors.surfaceContainerHighest);
    canvas.save();
    canvas.clipRect(r);
    final limit = Paint()
      ..color = colors.tertiary
      ..strokeWidth = 1.5;
    for (double d = 0; d < r.width; d += 10) {
      canvas.drawLine(
        Offset(r.left + d, r.top + 1),
        Offset(r.left + (d + 6).clamp(0, r.width).toDouble(), r.top + 1),
        limit,
      );
    }
    final path = Path();
    for (final (i, s) in study.plotSubstrates.indexed) {
      final p = point(s, study.at(s).rate);
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = colors.primary
        ..strokeWidth = 2.5
        ..style = PaintingStyle.stroke,
    );
    if (study.km <= study.range) {
      final p = point(study.km, study.vmax / 2);
      canvas.drawLine(
        Offset(p.dx, r.bottom),
        p,
        Paint()..color = colors.outline,
      );
      canvas.drawLine(Offset(r.left, p.dy), p, Paint()..color = colors.outline);
      canvas.drawRect(
        Rect.fromCenter(center: p, width: 6, height: 6),
        Paint()..color = colors.tertiary,
      );
    }
    final current = point(study.substrate, study.at(study.substrate).rate);
    canvas.drawCircle(current, 5, Paint()..color = colors.primary);
    canvas.restore();
    canvas.drawRect(
      r,
      Paint()
        ..color = colors.outline
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(covariant EnzymePlot old) =>
      old.study != study || old.colors != colors;
}
