import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/theme.dart';
import 'chemical_composition.dart';
import 'chemical_composition_screen.dart';
import 'science_models.dart';
import 'study_visual_frame.dart';
import 'visualization_request.dart';
import 'stoichiometry_screen.dart';

enum _Demo { projectile, pendulum, molecule, reaction }

class ScienceLabScreen extends StatefulWidget {
  const ScienceLabScreen({super.key, this.initialRequest})
    : _initialDemo = _Demo.projectile;
  const ScienceLabScreen.chemistry({super.key})
    : initialRequest = null,
      _initialDemo = _Demo.molecule;

  final _Demo _initialDemo;
  final VisualizationRequest? initialRequest;
  @override
  State<ScienceLabScreen> createState() => _ScienceLabScreenState();
}

class _ScienceLabScreenState extends State<ScienceLabScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _clock;
  late _Demo _demo = widget._initialDemo;
  double _speed = 16, _angle = 45, _length = 1, _amplitude = 15;
  int _molecule = 0;
  bool _running = false;
  bool _reducedMotion = false;
  BalancedReaction? _customReaction;
  String? _requestDescription;
  Projectile get _projectile => Projectile(speed: _speed, angleDegrees: _angle);
  Pendulum get _pendulum =>
      Pendulum(length: _length, amplitudeDegrees: _amplitude);

  @override
  void initState() {
    super.initState();
    final request = widget.initialRequest;
    if (request != null) {
      _demo = switch (request.kind) {
        VisualizationKind.projectile => _Demo.projectile,
        VisualizationKind.pendulum => _Demo.pendulum,
        VisualizationKind.molecule => _Demo.molecule,
        VisualizationKind.reaction => _Demo.reaction,
      };
      _requestDescription = request.description;
      if (request.projectile != null) {
        _speed = request.projectile!.speed;
        _angle = request.projectile!.angleDegrees;
      }
      if (request.pendulum != null) {
        _length = request.pendulum!.length;
        _amplitude = request.pendulum!.amplitudeDegrees;
      }
      _molecule = request.moleculeIndex ?? 0;
      _customReaction = request.reaction;
    }
    _clock =
        AnimationController(vsync: this, duration: const Duration(seconds: 4))
          ..addStatusListener((status) {
            if (status == AnimationStatus.completed && mounted && _running) {
              if (_demo == _Demo.pendulum || _demo == _Demo.molecule) {
                _clock.forward(from: 0);
              } else {
                setState(() => _running = false);
              }
            }
          });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduced = MediaQuery.disableAnimationsOf(context);
    if (reduced && !_reducedMotion) {
      _clock.stop();
      _running = false;
    }
    _reducedMotion = reduced;
  }

  void _reset() {
    _clock.stop();
    _clock.value = 0;
    _running = false;
  }

  void _select(_Demo demo) => setState(() {
    _reset();
    _demo = demo;
    _requestDescription = null;
    _customReaction = null;
  });

  void _rotate(DragUpdateDetails drag) {
    _clock.stop();
    setState(() {
      _running = false;
      _clock.value = (_clock.value + drag.delta.dx / 300) % 1;
    });
  }

  Future<void> _enterFormula() async {
    _clock.stop();
    setState(() => _running = false);
    final composition = await showDialog<ChemicalComposition>(
      context: context,
      builder: (_) => const _FormulaDialog(),
    );
    if (mounted && composition != null) _openComposition(composition);
  }

  void _openComposition(ChemicalComposition composition) {
    _clock.stop();
    setState(() => _running = false);
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ChemicalCompositionScreen(composition: composition),
      ),
    );
  }

  void _toggle() {
    if (_reducedMotion) return;
    setState(() {
      if (_running) {
        _clock.stop();
        _running = false;
      } else {
        _running = true;
        final seconds = switch (_demo) {
          _Demo.projectile => _projectile.flightTime,
          _Demo.pendulum => _pendulum.period,
          _Demo.molecule => 6.0,
          _Demo.reaction => 4.0,
        };
        _clock.duration = Duration(milliseconds: (seconds * 1000).round());
        _clock.forward(from: _clock.value == 1 ? 0 : _clock.value);
      }
    });
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  Widget _slider(
    String label,
    double value,
    double min,
    double max,
    ValueChanged<double> update,
    String unit, {
    int? divisions,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '$label: ${value.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '')} $unit',
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        Slider(
          key: ValueKey(label),
          value: value,
          min: min,
          max: max,
          divisions: divisions,
          label: '${value.toStringAsFixed(1)} $unit',
          onChanged: (next) => setState(() {
            _reset();
            update(next);
          }),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final chemistryOnly = widget._initialDemo == _Demo.molecule;
    final molecule = molecules[_molecule];
    final chemistry = _demo == _Demo.molecule || _demo == _Demo.reaction;
    final title = switch (_demo) {
      _Demo.projectile => 'Projectile motion',
      _Demo.pendulum => 'Simple pendulum',
      _Demo.molecule => 'Molecular geometry',
      _Demo.reaction => 'Conservation of atoms',
    };
    final description = switch (_demo) {
      _Demo.projectile => 'Ideal motion on level ground, with constant gravity and no air resistance.',
      _Demo.pendulum => 'Small-angle approximation, with no friction. Change the length to see the period change.',
      _Demo.molecule =>
        'Drag across the model to rotate it. Angles are approximate.',
      _Demo.reaction => 'A schematic atom rearrangement, not a physical reaction mechanism or rate.',
    };
    return Scaffold(
      appBar: AppBar(
        title: Text(chemistryOnly ? 'Chemistry' : 'Science Lab'),
        actions: [
          IconButton(
            tooltip: 'Text to visualize',
            icon: const Icon(Icons.edit_note),
            onPressed: () => Navigator.of(context).pushNamed('/visualize'),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (_requestDescription != null)
              Text(
                'From your text',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
            if (!chemistryOnly)
              Wrap(
                spacing: 8,
                children: [
                  ChoiceChip(
                    label: const Text('Physics'),
                    selected: !chemistry,
                    onSelected: (selected) {
                      if (selected) _select(_Demo.projectile);
                    },
                  ),
                  ChoiceChip(
                    label: const Text('Chemistry'),
                    selected: chemistry,
                    onSelected: (selected) {
                      if (selected) _select(_Demo.molecule);
                    },
                  ),
                ],
              ),
            Wrap(
              spacing: 8,
              children: [
                for (final d
                    in chemistry
                        ? [_Demo.molecule, _Demo.reaction]
                        : [_Demo.projectile, _Demo.pendulum])
                  ChoiceChip(
                    showCheckmark: false,
                    label: Text(switch (d) {
                      _Demo.projectile => 'Projectile',
                      _Demo.pendulum => 'Pendulum',
                      _Demo.molecule => 'Molecules',
                      _Demo.reaction => 'Reaction',
                    }),
                    selected: _demo == d,
                    onSelected: (selected) {
                      if (selected) _select(d);
                    },
                  ),
                if (chemistry)
                  ActionChip(
                    label: const Text('Molar mass'),
                    onPressed: _enterFormula,
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(title, style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: 6),
                    Text(_requestDescription ?? description),
                    const SizedBox(height: 12),
                    if (_demo == _Demo.molecule) ...[
                      Wrap(
                        spacing: 8,
                        children: List.generate(
                          molecules.length,
                          (i) => ChoiceChip(
                            tooltip: molecules[i].name,
                            showCheckmark: false,
                            label: Text(molecules[i].formula),
                            selected: _molecule == i,
                            onSelected: (_) => setState(() {
                              _reset();
                              _requestDescription = null;
                              _molecule = i;
                            }),
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        spacing: 8,
                        children: [
                          Text(
                            '${molecule.name} · ${molecule.geometry}',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          Text(
                            molecule.angle,
                            semanticsLabel: 'Bond angle ${molecule.angle}',
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(color: const Color(0xFF7DE1B5)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                    ],
                    StudyVisualFrame(
                      aspectRatio: _demo == _Demo.molecule ? 1.4 : 1.55,
                      child: GestureDetector(
                        key: const ValueKey('science-model'),
                        onHorizontalDragUpdate: _demo == _Demo.molecule
                            ? _rotate
                            : null,
                        child: Semantics(
                          label: _demo == _Demo.molecule
                              ? '${molecule.name} model, ${molecule.geometry}, bond angle ${molecule.angle}'
                              : '$title visual model',
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: const Color(0xFF101C2D),
                              gradient: _demo == _Demo.molecule
                                  ? const RadialGradient(
                                      radius: .85,
                                      colors: [
                                        Color(0xFF203C4F),
                                        Color(0xFF0B1526),
                                      ],
                                    )
                                  : null,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: AnimatedBuilder(
                              animation: _clock,
                              builder: (_, _) => CustomPaint(
                                painter: _LabPainter(
                                  _demo,
                                  _clock.value,
                                  _projectile,
                                  _pendulum,
                                  molecules[_molecule],
                                  _customReaction,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (_demo == _Demo.reaction)
                      AnimatedBuilder(
                        animation: _clock,
                        builder: (_, _) => Text(
                          _clock.value == 0
                              ? 'Reactants'
                              : _clock.value == 1
                              ? 'Products'
                              : 'Schematic atom rearrangement',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilledButton.icon(
                          key: const ValueKey('play-pause'),
                          onPressed: _reducedMotion ? null : _toggle,
                          icon: Icon(_running ? Icons.pause : Icons.play_arrow),
                          label: Text(_running ? 'Pause' : 'Play'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => setState(_reset),
                          icon: const Icon(Icons.restart_alt),
                          label: const Text('Reset'),
                        ),
                      ],
                    ),
                    if (_reducedMotion) ...[
                      const SizedBox(height: 8),
                      const Text(
                        'Reduced motion is on. Inspect the model manually.',
                      ),
                      Text('Phase: ${(_clock.value * 100).round()}%'),
                      Slider(
                        key: const ValueKey('manual-science-phase'),
                        value: _clock.value,
                        divisions: 100,
                        label: '${(_clock.value * 100).round()}%',
                        semanticFormatterCallback: (value) =>
                            '${(value * 100).round()} percent of model progression',
                        onChanged: (value) => setState(() {
                          _clock.stop();
                          _clock.value = value;
                          _running = false;
                        }),
                      ),
                    ],
                    const SizedBox(height: 12),
                    AnimatedBuilder(
                      animation: _clock,
                      builder: (_, _) => Slider(
                        key: const ValueKey('timeline'),
                        value: _clock.value,
                        onChanged: (value) => setState(() {
                          _clock.stop();
                          _running = false;
                          _clock.value = value;
                        }),
                        semanticFormatterCallback: (v) =>
                            '${(100 * v).round()} percent',
                      ),
                    ),
                    if (_demo == _Demo.projectile) ...[
                      _slider(
                        'Launch speed',
                        _speed,
                        1,
                        100,
                        (v) => _speed = v,
                        'm/s',
                      ),
                      _slider(
                        'Launch angle',
                        _angle,
                        1,
                        89,
                        (v) => _angle = v,
                        '°',
                      ),
                      _readout(
                        'Range',
                        '${_projectile.range.toStringAsFixed(2)} m',
                      ),
                      _readout(
                        'Peak',
                        '${_projectile.peakHeight.toStringAsFixed(2)} m',
                      ),
                      _readout(
                        'Flight time',
                        '${_projectile.flightTime.toStringAsFixed(2)} s',
                      ),
                    ] else if (_demo == _Demo.pendulum) ...[
                      _slider(
                        'Length',
                        _length,
                        .1,
                        10,
                        (v) => _length = v,
                        'm',
                      ),
                      _slider(
                        'Amplitude',
                        _amplitude,
                        1,
                        20,
                        (v) => _amplitude = v,
                        '°',
                      ),
                      _readout(
                        'Period',
                        '${_pendulum.period.toStringAsFixed(2)} s',
                      ),
                      _readout('Formula', 'T = 2π√(L/g)'),
                    ] else if (_demo == _Demo.molecule) ...[
                      Wrap(
                        spacing: 18,
                        runSpacing: 6,
                        children: [
                          for (final element
                              in molecule.atoms.map((a) => a.element).toSet())
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.circle,
                                  size: 12,
                                  color: _LabPainter._atomColor(element),
                                ),
                                const SizedBox(width: 6),
                                Text(switch (element) {
                                  ChemicalElement.hydrogen => 'Hydrogen',
                                  ChemicalElement.oxygen => 'Oxygen',
                                  ChemicalElement.carbon => 'Carbon',
                                  ChemicalElement.nitrogen => 'Nitrogen',
                                }),
                              ],
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        key: const ValueKey('molecule-composition'),
                        onPressed: () => _openComposition(
                          ChemicalComposition.parse(molecule.formula),
                        ),
                        icon: const Icon(Icons.calculate_outlined),
                        label: Text(
                          'Molar mass and moles of ${molecule.formula}',
                        ),
                      ),
                    ] else ...[
                      Text(
                        _customReaction?.equation ?? '2H₂ + O₂ → 2H₂O',
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: () {
                          _clock.stop();
                          setState(() => _running = false);
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => StoichiometryScreen(
                                reaction:
                                    _customReaction ??
                                    BalancedReaction.parse('2H2 + O2 -> 2H2O'),
                              ),
                            ),
                          );
                        },
                        icon: const Icon(Icons.calculate_outlined),
                        label: const Text('Explore mole ratios'),
                      ),
                      if (_customReaction == null) ...[
                        _readout('Hydrogen atoms', '4 → 4'),
                        _readout('Oxygen atoms', '2 → 2'),
                      ] else ...[
                        for (final entry in _customReaction!.atomCounts.entries)
                          _readout(
                            '${entry.key} atoms',
                            '${entry.value} → ${entry.value}',
                          ),
                        const Text(
                          'Atoms are regrouped schematically; no reaction rate or mechanism is predicted.',
                        ),
                      ],
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _readout(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      children: [
        Expanded(child: Text(label)),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              color: Color(0xFF7DD3FC),
            ),
          ),
        ),
      ],
    ),
  );
}

class _FormulaDialog extends StatefulWidget {
  const _FormulaDialog();

  @override
  State<_FormulaDialog> createState() => _FormulaDialogState();
}

class _FormulaDialogState extends State<_FormulaDialog> {
  String _formula = '';
  String? _error;

  void _calculate() {
    try {
      final composition = ChemicalComposition.parse(_formula);
      Navigator.pop(context, composition);
    } on FormatException catch (error) {
      setState(() => _error = error.message);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: const Text('Molar mass'),
    content: TextField(
      key: const ValueKey('chemical-formula'),
      autofocus: true,
      autocorrect: false,
      enableSuggestions: false,
      decoration: InputDecoration(
        labelText: 'Chemical formula',
        hintText: 'NaCl or Ca(OH)2',
        errorText: _error,
        errorMaxLines: 6,
      ),
      onChanged: (text) {
        _formula = text;
        if (_error != null) setState(() => _error = null);
      },
      onSubmitted: (_) => _calculate(),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(onPressed: _calculate, child: const Text('Calculate')),
    ],
  );
}

class _LabPainter extends CustomPainter {
  const _LabPainter(
    this.demo,
    this.t,
    this.projectile,
    this.pendulum,
    this.molecule,
    this.customReaction,
  );
  final _Demo demo;
  final double t;
  final Projectile projectile;
  final Pendulum pendulum;
  final Molecule molecule;
  final BalancedReaction? customReaction;

  static const ink = Color(0xFF7DD3FC);
  static const muted = Color(0xFF334155);
  static Color _atomColor(ChemicalElement e) => switch (e) {
    ChemicalElement.hydrogen => const Color(0xFFE2E8F0),
    ChemicalElement.oxygen => const Color(0xFFF87171),
    ChemicalElement.carbon => const Color(0xFF94A3B8),
    ChemicalElement.nitrogen => const Color(0xFF60A5FA),
  };

  void _atom(Canvas c, Offset p, double radius, ChemicalElement e) {
    final color = _atomColor(e);
    c.drawCircle(
      p,
      radius,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-.32, -.4),
          radius: .78,
          colors: [
            Color.lerp(color, Colors.white, .60)!,
            color,
            Color.lerp(color, Colors.black, .52)!,
          ],
          stops: const [0, .55, 1],
        ).createShader(Rect.fromCircle(center: p, radius: radius)),
    );
    c.drawCircle(
      p,
      radius,
      Paint()
        ..color = Colors.white30
        ..style = PaintingStyle.stroke,
    );
    final label = switch (e) {
      ChemicalElement.hydrogen => 'H',
      ChemicalElement.oxygen => 'O',
      ChemicalElement.carbon => 'C',
      ChemicalElement.nitrogen => 'N',
    };
    final text = TextPainter(
      text: TextSpan(
        text: label,
        style: TextStyle(
          fontFamily: AppTheme.fontFamily,
          fontSize: radius * .9,
          fontWeight: FontWeight.w800,
          color: const Color(0xFF101C2D),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    text.paint(c, p - Offset(text.width / 2, text.height / 2));
    text.dispose();
  }

  @override
  void paint(Canvas c, Size s) {
    if (s.isEmpty) return;
    final grid = Paint()
      ..color = muted
      ..strokeWidth = .6;
    if (demo != _Demo.molecule) {
      for (var i = 1; i < 10; i++) {
        c.drawLine(
          Offset(s.width * i / 10, 0),
          Offset(s.width * i / 10, s.height),
          grid,
        );
        c.drawLine(
          Offset(0, s.height * i / 10),
          Offset(s.width, s.height * i / 10),
          grid,
        );
      }
    }
    final line = Paint()
      ..color = ink
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke;
    if (demo == _Demo.projectile) {
      final ground = s.height - 22;
      final scale = math.min(
        (s.width - 40) / math.max(projectile.range, 1),
        (s.height - 44) / math.max(projectile.peakHeight, 1),
      );
      Offset point(double v) {
        final p = projectile.at(v);
        return Offset(20 + p.x * scale, ground - p.y * scale);
      }

      c.drawLine(Offset(10, ground), Offset(s.width - 10, ground), line);
      final trajectory = Path()..moveTo(point(0).dx, point(0).dy);
      for (var i = 1; i <= 60; i++) {
        final p = point(i / 60);
        trajectory.lineTo(p.dx, p.dy);
      }
      c.drawPath(trajectory, line..color = ink.withValues(alpha: .55));
      c.drawCircle(point(t), 8, Paint()..color = const Color(0xFFFBBF24));
    } else if (demo == _Demo.pendulum) {
      final pivot = Offset(s.width / 2, 18);
      final arm =
          (s.height - 45) * pendulum.length / math.max(pendulum.length, .4);
      final a = pendulum.angleAt(t * pendulum.period);
      final bob = pivot + Offset(arm * math.sin(a), arm * math.cos(a));
      c.drawLine(
        pivot,
        Offset(pivot.dx, pivot.dy + arm),
        grid..strokeWidth = 1.5,
      );
      c.drawLine(pivot, bob, line);
      c.drawCircle(pivot, 5, Paint()..color = ink);
      c.drawCircle(bob, 12, Paint()..color = const Color(0xFFFBBF24));
    } else if (demo == _Demo.molecule) {
      final scale = math.min(s.width, s.height) * .34;
      // Keep the projected molecule centered as it rotates.
      final meanY =
          molecule.atoms.fold<double>(0, (sum, p) => sum + p.y) /
          molecule.atoms.length;
      final center = s.center(Offset.zero) - Offset(0, meanY * scale * .94);
      final a = t * 2 * math.pi;
      final points = molecule.atoms.map((p) {
        final x = p.x * math.cos(a) + p.z * math.sin(a);
        final z = -p.x * math.sin(a) + p.z * math.cos(a);
        return (
          p: center + Offset(x * scale, (p.y * .94 - z * .342) * scale),
          z: z * .94 + p.y * .342,
        );
      }).toList();
      final bondPaint = Paint()
        ..color = const Color(0xFFCBD5E1)
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 5;
      for (final b in molecule.bonds) {
        final p = points[b.a].p, q = points[b.b].p;
        if (b.order == 1) {
          c.drawLine(p, q, bondPaint);
        } else {
          final d = q - p;
          final normal = d.distance < 1
              ? Offset.zero
              : Offset(-d.dy, d.dx) / d.distance * 4;
          c.drawLine(p + normal, q + normal, bondPaint);
          c.drawLine(p - normal, q - normal, bondPaint);
        }
      }
      final indices = List.generate(points.length, (i) => i)
        ..sort((i, j) => points[i].z.compareTo(points[j].z));
      for (final i in indices) {
        final atom = molecule.atoms[i];
        final r =
            math.min(s.width, s.height) *
            (atom.element == ChemicalElement.hydrogen ? .083 : .115);
        _atom(c, points[i].p, r, atom.element);
      }
    } else if (customReaction != null) {
      final particles = customReaction!.particlesAt(t);
      final radius =
          math.min(s.width, s.height) * (particles.length > 16 ? .032 : .050);
      for (final p in particles) {
        final pos = Offset(p.x * s.width, p.y * s.height);
        final color = switch (p.symbol) {
          'H' => const Color(0xFFE2E8F0),
          'O' => const Color(0xFFF87171),
          'C' => const Color(0xFF94A3B8),
          'N' => const Color(0xFF60A5FA),
          _ => const Color(0xFFFBBF24),
        };
        c.drawCircle(pos, radius, Paint()..color = color);
        c.drawCircle(
          pos,
          radius,
          Paint()
            ..color = Colors.white30
            ..style = PaintingStyle.stroke,
        );
        final label = TextPainter(
          text: TextSpan(
            text: p.symbol,
            style: TextStyle(
              color: const Color(0xFF101C2D),
              fontSize: radius * .85,
              fontWeight: FontWeight.bold,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        label.paint(c, pos - Offset(label.width / 2, label.height / 2));
        label.dispose();
      }
    } else {
      final points = reactionAt(t)
          .map((p) => Offset(p.x * s.width, p.y * s.height))
          .toList();
      final bonds = t < .25
          ? [(0, 1), (2, 3), (4, 5)]
          : t > .75
          ? [(4, 0), (4, 1), (5, 2), (5, 3)]
          : <(int, int)>[];
      final opacity = t < .25 ? 1 - t / .25 : (t - .75) / .25;
      final bondPaint = Paint()
        ..color = Colors.white.withValues(alpha: opacity.clamp(0.0, 1.0))
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round;
      for (final b in bonds) {
        c.drawLine(points[b.$1], points[b.$2], bondPaint);
      }
      for (var i = 0; i < points.length; i++) {
        _atom(
          c,
          points[i],
          math.min(s.width, s.height) * .057,
          reactionStart[i].element,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _LabPainter old) => true;
}
