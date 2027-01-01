import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/ink_training_files.dart';
import '../domain/ink_training.dart';

class InkTrainingScreen extends ConsumerStatefulWidget {
  const InkTrainingScreen({super.key});
  @override
  ConsumerState<InkTrainingScreen> createState() => _InkTrainingScreenState();
}

class _InkTrainingScreenState extends ConsumerState<InkTrainingScreen> {
  final _writer = TextEditingController(text: newInkTrainingId());
  final _label = TextEditingController();
  final _samples = <InkTrainingSample>[];
  final _strokes = <List<TrainingInkPoint>>[];
  final _draft = <TrainingInkPoint>[];
  final _clock = Stopwatch();
  InkPrompt _prompt = InkPrompt.all.first;
  InkScript? _script;
  bool _consented = false,
      _reviewed = false,
      _busy = false,
      _dirty = false,
      _allowLeave = false,
      _leaveDialog = false;
  int? _pointer;
  String? _message;
  int get _savedPoints => _samples.fold(0, (sum, s) => sum + s.pointCount);
  int get _inkPoints =>
      _strokes.fold(_draft.length, (sum, s) => sum + s.length);
  bool get _hasDraft =>
      _strokes.isNotEmpty || _draft.isNotEmpty || _label.text.isNotEmpty;
  bool get _locked => _busy || _pointer != null;
  bool get _canDraw =>
      _consented &&
      !_busy &&
      validInkTrainingId(_writer.text) &&
      _samples.length < 20 &&
      _savedPoints < 50000;
  bool get _canAdd =>
      _canDraw &&
      !_locked &&
      _reviewed &&
      _script != null &&
      validInkTranscription(_label.text) &&
      _strokes.isNotEmpty &&
      _inkPoints + _savedPoints <= 50000;
  @override
  void dispose() {
    _clock.stop();
    _label.dispose();
    _writer.dispose();
    super.dispose();
  }

  void _clearDraft() {
    _clock.stop();
    _clock.reset();
    _strokes.clear();
    _draft.clear();
    _pointer = null;
    _label.clear();
    _reviewed = false;
    _script = null;
  }

  void _consent(bool enabled) {
    if (_locked) return;
    setState(() {
      _consented = enabled;
      if (!enabled) {
        _clearDraft();
        _samples.clear();
        _dirty = false;
        _writer.text = newInkTrainingId();
        _message = 'In-memory samples discarded. Previously exported files are not changed.';
      } else {
        _message = null;
      }
    });
  }

  TrainingInkPoint? _point(Offset p, Size size) {
    if (!size.width.isFinite ||
        !size.height.isFinite ||
        size.width <= 0 ||
        size.height <= 0 ||
        p.dx < 0 ||
        p.dy < 0 ||
        p.dx > size.width ||
        p.dy > size.height ||
        _clock.elapsedMilliseconds > 600000)
      return null;
    return TrainingInkPoint(
      p.dx / size.width * 320,
      p.dy / size.height * 180,
      _clock.elapsedMilliseconds,
    );
  }

  void _down(PointerDownEvent e, Size size) {
    if (!_canDraw || _pointer != null) return;
    if (_strokes.length >= 100 ||
        _inkPoints >= 5000 ||
        _inkPoints + _savedPoints >= 50000) {
      setState(
        () =>
            _message = 'Sample or batch limit reached. Add or clear the draft.',
      );
      return;
    }
    if (!_clock.isRunning) _clock.start();
    final point = _point(e.localPosition, size);
    if (point == null) {
      setState(() => _message = 'Start a new sample inside the writing area.');
      return;
    }
    setState(() {
      _pointer = e.pointer;
      _reviewed = false;
      _draft.add(point);
      _message = null;
    });
  }

  void _move(PointerMoveEvent e, Size size) {
    if (e.pointer != _pointer || _draft.isEmpty) return;
    final point = _point(e.localPosition, size);
    setState(() {
      if (point == null ||
          _inkPoints >= 5000 ||
          _savedPoints + _inkPoints >= 50000) {
        _draft.clear();
        _message = 'Stroke canceled: outside the writing area or sample limit reached.';
      } else {
        _draft.add(point);
      }
    });
  }

  void _finish(PointerEvent e, Size size, {required bool canceled}) {
    if (e.pointer != _pointer) return;
    setState(() {
      _pointer = null;
      if (!canceled && _draft.isNotEmpty) {
        final point = _point(e.localPosition, size);
        if (point != null) {
          final last = _draft.last;
          if (last.x != point.x || last.y != point.y) {
            if (_inkPoints < 5000 && _inkPoints + _savedPoints < 50000) {
              _draft.add(point);
            } else {
              _draft.clear();
              _message = 'Stroke canceled: sample limit reached.';
            }
          }
          if (_draft.isNotEmpty) _strokes.add(List.unmodifiable(_draft));
        } else {
          _message = 'Stroke canceled: outside the writing area or time limit.';
        }
      }
      _draft.clear();
    });
  }

