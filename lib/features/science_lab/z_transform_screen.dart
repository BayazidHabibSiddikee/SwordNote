import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'z_transform_study.dart';
import 'experiment_snapshot.dart';
import 'experiment_save_action.dart';

class ZTransformScreen extends StatefulWidget {
  const ZTransformScreen({
    super.key,
    required this.source,
    required this.initial,
    this.onSave,
  });
  final String source;
  final ZTransformStudy initial;
  final Future<void> Function(ExperimentSnapshot)? onSave;
  @override
  State<ZTransformScreen> createState() => _ZTransformState();
}

class _ZTransformState extends State<ZTransformScreen> {
  late final _input = TextEditingController(text: widget.initial.request);
  ZTransformStudy? _study;
  ExperimentSnapshot? _snapshot;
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
    _snapshot = null;
    _error = null;
    try {
      final s = ZTransformStudy.parse(_input.text);
      _study = s;
      if (widget.onSave != null)
        _snapshot = ExperimentSnapshot.zTransform(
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
    final s = _study, theme = Theme.of(context), colors = theme.colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Z-transform')),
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
            'Discrete sequence and transform',
            style: theme.textTheme.titleLarge,
          ),
          const Text(
            'Bilateral definition X(z)=Σ x[k] z^(−k). Finite samples or a one-sided geometric sequence; the sum and its region of convergence are studied together. Edit the sample window and complex probe independently.',
          ),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('z-transform-input'),
            controller: _input,
            minLines: 3,
            maxLines: 6,
            decoration: const InputDecoration(
              labelText: 'Z-transform request',
              border: OutlineInputBorder(),
            ),
            onChanged: (_) => setState(() {
              _study = null;
              _snapshot = null;
              _error = null;
            }),
          ),
          FilledButton(
            key: const ValueKey('z-transform-calculate'),
            onPressed: () => setState(_calculate),
            child: const Text('Calculate transform'),
          ),
          if (_error != null)
            Text(_error!, style: TextStyle(color: colors.error)),
          if (s == null) const Text('Recalculate before saving.'),
          if (s != null) ...[
            Text(s.summary),
            if (!s.finiteSupport)
              Text(
                'x[k] = ${s.amplitude} · (${s.a})^(k−(${s.shift})) for k ${s.kind == ZSequenceKind.right ? "≥" : "<"} ${s.shift}, zero otherwise.',
              ),
            SelectableText(
              'x[${s.index}] = ${s.selected}',
              key: const ValueKey('z-transform-selected'),
            ),
            Slider(
              key: const ValueKey('z-transform-slider'),
              value: s.index.toDouble(),
              min: s.from.toDouble(),
              max: s.to.toDouble(),
              divisions: s.to - s.from,
              label: s.index.toString(),
              onChanged: (value) => setState(() {
                _input.text = s.withIndex(value.round()).request;
                _calculate();
              }),
            ),
            const Text(
              'Discrete integer samples only; stems are not interpolated. Heights relative to maximum absolute displayed sample.',
            ),
            Semantics(
              label:
                  'Discrete stem chart from ${s.from} to ${s.to}, selected index ${s.index}.',
              child: SizedBox(
                height: 220,
                child: CustomPaint(painter: _StemPainter(s, colors)),
              ),
            ),
            ExpansionTile(
              title: const Text('Exact sample table'),
              children: [
                for (final p in s.samples)
                  SelectableText('k = ${p.index}: ${p.value}'),
              ],
            ),
            Text(
              'Transform and convergence',
              style: theme.textTheme.titleMedium,
            ),
            SelectableText(
              s.formula,
              key: const ValueKey('z-transform-formula'),
            ),
            SelectableText(
              'ROC: ${s.rocLabel}',
              key: const ValueKey('z-transform-roc'),
            ),
            Text(
              s.unitCircleIncluded
                  ? 'The unit circle is included.'
                  : 'The unit circle is excluded from the ROC.',
            ),
            const Text(
              'Shaded: convergence region within this view. Dashed boundary is excluded; the solid unit circle is a reference. A ring at zero marks exclusion. Probe is marked by a dot.',
            ),
            Semantics(
              label: 'Complex z-plane convergence region: ${s.rocLabel}.',
              child: SizedBox(
                height: 230,
                child: CustomPaint(painter: _RocPainter(s, colors)),
              ),
            ),
            Text(
              'Probe z = ${exactComplexText(s.z)}',
              style: theme.textTheme.titleMedium,
            ),
            SelectableText(
              s.inRoc
                  ? 'X(z) = ${exactComplexText(s.probeValue)}'
                  : s.onBoundary
                  ? 'No convergent transform at this boundary.'
                  : 'No convergent transform outside the ROC.',
              key: const ValueKey('z-transform-value'),
            ),
            Text('Finite window sum (k=${s.from}…${s.to})'),
            SelectableText(
              exactComplexText(s.partial),
              key: const ValueKey('z-transform-partial'),
            ),
            if (s.omitted != null) ...[
              const Text(
                'Exact omitted contribution = full transform − displayed-window sum',
              ),
              SelectableText(
                exactComplexText(s.omitted),
                key: const ValueKey('z-transform-omitted'),
              ),
            ] else
              const Text(
                'A finite window sum is not evidence of convergence of the infinite sequence.',
              ),
          ],
        ],
      ),
    );
  }
}

