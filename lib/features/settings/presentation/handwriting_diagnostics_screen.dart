import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/platform/platform_capabilities.dart';

import 'package:swordnote/providers/model_providers.dart';
import 'package:swordnote/features/canvas/domain/ink_region_capture.dart';
import 'package:swordnote/services/model/models.dart';

import '../data/diagnostic_files.dart';
import '../domain/handwriting_diagnostics.dart';

class HandwritingDiagnosticsScreen extends ConsumerStatefulWidget {
  const HandwritingDiagnosticsScreen({super.key});
  @override
  ConsumerState<HandwritingDiagnosticsScreen> createState() =>
      _HandwritingDiagnosticsScreenState();
}

class _HandwritingDiagnosticsScreenState
    extends ConsumerState<HandwritingDiagnosticsScreen> {
  DiagnosticSession _session = DiagnosticSession();
  final List<List<InkSample>> _strokes = [];
  final List<InkSample> _draft = [];
  int _writer = 1, _promptIndex = 0;
  int? _pointer;
  bool _offlineConfirmed = false,
      _busy = false,
      _fileBusy = false,
      _selecting = false;
  bool _unsaved = false, _allowLeave = false, _leaveDialog = false;
  Rect? _region;
  Offset? _selectionStart;
  String _inkId = diagnosticInkId();
  String? _message;
  DiagnosticPrompt get _prompt => DiagnosticPrompt.all[_promptIndex];
  DiagnosticRun? get _whole => _session.run(_writer, _prompt, 'whole-page');
  bool get _frozen => _whole != null;
  bool get _native => PlatformCapabilities.current().nativeDigitalInk;
  bool get _locked => _busy || _fileBusy || _pointer != null;
  bool get _canRun =>
      _native && _offlineConfirmed && !_locked && _strokes.isNotEmpty;

  void _resetInk() {
    _pointer = null;
    _draft.clear();
    _strokes.clear();
    _region = null;
    _selectionStart = null;
    _selecting = false;
    _message = null;
    _inkId = diagnosticInkId();
  }

  void _changeCase(int writer, int prompt) {
    if (_locked) return;
    setState(() {
      _resetInk();
      _writer = writer;
      _promptIndex = prompt;
    });
  }

  Offset _point(Offset position, Size size) => Offset(
    (position.dx / size.width * 320).clamp(0, 320).toDouble(),
    (position.dy / size.height * 180).clamp(0, 180).toDouble(),
  );

  bool get _canDraw => !_busy && !_fileBusy && (!_frozen || _selecting);
  void _down(PointerDownEvent event, Size size) {
    if (!_canDraw || _pointer != null) return;
    if (!_selecting &&
        (_strokes.length >= 100 ||
            _strokes.fold<int>(0, (n, s) => n + s.length) >= 5000)) {
      setState(
        () =>
            _message = 'Sample is full. Clear it or recognize what you wrote.',
      );
      return;
    }
    setState(() {
      _pointer = event.pointer;
      final point = _point(event.localPosition, size);
      if (_selecting) {
        _selectionStart = point;
        _region = Rect.fromPoints(point, point);
      } else {
        _draft.add(
          InkSample(point.dx, point.dy, DateTime.now().millisecondsSinceEpoch),
        );
      }
    });
  }

  void _move(PointerMoveEvent event, Size size) {
    if (event.pointer != _pointer) return;
    final point = _point(event.localPosition, size);
    setState(() {
      if (_selectionStart != null) {
        _region = Rect.fromPoints(_selectionStart!, point);
      } else if (_draft.isNotEmpty &&
          _strokes.fold<int>(_draft.length, (n, s) => n + s.length) < 5000) {
        _draft.add(
          InkSample(
            point.dx,
            point.dy,
            math.max(
              DateTime.now().millisecondsSinceEpoch,
              _draft.last.timestamp + 1,
            ),
          ),
        );
      }
    });
  }

  void _finish(PointerEvent event, {required bool canceled}) {
    if (event.pointer != _pointer) return;
    setState(() {
      _pointer = null;
      if (_selectionStart != null) {
        if (canceled || _region!.width < 5 || _region!.height < 5)
          _region = null;
        _selectionStart = null;
      } else if (!canceled && _draft.isNotEmpty) {
        _strokes.add(List.unmodifiable(_draft));
      }
      _draft.clear();
    });
  }

  Future<void> _recognize(String scope) async {
    if (!_canRun ||
        (scope == 'whole-page' && _frozen) ||
        (scope == 'selected-line' &&
            (!_selecting || _region == null || _whole?.inkId != _inkId)))
      return;
    late final InkRegionCapture capture;
    try {
      capture = diagnosticCapture(
        _strokes,
        region: scope == 'selected-line' ? _region : null,
      );
    } on FormatException catch (e) {
      setState(() => _message = e.message);
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    final watch = Stopwatch()..start();
    var status = 'failed';
    var candidates = <String>[];
    try {
      final model = ref.read(modelServiceProvider);
      if (!await model.isModelReady()) {
        status = 'unavailable';
      } else {
        final result = await model.recognizeContent(
          capture.strokes,
          writingWidth: capture.writingArea.width,
          writingHeight: capture.writingArea.height,
        );
        if (result.error == null) {
          candidates = [result.text, ...result.alternatives]
              .where((c) => c.trim().isNotEmpty && c.length <= 12000)
              .toSet()
              .take(5)
              .toList();
        }
        status = candidates.isNotEmpty
            ? 'ok'
            : result.error?.contains('unavailable') == true
            ? 'unavailable'
            : result.error == null || result.error!.startsWith('No usable')
            ? 'no-candidate'
            : 'failed';
      }
    } catch (_) {
      status = 'failed';
      candidates = [];
    }
    watch.stop();
    if (!mounted) return;
    setState(() {
      _session.record(
        _writer,
        _prompt,
        scope,
        DiagnosticRun(
          inkId: _inkId,
          device: defaultTargetPlatform == TargetPlatform.android
              ? 'Android (user-confirmed offline)'
              : 'iOS (user-confirmed offline)',
          build: 'SwordNote 1.0.0+1 diagnostics-stage52',
          elapsedMs: watch.elapsedMilliseconds,
          status: status,
          candidates: candidates,
        ),
      );
      _busy = false;
      _unsaved = true;
    });
  }

  Future<void> _export() async {
    if (_locked ||
        _session.count == 0 ||
        !ref.read(diagnosticFilesProvider).canUseFiles)
      return;
    final json = _session.exportJson();
    final dialogWidth = math.max(
      0.0,
      math.min(440.0, MediaQuery.sizeOf(context).width - 80),
    );
    final approved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        scrollable: true,
        title: const Text('Review diagnostics export'),
        content: SizedBox(
          width: dialogWidth,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${_session.count} measured runs. Remaining rows stay pending. Includes candidate text, timing, anonymous writer slot and platform. No note content or raw ink.',
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 220,
                child: SingleChildScrollView(child: SelectableText(json)),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Save JSON'),
          ),
        ],
      ),
    );
    if (approved != true || !mounted) return;
    setState(() => _fileBusy = true);
    try {
      final saved = await ref.read(diagnosticFilesProvider).save(json);
      if (mounted)
        setState(() {
          if (saved) _unsaved = false;
          _message = saved
              ? 'Diagnostic JSON saved.'
              : 'Export canceled; results retained.';
        });
    } catch (_) {
      if (mounted)
        setState(
          () => _message = 'Could not save JSON. Results retained; try again.',
        );
    } finally {
      if (mounted) setState(() => _fileBusy = false);
    }
  }

  Future<void> _import() async {
    if (_locked || !ref.read(diagnosticFilesProvider).canUseFiles) return;
    setState(() {
      _fileBusy = true;
      _message = null;
    });
    try {
      final incoming = await ref.read(diagnosticFilesProvider).chooseAndRead();
      if (!mounted || incoming == null) return;
      final summary = incoming.summarize();
      final accepted = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Reopen diagnostic results?'),
          content: Text(
            'The file reports ${summary.measured} of 30 runs. '
            'These are imported claims, not independently verified measurements. '
            'Opening replaces the current session and drawing. The original file is unchanged.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Open results'),
            ),
          ],
        ),
      );
      if (accepted != true || !mounted) return;
      setState(() {
        _session = incoming;
        _resetInk();
        _offlineConfirmed = false;
        _unsaved = false;
        _message = 'Reported diagnostic results reopened. No raw ink is stored in the file.';
      });
    } on FormatException {
      if (mounted)
        setState(
          () => _message = 'Invalid or incompatible diagnostics JSON. Current results were not changed.',
        );
    } catch (_) {
      if (mounted)
        setState(
          () => _message = 'Could not read diagnostics file. Current results were not changed.',
        );
    } finally {
      if (mounted) setState(() => _fileBusy = false);
    }
  }

  Widget _scopeSummary(
    String title,
    DiagnosticScopeSummary scope,
    int planned,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '$title: ${scope.measured} / $planned runs',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        if (scope.measured == 0)
          const Text('No reported runs yet.')
        else ...[
          Text('Top candidate match: ${scope.top} / ${scope.measured}'),
          Text(
            'Any retained candidate match: ${scope.retained} / ${scope.measured}',
          ),
          Text(
            'Unavailable: ${scope.unavailable} · Failed: ${scope.failed} · No candidate: ${scope.noCandidate}',
          ),
          Text(
            'Correction needed: ${scope.correctNeeded} · Not checked: ${scope.correctionUnknown}',
          ),
        ],
      ],
    ),
  );

  Widget _summary(DiagnosticSummary summary) => Card(
    child: ExpansionTile(
      title: const Text('Results summary'),
      subtitle: Text(
        '${summary.measured} reported runs · ${summary.pending} pending',
      ),
      childrenPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      expandedCrossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Counts use the expected equation with narrow notation normalization. Failures count as attempts; pending runs do not. These are diagnostic results, not a general accuracy estimate.',
        ),
        const SizedBox(height: 12),
        _scopeSummary('Whole sample', summary.whole, 24),
        _scopeSummary('Selected equation', summary.selected, 6),
        Text('Complete pairs: ${summary.pairs} / 6'),
        if (summary.pairs > 0)
          Text(
            'Top candidate recovered: ${summary.improved} · Lost: ${summary.lost}',
          ),
      ],
    ),
  );

  Future<void> _confirmLeave() async {
    if (_leaveDialog || !mounted) return;
    _leaveDialog = true;
    final discard = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Leave unsaved results?'),
        content: const Text(
          'Export your results before leaving if you want to reopen them later.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep working'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Discard and leave'),
          ),
        ],
      ),
    );
    _leaveDialog = false;
    if (discard != true || !mounted) return;
    setState(() => _allowLeave = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).pop();
    });
  }

  void _setCorrection(DiagnosticRun run, bool? value) => setState(() {
    if (run.correctionNeeded != value) _unsaved = true;
    run.correctionNeeded = value;
  });

  Widget _result(String scope, DiagnosticRun run) => Card(
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            scope == 'whole-page' ? 'Whole sample' : 'Selected equation',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          Text('Status: ${run.status} · ${run.elapsedMs} ms'),
          Text('Reported build: ${run.build}'),
          if (run.visualCheck != 'not-attempted')
            Text(
              'Reported visualization: ${run.visualCheck} ${run.visualEvidence}',
            ),
          if (run.candidates.isEmpty)
            const Text(
              'No candidate. Set up the local model in Settings if unavailable.',
            ),
          for (var i = 0; i < run.candidates.length; i++)
            SelectableText('${i + 1}. ${run.candidates[i]}'),
          if (run.candidates.isNotEmpty)
            Text(
              diagnosticLineMatches(run.candidates.first, _prompt.expected)
                  ? 'Top candidate contains the expected equation (notation normalized).'
                  : 'Top candidate does not contain the expected equation. Review alternatives or correct manually.',
            ),
          const Text('Did you need to correct the recognized equation?'),
          Wrap(
            spacing: 8,
            children: [
              ChoiceChip(
                label: const Text('Yes'),
                selected: run.correctionNeeded == true,
                onSelected: _locked
                    ? null
                    : (v) => _setCorrection(run, v ? true : null),
              ),
              ChoiceChip(
                label: const Text('No'),
                selected: run.correctionNeeded == false,
                onSelected: _locked
                    ? null
                    : (v) => _setCorrection(run, v ? false : null),
              ),
              ChoiceChip(
                label: const Text('Not checked'),
                selected: run.correctionNeeded == null,
                onSelected: _locked ? null : (_) => _setCorrection(run, null),
              ),
            ],
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final selected = _session.run(_writer, _prompt, 'selected-line');
    final filesAvailable = ref.watch(diagnosticFilesProvider).canUseFiles;
    return PopScope(
      canPop: _allowLeave || !_unsaved || _session.count == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave();
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Handwriting diagnostics')),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Measure, don’t guess',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const Text(
                'Use only the invented test prompts, not personal notes. Results stay in this screen until you explicitly export. Reopen a saved JSON file to review or continue; leaving discards unsaved results. These are diagnostic samples, not a general accuracy estimate.',
              ),
              if (!_native)
                const Text(
                  'Native recognition measurements require Android or iOS.',
                ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  'I have set up the model and disconnected internet access.',
                ),
                subtitle: const Text(
                  'Offline status is your confirmation, not a network probe. No model download is initiated here.',
                ),
                value: _offlineConfirmed,
                onChanged: _native && !_locked
                    ? (v) => setState(() => _offlineConfirmed = v == true)
                    : null,
              ),
              _summary(_session.summarize()),
              if (_unsaved && _session.count > 0)
                const Text('Unsaved result changes. Export before leaving.'),
              OutlinedButton(
                onPressed: filesAvailable && !_locked ? _import : null,
                child: const Text('Reopen saved results'),
              ),
              DropdownButtonFormField<int>(
                initialValue: _writer,
                decoration: const InputDecoration(
                  labelText: 'Anonymous writer slot',
                ),
                items: [
                  for (var i = 1; i <= 3; i++)
                    DropdownMenuItem(value: i, child: Text('Writer $i')),
                ],
                onChanged: _locked
                    ? null
                    : (i) {
                        if (i != null) _changeCase(i, _promptIndex);
                      },
              ),
              DropdownButtonFormField<int>(
                initialValue: _promptIndex,
                decoration: const InputDecoration(labelText: 'Test prompt'),
                items: [
                  for (var i = 0; i < DiagnosticPrompt.all.length; i++)
                    DropdownMenuItem(
                      value: i,
                      child: Text('${i + 1}. ${DiagnosticPrompt.all[i].id}'),
                    ),
                ],
                onChanged: _locked
                    ? null
                    : (i) {
                        if (i != null) _changeCase(_writer, i);
                      },
              ),
              const SizedBox(height: 12),
              Text(
                _prompt.expected,
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              Text(_prompt.instruction),
              const SizedBox(height: 8),
              if (_frozen && _strokes.isEmpty)
                const Text(
                  'This case has a reported result but no original drawing in memory. Restart to capture a new sample and replace its results.',
                ),
              Text(
                _selecting
                    ? 'Drag a rectangle around the complete equation.'
                    : _frozen
                    ? _strokes.isEmpty
                          ? 'Saved result only; original ink is not stored.'
                          : 'Sample frozen so paired results use identical ink.'
                    : 'Write here using your finger or pen.',
              ),
              AspectRatio(
                aspectRatio: 320 / 180,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final size = constraints.biggest;
                    return GestureDetector(
                      onPanUpdate: (_) {},
                      child: Listener(
                        key: const ValueKey('diagnostic-ink'),
                        behavior: HitTestBehavior.opaque,
                        onPointerDown: (e) => _down(e, size),
                        onPointerMove: (e) => _move(e, size),
                        onPointerUp: (e) => _finish(e, canceled: false),
                        onPointerCancel: (e) => _finish(e, canceled: true),
                        child: CustomPaint(
                          painter: _DiagnosticPainter([
                            ..._strokes,
                            _draft,
                          ], _region),
                          size: size,
                        ),
                      ),
                    );
                  },
                ),
              ),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  OutlinedButton(
                    onPressed: _locked
                        ? null
                        : () => setState(() {
                            if (_frozen) _unsaved = true;
                            _session.clearCase(_writer, _prompt);
                            _resetInk();
                          }),
                    child: Text(
                      _frozen ? 'Restart case (replace results)' : 'Clear ink',
                    ),
                  ),
                  FilledButton(
                    onPressed: _canRun && !_frozen
                        ? () => _recognize('whole-page')
                        : null,
                    child: const Text('Recognize whole sample'),
                  ),
                  if (_prompt.paired && _frozen && _strokes.isNotEmpty)
                    OutlinedButton(
                      onPressed: _locked
                          ? null
                          : () => setState(() {
                              _selecting = true;
                              _region = null;
                            }),
                      child: const Text('Select equation'),
                    ),
                  if (_selecting)
                    FilledButton(
                      onPressed: _canRun && _region != null
                          ? () => _recognize('selected-line')
                          : null,
                      child: const Text('Recognize selection'),
                    ),
                ],
              ),
              if (_busy) const LinearProgressIndicator(),
              if (_whole != null) _result('whole-page', _whole!),
              if (selected != null) _result('selected-line', selected),
              if (_message != null) Text(_message!),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: filesAvailable && !_locked && _session.count > 0
                    ? _export
                    : null,
                child: const Text('Review & export JSON'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DiagnosticPainter extends CustomPainter {
  _DiagnosticPainter(this.strokes, this.region);
  final List<List<InkSample>> strokes;
  final Rect? region;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.drawColor(const Color(0xFFF6F8FC), BlendMode.src);
    canvas.scale(size.width / 320, size.height / 180);
    final pen = Paint()
      ..color = const Color(0xFF172238)
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;
    for (final stroke in strokes) {
      if (stroke.isEmpty) continue;
      if (stroke.length == 1)
        canvas.drawCircle(Offset(stroke.first.x, stroke.first.y), 1.5, pen);
      for (var i = 1; i < stroke.length; i++) {
        canvas.drawLine(
          Offset(stroke[i - 1].x, stroke[i - 1].y),
          Offset(stroke[i].x, stroke[i].y),
          pen,
        );
      }
    }
    if (region != null) {
      canvas.drawRect(region!, Paint()..color = const Color(0x223B82F6));
      canvas.drawRect(
        region!,
        Paint()
          ..color = const Color(0xFF2563EB)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _DiagnosticPainter oldDelegate) => true;
}
