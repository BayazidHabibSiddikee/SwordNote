import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:swordnote/features/canvas/domain/ink_region_capture.dart';
import 'package:swordnote/providers/model_providers.dart';
import 'package:swordnote/services/model/models.dart';

import '../domain/handwriting_diagnostics.dart';

/// A small, repeatable, private phone check. These deliberately fixed
/// prompts are never passed to the recognizer; every first attempt counts.
class MathOcrBenchmarkScreen extends ConsumerStatefulWidget {
  const MathOcrBenchmarkScreen({super.key});
  static const prompts = ['x=2+3', 'F=mg', 'V=IR', 'p=mv', 'v=d/t', 'y=3x+2'];

  @override
  ConsumerState<MathOcrBenchmarkScreen> createState() =>
      _MathOcrBenchmarkScreenState();
}

class _MathOcrBenchmarkScreenState
    extends ConsumerState<MathOcrBenchmarkScreen> {
  final _rows =
      <
        ({
          String expected,
          List<String> candidates,
          int recognitionMicros,
          int? reviewMicros,
        })
      >[];
  final _ink = <List<InkSample>>[];
  final _draft = <InkSample>[];
  int? _pointer;
  bool _busy = false;
  bool _full = false;
  String? _message;

  bool get _done => _rows.length == MathOcrBenchmarkScreen.prompts.length;
  bool get _reviewing => _rows.isNotEmpty && _rows.length == _promptIndex + 1;
  int _promptIndex = 0;
  bool get _canWrite => !_busy && !_reviewing && !_done;

  bool _matches(String candidate, String expected) =>
      diagnosticNormalize(candidate) == diagnosticNormalize(expected);
  int get _top => _rows
      .where(
        (r) =>
            r.candidates.isNotEmpty && _matches(r.candidates.first, r.expected),
      )
      .length;
  int get _retained => _rows
      .where((r) => r.candidates.any((c) => _matches(c, r.expected)))
      .length;
  int get _declined => _rows.where((r) => r.candidates.isEmpty).length;

  int get _points => _ink.fold<int>(_draft.length, (n, s) => n + s.length);
  void _down(PointerDownEvent e) {
    if (!_canWrite || _pointer != null || _full) return;
    setState(() {
      _pointer = e.pointer;
      _draft.add(
        InkSample(
          e.localPosition.dx,
          e.localPosition.dy,
          DateTime.now().millisecondsSinceEpoch,
        ),
      );
    });
  }

  void _move(PointerMoveEvent e) {
    if (e.pointer != _pointer || !_canWrite) return;
    if (_points >= 3000) {
      setState(() => _full = true);
      return;
    }
    setState(() {
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      _draft.add(
        InkSample(
          e.localPosition.dx,
          e.localPosition.dy,
          timestamp < _draft.last.timestamp ? _draft.last.timestamp : timestamp,
        ),
      );
    });
  }

  void _finish(PointerEvent e, {required bool canceled}) {
    if (e.pointer != _pointer) return;
    setState(() {
      if (!canceled && _draft.isNotEmpty) _ink.add(List.unmodifiable(_draft));
      _draft.clear();
      _pointer = null;
      _full = _points >= 3000 || _ink.length >= 100;
    });
  }

  void _clear() {
    _ink.clear();
    _draft.clear();
    _pointer = null;
    _full = false;
    _message = null;
  }

  Future<void> _run() async {
    if (!_canWrite || _pointer != null || _ink.isEmpty) return;
    final tapWatch = Stopwatch()..start();
    late final InkRegionCapture capture;
    try {
      capture = InkRegionCapture.notebook(_ink);
    } on FormatException catch (e) {
      setState(() => _message = e.message);
      return;
    }
    final expected = MathOcrBenchmarkScreen.prompts[_promptIndex];
    setState(() {
      _busy = true;
      _message = null;
    });
    final watch = Stopwatch()..start();
    List<String> candidates = const [];
    try {
      final model = ref.read(modelServiceProvider);
      final result = await model.recognizeMathSymbols(
        capture.strokes,
        expanded: true,
        writingWidth: capture.writingArea.width,
        writingHeight: capture.writingArea.height,
      );
      if (result.error == null) {
        candidates = [result.text, ...result.alternatives]
            .where((s) => s.trim().isNotEmpty && s.length <= 160)
            .toSet()
            .take(5)
            .toList(growable: false);
      }
    } catch (_) {
      // Failed recognition counts as an attempted prompt with no candidate.
    } finally {
      watch.stop();
    }
    if (!mounted) return;
    setState(() {
      _rows.add((
        expected: expected,
        candidates: candidates,
        recognitionMicros: watch.elapsedMicroseconds,
        reviewMicros: null,
      ));
      _busy = false;
    });
    final index = _rows.length - 1;
    // This is completion of the first Flutter review frame, not a hardware
    // display measurement. Capture the elapsed time before rebuilding labels.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      tapWatch.stop();
      if (!mounted || index >= _rows.length) return;
      final row = _rows[index];
      setState(
        () => _rows[index] = (
          expected: row.expected,
          candidates: row.candidates,
          recognitionMicros: row.recognitionMicros,
          reviewMicros: tapWatch.elapsedMicroseconds,
        ),
      );
    });
  }

  String _ms(int micros) => (micros / 1000).toStringAsFixed(1);

  String get _summary => [
    'SwordNote expanded math OCR timing and recognition check',
    'Platform: ${kIsWeb ? 'web' : defaultTargetPlatform.name} · ${kReleaseMode
        ? 'release'
        : kProfileMode
        ? 'profile'
        : 'debug'} · first attempt includes model/worker startup',
    'Attempts: ${_rows.length}/${MathOcrBenchmarkScreen.prompts.length}',
    'Top exact match: $_top/${_rows.length}',
    'Any candidate exact match: $_retained/${_rows.length}',
    'No candidate: $_declined',
    for (final row in _rows)
      '${row.expected} | ${row.candidates.isEmpty ? 'declined' : row.candidates.join(' | ')} | recognition ${_ms(row.recognitionMicros)} ms | review frame ${row.reviewMicros == null ? 'pending' : '${_ms(row.reviewMicros!)} ms'}',
    'Fixed diagnostic prompts; not a general accuracy estimate. No raw handwriting included.',
  ].join('\n');

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Test math OCR')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Write only the displayed practice equation. This check uses the expanded offline math model and does not save or upload handwriting.',
          ),
          const SizedBox(height: 12),
          Text('Top exact match: $_top/${_rows.length}'),
          Text('Any retained candidate: $_retained/${_rows.length}'),
          Text('No candidate: $_declined'),
          const SizedBox(height: 12),
          if (!_done || _reviewing) ...[
            Text(
              'Prompt ${_promptIndex + 1}/${MathOcrBenchmarkScreen.prompts.length}',
            ),
            Text(
              MathOcrBenchmarkScreen.prompts[_promptIndex],
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const Text(
              'Separate characters slightly. Check the result before continuing.',
            ),
            const SizedBox(height: 8),
            Container(
              decoration: BoxDecoration(
                color: const Color(0xff111d2f),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xff526276)),
              ),
              clipBehavior: Clip.hardEdge,
              child: GestureDetector(
                // Claim drawing gestures instead of scrolling the enclosing page.
                onPanUpdate: (_) {},
                behavior: HitTestBehavior.opaque,
                child: Listener(
                  key: const ValueKey('math-benchmark-pad'),
                  behavior: HitTestBehavior.opaque,
                  onPointerDown: _down,
                  onPointerMove: _move,
                  onPointerUp: (e) => _finish(e, canceled: false),
                  onPointerCancel: (e) => _finish(e, canceled: true),
                  child: SizedBox(
                    height: 164,
                    child: CustomPaint(
                      painter: _MathPracticePainter([
                        for (final stroke in _ink) List<InkSample>.of(stroke),
                        if (_draft.isNotEmpty) List<InkSample>.of(_draft),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
            if (_full)
              const Text(
                'Writing limit reached. Clear or test the current sample.',
              ),
            if (_message != null) Text(_message!),
            const SizedBox(height: 8),
            if (_reviewing) ...[
              Text(
                _rows.last.candidates.isEmpty
                    ? 'No candidate returned.'
                    : 'Top candidate: ${_rows.last.candidates.first}',
              ),
              for (final alternative in _rows.last.candidates.skip(1))
                Text('Alternative: $alternative'),
              Text(
                'Recognition: ${_ms(_rows.last.recognitionMicros)} ms · ${_rows.last.candidates.isNotEmpty && _matches(_rows.last.candidates.first, _rows.last.expected) ? 'Exact top match' : 'Top match not exact'}',
              ),
              Text(
                _rows.last.reviewMicros == null
                    ? 'Review frame: measuring…'
                    : 'Tap to review frame: ${_ms(_rows.last.reviewMicros!)} ms',
                key: const ValueKey('math-benchmark-review-time'),
              ),
              if (!_done)
                FilledButton(
                  onPressed: () => setState(() {
                    _promptIndex++;
                    _clear();
                  }),
                  child: const Text('Next sample'),
                )
              else
                const Text('All six prompts attempted.'),
            ] else
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _busy || _pointer != null
                          ? null
                          : () => setState(_clear),
                      child: const Text('Clear ink'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton(
                      key: const ValueKey('math-benchmark-run'),
                      onPressed: _busy || _ink.isEmpty || _pointer != null
                          ? null
                          : _run,
                      child: Text(_busy ? 'Checking…' : 'Test writing'),
                    ),
                  ),
                ],
              ),
          ],
          const SizedBox(height: 12),
          if (_rows.isNotEmpty)
            OutlinedButton.icon(
              onPressed: _busy
                  ? null
                  : () async {
                      await Clipboard.setData(ClipboardData(text: _summary));
                      if (context.mounted)
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Summary copied. No raw handwriting included.',
                            ),
                          ),
                        );
                    },
              icon: const Icon(Icons.copy),
              label: const Text('Copy test summary'),
            ),
          const Text(
            'Counts use exact case-sensitive notation (whitespace and common operator notation normalized). Results stay in memory until you leave.',
          ),
        ],
      ),
    ),
  );
}

class _MathPracticePainter extends CustomPainter {
  const _MathPracticePainter(this.ink);
  final List<List<InkSample>> ink;
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xff87dcff)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    for (final stroke in ink) {
      if (stroke.isEmpty) continue;
      if (stroke.length == 1) {
        canvas.drawCircle(Offset(stroke.first.x, stroke.first.y), 1.5, paint);
      } else {
        for (var i = 1; i < stroke.length; i++) {
          canvas.drawLine(
            Offset(stroke[i - 1].x, stroke[i - 1].y),
            Offset(stroke[i].x, stroke[i].y),
            paint,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(_MathPracticePainter oldDelegate) => true;
}