void _label(Canvas canvas, String text, Offset p, Color color, Size size) {
  final t = TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(color: color, fontSize: 11),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  t.paint(
    canvas,
    Offset(
      p.dx.clamp(0.0, math.max(0, size.width - t.width)),
      p.dy.clamp(0.0, math.max(0, size.height - t.height)),
    ),
  );
}

class _StemPainter extends CustomPainter {
  const _StemPainter(this.s, this.c);
  final ZTransformStudy s;
  final ColorScheme c;
  @override
  void paint(Canvas canvas, Size size) {
    final vals = s.samples.map((p) => zNumber(p.value)).toList(),
        abs = vals.fold(0.0, (v, x) => math.max(v, x.abs()));
    final mid = size.height / 2, dx = (size.width - 28) / (s.to - s.from);
    final axis = Paint()
      ..color = c.outline
      ..strokeWidth = 1;
    canvas.drawLine(Offset(8, mid), Offset(size.width - 8, mid), axis);
    for (var i = 0; i < vals.length; i++) {
      final index = s.from + i,
          x = 14 + i * dx,
          y = abs == 0 ? mid : mid - vals[i] / abs * (mid - 24);
      final line = Paint()
        ..color = (index == s.index ? c.tertiary : c.primary)
        ..strokeWidth = (index == s.index ? 3 : 1.5);
      canvas.drawLine(Offset(x, mid), Offset(x, y), line);
      canvas.drawCircle(Offset(x, y), index == s.index ? 4 : 2.5, line);
    }
    _label(canvas, '${s.from}', Offset(8, mid + 8), c.onSurface, size);
    _label(
      canvas,
      '${s.to}',
      Offset(size.width - 28, mid + 8),
      c.onSurface,
      size,
    );
    _label(
      canvas,
      'max |x| ≈ ${abs.toStringAsPrecision(4)}',
      const Offset(8, 4),
      c.onSurface,
      size,
    );
  }

  @override
  bool shouldRepaint(covariant _StemPainter old) => old.s != s || old.c != c;
}

class _RocPainter extends CustomPainter {
  const _RocPainter(this.s, this.c);
  final ZTransformStudy s;
  final ColorScheme c;
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2),
        r = s.radius == null ? 0.0 : zNumber(s.radius!);
    final zx = zNumber(s.z.real), zy = zNumber(s.z.imaginary);
    final extent =
        math.max(1.0, math.max(r, math.sqrt(zx * zx + zy * zy))) * 1.3;
    final scale = (math.min(size.width, size.height) / 2 - 12) / extent;
    final area = Offset.zero & size,
        shade = Paint()..color = c.primary.withValues(alpha: .16);
    final region = Path();
    if (s.finiteSupport) {
      region.addRect(area);
    } else if (s.roc == ZRocKind.exterior) {
      region.fillType = PathFillType.evenOdd;
      region.addRect(area);
      region.addOval(Rect.fromCircle(center: center, radius: r * scale));
    } else {
      region.addOval(Rect.fromCircle(center: center, radius: r * scale));
    }
    canvas.drawPath(region, shade);
    final axis = Paint()
      ..color = c.outline
      ..strokeWidth = 1;
    canvas.drawLine(Offset(0, center.dy), Offset(size.width, center.dy), axis);
    canvas.drawLine(Offset(center.dx, 0), Offset(center.dx, size.height), axis);
    canvas.drawCircle(
      center,
      scale,
      Paint()
        ..color = c.outline
        ..strokeWidth = 1
        ..style = PaintingStyle.stroke,
    );
    if (!s.finiteSupport) {
      final line = Paint()
        ..color = c.primary
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2;
      for (var i = 0; i < 48; i++) {
        canvas.drawArc(
          Rect.fromCircle(center: center, radius: r * scale),
          i * math.pi / 24,
          math.pi / 48,
          false,
          line,
        );
      }
    }
    if (!s.originIncluded) {
      canvas.drawCircle(center, 4, Paint()..color = c.surface);
      canvas.drawCircle(
        center,
        4,
        Paint()
          ..color = c.error
          ..style = PaintingStyle.stroke,
      );
    }
    canvas.drawCircle(
      center + Offset(zx * scale, -zy * scale),
      4,
      Paint()..color = s.inRoc ? c.tertiary : c.error,
    );
    _label(
      canvas,
      'Re',
      Offset(size.width - 22, center.dy + 5),
      c.onSurface,
      size,
    );
    _label(canvas, 'Im', Offset(center.dx + 4, 4), c.onSurface, size);
  }

  @override
  bool shouldRepaint(covariant _RocPainter old) => old.s != s || old.c != c;
}