  void _add() {
    if (!_canAdd) return;
    try {
      final sample = InkTrainingSample.capture(
        id: newInkTrainingId(),
        promptId: _prompt.id,
        script: _script!,
        transcription: _label.text,
        strokes: _strokes,
      );
      final checked = InkTrainingBatch(
        writerId: _writer.text,
        samples: [..._samples, sample],
      );
      setState(() {
        _samples.add(checked.samples.last);
        _clearDraft();
        _dirty = true;
        _message = 'Reviewed sample added locally.';
      });
    } on FormatException catch (e) {
      setState(() => _message = e.message);
    }
  }

  Future<void> _export() async {
    final files = ref.read(inkTrainingFilesProvider);
    if (!_consented || _locked || _samples.isEmpty || !files.available) return;
    final batch = InkTrainingBatch(writerId: _writer.text, samples: _samples);
    final json = batch.encode();
    final dialogSize = MediaQuery.sizeOf(context);
    setState(() => _busy = true);
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        scrollable: true,
        title: const Text('Review private ink export'),
        content: SizedBox(
          width: math.max(0.0, math.min(420.0, dialogSize.width - 80)),
          height: math.max(160.0, math.min(350.0, dialogSize.height - 200)),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '${batch.samples.length} reviewed samples · ${batch.pointCount} points',
                ),
                const Text(
                  'This file contains the original stroke shapes and relative times, random writer code, selected script, practice prompt and your exact transcription. Raw handwriting can identify you. Choose a private location; no upload is performed by SwordNote.',
                ),
                const SizedBox(height: 8),
                SelectableText('Writer code: ${batch.writerId}'),
                for (final sample in batch.samples) ...[
                  const Divider(),
                  Text('${sample.script.label} · ${sample.transcription}'),
                  Text(
                    '${sample.strokes.length} strokes, ${sample.pointCount} points',
                  ),
                  AspectRatio(
                    aspectRatio: 320 / 180,
                    child: CustomPaint(
                      painter: _InkTrainingPainter(sample.strokes),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Save private JSON'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (accepted != true) {
      setState(() => _busy = false);
      return;
    }
    try {
      final saved = await files.save(json);
      if (mounted)
        setState(() {
          if (saved) _dirty = false;
          _message = saved
              ? 'Private JSON saved. Keep it outside public repositories.'
              : 'Export canceled; samples retained.';
        });
    } catch (_) {
      if (mounted)
        setState(
          () => _message = 'Could not save private JSON. Samples retained.',
        );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _leave() async {
    if (_busy || _leaveDialog || !mounted) return;
    _leaveDialog = true;
    final discard = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Leave sample collection?'),
        content: const Text(
          'Unexported samples and the current draft will be discarded. Previously exported files remain unchanged.',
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

  @override
  Widget build(BuildContext context) {
    final filesAvailable = ref.watch(inkTrainingFilesProvider).available;
    return PopScope(
      canPop: _allowLeave || (!_busy && !_dirty && !_hasDraft),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Private handwriting samples')),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Collect, review, export',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const Text(
                'Optional collection for future handwriting research. Use only your own invented practice work, not names, signatures, private notes, or other people’s writing. This is separate from recognizer diagnostics; no recognition, network calls, training or background saving happen here.',
              ),
              CheckboxListTile(
                key: const ValueKey('ink-training-consent'),
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  'I am an adult volunteer, and I agree to collect my own practice handwriting locally.',
                ),
                subtitle: const Text(
                  'Raw handwriting may be identifying. You choose whether and where to export it. Uncheck to discard all in-memory samples; exported files are unchanged.',
                ),
                value: _consented,
                onChanged: _locked ? null : (v) => _consent(v == true),
              ),
              if (!_consented)
                const Text('No handwriting is collected until you opt in.')
              else ...[
                TextField(
                  key: const ValueKey('ink-training-writer'),
                  controller: _writer,
                  enabled: !_locked && _samples.isEmpty && !_hasDraft,
                  decoration: const InputDecoration(
                    labelText: 'Random writer code',
                    helperText: 'Reuse the same code for the same volunteer.',
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (_) => setState(() {}),
                  maxLength: 32,
                ),
                const Text(
                  'Never use a name, email or student ID. Keep this random code privately for future batches from the same person. Use a different code for each different writer.',
                ),
                if (!validInkTrainingId(_writer.text))
                  const Text(
                    'Use a 32-character lowercase hexadecimal random writer code.',
                  ),
                const SizedBox(height: 12),
                DropdownButtonFormField<InkPrompt>(
                  key: const ValueKey('ink-training-prompt'),
                  initialValue: _prompt,
                  decoration: const InputDecoration(
                    labelText: 'Practice prompt',
                    border: OutlineInputBorder(),
                  ),
                  isExpanded: true,
                  items: [
                    for (final p in InkPrompt.all)
                      DropdownMenuItem(value: p, child: Text(p.text)),
                  ],
                  onChanged: _locked || _hasDraft
                      ? null
                      : (p) {
                          if (p != null) setState(() => _prompt = p);
                        },
                ),
                const SizedBox(height: 8),
                Text(
                  _prompt.text,
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const Text(
                  'Copy the practice text using your finger or pen. Keep every stroke inside the writing box.',
                ),
                AspectRatio(
                  aspectRatio: 320 / 180,
                  child: LayoutBuilder(
                    builder: (context, c) {
                      final size = c.biggest;
                      return GestureDetector(
                        onPanUpdate: (_) {},
                        child: Listener(
                          key: const ValueKey('ink-training-canvas'),
                          behavior: HitTestBehavior.opaque,
                          onPointerDown: (e) => _down(e, size),
                          onPointerMove: (e) => _move(e, size),
                          onPointerUp: (e) => _finish(e, size, canceled: false),
                          onPointerCancel: (e) =>
                              _finish(e, size, canceled: true),
                          child: CustomPaint(
                            painter: _InkTrainingPainter([..._strokes, _draft]),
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
                      onPressed: _locked || _strokes.isEmpty
                          ? null
                          : () => setState(() {
                              _strokes.removeLast();
                              _reviewed = false;
                            }),
                      child: const Text('Undo stroke'),
                    ),
                    OutlinedButton(
                      onPressed: _locked || (!_hasDraft && _script == null)
                          ? null
                          : () => setState(_clearDraft),
                      child: const Text('Clear draft'),
                    ),
                  ],
                ),
                Text(
                  '${_strokes.length} completed strokes · ${_inkPoints} points',
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<InkScript>(
                  key: ValueKey(
                    'ink-training-script-${_script?.name ?? 'unset'}',
                  ),
                  initialValue: _script,
                  decoration: const InputDecoration(
                    labelText: 'Actual script in this sample',
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    for (final s in InkScript.values)
                      DropdownMenuItem(value: s, child: Text(s.label)),
                  ],
                  onChanged: _locked
                      ? null
                      : (s) => setState(() {
                          _script = s;
                          _reviewed = false;
                        }),
                ),
                const SizedBox(height: 8),
                TextField(
                  key: const ValueKey('ink-training-label'),
                  controller: _label,
                  enabled: !_locked,
                  decoration: const InputDecoration(
                    labelText: 'Exact transcription of my writing',
                    helperText: 'Preserve signs, digits and spelling.',
                    border: OutlineInputBorder(),
                  ),
                  maxLength: 256,
                  onChanged: (_) => setState(() => _reviewed = false),
                ),
                CheckboxListTile(
                  key: const ValueKey('ink-training-reviewed'),
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'I reviewed the transcript against the original ink.',
                  ),
                  value: _reviewed,
                  onChanged:
                      _locked ||
                          _strokes.isEmpty ||
                          _script == null ||
                          !validInkTranscription(_label.text)
                      ? null
                      : (v) => setState(() => _reviewed = v == true),
                ),
                FilledButton(
                  key: const ValueKey('ink-training-add'),
                  onPressed: _canAdd ? _add : null,
                  child: const Text('Add reviewed sample'),
                ),
                const SizedBox(height: 12),
                Text(
                  'This writer: ${_samples.length} / 20 samples · ${_savedPoints} / 50000 points',
                  key: const ValueKey('ink-training-count'),
                ),
                for (final s in _samples)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(s.transcription),
                    subtitle: Text(
                      '${s.script.label} · ${s.strokes.length} strokes',
                    ),
                    trailing: IconButton(
                      tooltip: 'Remove sample',
                      onPressed: _locked
                          ? null
                          : () => setState(() {
                              _samples.remove(s);
                              _dirty = true;
                            }),
                      icon: const Icon(Icons.delete_outline),
                    ),
                  ),
                if (_dirty) const Text('In-memory samples are not saved yet.'),
                if (!filesAvailable)
                  const Text('File export is unavailable on this platform.'),
                OutlinedButton(
                  key: const ValueKey('ink-training-export'),
                  onPressed: filesAvailable && !_locked && _samples.isNotEmpty
                      ? _export
                      : null,
                  child: const Text('Review & export private JSON'),
                ),
              ],
              if (_message != null)
                Text(_message!, key: const ValueKey('ink-training-message')),
            ],
          ),
        ),
      ),
    );
  }
}

class _InkTrainingPainter extends CustomPainter {
  const _InkTrainingPainter(this.strokes);
  final List<List<TrainingInkPoint>> strokes;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.drawColor(const Color(0xfff6f8fc), BlendMode.src);
    canvas.scale(size.width / 320, size.height / 180);
    final p = Paint()
      ..color = const Color(0xff172238)
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    for (final s in strokes) {
      if (s.isEmpty) continue;
      if (s.length == 1) {
        canvas.drawCircle(
          Offset(s.single.x, s.single.y),
          1.1,
          Paint()..color = p.color,
        );
      } else {
        final path = Path()..moveTo(s.first.x, s.first.y);
        for (final pt in s.skip(1)) {
          path.lineTo(pt.x, pt.y);
        }
        canvas.drawPath(path, p);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _InkTrainingPainter oldDelegate) => true;
}
