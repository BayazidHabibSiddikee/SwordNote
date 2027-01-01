import 'package:flutter/material.dart';

import 'algebra_tutor.dart';
import 'experiment_snapshot.dart';
import 'hint_model.dart';
import 'practice_attempt_snapshot.dart';

/// Practice stays independent of the solver's graph bounds, saved values and
/// notebook. This session is temporary; it does not infer mastery.
class AlgebraPracticeScreen extends StatefulWidget {
  const AlgebraPracticeScreen({super.key, required this.tutor, this.onSave});
  final PracticeTutor tutor;
  final Future<void> Function(ExperimentSnapshot)? onSave;

  @override
  State<AlgebraPracticeScreen> createState() => _AlgebraPracticeScreenState();
}

class _AlgebraPracticeScreenState extends State<AlgebraPracticeScreen> {
  final _controllers = List.generate(3, (_) => TextEditingController());
  final _scroll = ScrollController();
  int _index = 0, _hintLevel = 0, _helped = 0, _independent = 0;
  String? _choice;
  TutorFeedback? _feedback;
  bool _revealed = false, _saving = false, _saved = false;
  int _incorrect = 0, _invalid = 0;
  List<String>? _lastWrong;
  final _records = <PracticeStepRecord>[];
  String? _saveError;

  TutorStep get _step => widget.tutor.steps[_index];
  bool get _done => _index >= widget.tutor.steps.length;
  List<String> get _entries => _step.choices.isNotEmpty
      ? [_choice ?? '']
      : [for (var i = 0; i < _step.fields.length; i++) _controllers[i].text];

  void _clear() {
    for (final c in _controllers) {
      c.clear();
    }
    _choice = null;
    _feedback = null;
    _hintLevel = 0;
    _revealed = false;
    _incorrect = 0;
    _invalid = 0;
    _lastWrong = null;
  }

  void _topAfterLayout() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _scroll.hasClients) _scroll.jumpTo(0);
    });
  }

  void _check() {
    final entries = _entries;
    final feedback = _step.check(entries);
    setState(() {
      _feedback = feedback;
      if (feedback.status == TutorCheck.incorrect) {
        if (_incorrect < PracticeStepRecord.maxChecks) _incorrect++;
        _lastWrong = List.of(entries);
      }
      if (feedback.status == TutorCheck.invalid &&
          _invalid < PracticeStepRecord.maxChecks)
        _invalid++;
    });
  }

  Future<void> _save() async {
    if (!_done || _saving || _saved || widget.onSave == null) return;
    setState(() {
      _saving = true;
      _saveError = null;
    });
    try {
      final attempt = PracticeAttemptSnapshot.capture(
        widget.tutor.question.source,
        _records,
        physics: widget.tutor.isPhysics,
      );
      await widget.onSave!(ExperimentSnapshot.practice(study: attempt));
      if (mounted) setState(() => _saved = true);
    } catch (_) {
      if (mounted)
        setState(
          () => _saveError =
              'Could not save practice. Your attempt is still here; try again.',
        );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _next() {
    if (!_revealed && _feedback?.status != TutorCheck.correct) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _records.add(
        PracticeStepRecord(
          kind: _step.kind,
          hints: _hintLevel,
          revealed: _revealed,
          incorrect: _incorrect,
          invalid: _invalid,
          lastWrong: _lastWrong,
          answer: _feedback?.status == TutorCheck.correct ? _entries : null,
        ),
      );
      if (_hintLevel > 0 || _revealed) {
        _helped++;
      } else {
        _independent++;
      }
      _index++;
      _clear();
    });
    _topAfterLayout();
  }

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final phoneLayout = MediaQuery.sizeOf(context).shortestSide < 600;
    final tutor = widget.tutor;
    final practiceIntro = phoneLayout
        ? 'Offline practice with exact checks and progressive hints. '
              '${tutor.isPhysics ? 'Use the supplied SI values. ' : 'Exact roots may lie beyond the graph interval. '}'
              'Attempts stay temporary unless you save them.'
        : tutor.isPhysics
        ? 'Offline physics tutor: exact checks and tiny learned hints. Use the supplied SI values. Practice is temporary until you explicitly save an attempt.'
        : 'Offline algebra tutor: exact checks and tiny learned hints. Exact roots are not restricted to the graph interval. Practice is temporary until you explicitly save an attempt.';
    final hintLabel = _hintLevel == 0
        ? phoneLayout
            ? 'Show a hint'
            : 'Give me a hint'
        : _hintLevel == 1
        ? phoneLayout
            ? 'Show a more specific hint'
            : 'Give me a more specific hint'
        : 'Specific hint shown';
    final adaptive =
        !_done &&
            !_revealed &&
            _hintLevel > 0 &&
            _feedback?.status == TutorCheck.incorrect
        ? HintModel.advise(_step, _entries)
        : null;
    return PopScope(
      canPop: !_saving,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            tutor.isPhysics ? 'Physics practice' : 'Algebra practice',
          ),
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: ListView(
                controller: _scroll,
                padding: EdgeInsets.all(phoneLayout ? 12 : 16),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                children: [
                  SelectableText(
                    tutor.question.source,
                    key: const ValueKey('tutor-source'),
                    style: phoneLayout
                        ? Theme.of(context).textTheme.titleLarge
                        : Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 8),
                  Text(practiceIntro),
                  const SizedBox(height: 16),
                  LinearProgressIndicator(value: _index / tutor.steps.length),
                  const SizedBox(height: 8),
                  if (_done) ...[
                    Text(
                      'Practice complete',
                      key: const ValueKey('tutor-complete'),
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    Text(
                      '$_independent step(s) completed without hints or reveal; $_helped with help.',
                      key: const ValueKey('tutor-summary'),
                    ),
                    if (tutor.hasRadicalRoots)
                      const Text(
                        'This equation has irrational roots. Practice covered the exact discriminant and root count; the worked algebra explains the radicals.',
                      ),
                    const Text(
                      'This is a record of this practice session only, not a mastery score.',
                    ),
                    if (widget.onSave != null) ...[
                      FilledButton.icon(
                        key: const ValueKey('tutor-save-attempt'),
                        onPressed: _saving || _saved ? null : _save,
                        icon: const Icon(Icons.bookmark_add_outlined),
                        label: Text(
                          _saving
                              ? 'Saving attempt…'
                              : _saved
                              ? 'Saved to notebook'
                              : 'Save private practice attempt',
                        ),
                      ),
                      if (_saveError != null)
                        Text(
                          _saveError!,
                          key: const ValueKey('tutor-save-error'),
                        ),
                      if (_saved)
                        const Text(
                          'Saved attempt retains checked answers and the last incorrect answer for each step; invalid free text is not retained.',
                        ),
                    ],
                    FilledButton(
                      key: const ValueKey('tutor-restart'),
                      onPressed: _saving
                          ? null
                          : () {
                              setState(() {
                                _index = 0;
                                _helped = 0;
                                _independent = 0;
                                _records.clear();
                                _saved = false;
                                _saveError = null;
                                _clear();
                              });
                              _topAfterLayout();
                            },
                      child: const Text('Practice again'),
                    ),
                    OutlinedButton(
                      onPressed: _saving ? null : () => Navigator.pop(context),
                      child: const Text('Return to equation'),
                    ),
                  ] else ...[
                    Text(
                      'Step ${_index + 1} of ${tutor.steps.length}',
                      key: const ValueKey('tutor-progress'),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _step.title,
                      key: const ValueKey('tutor-step-title'),
                      style: phoneLayout
                          ? Theme.of(context).textTheme.titleMedium
                          : Theme.of(context).textTheme.titleLarge,
                    ),
                    Text(_step.prompt, key: const ValueKey('tutor-prompt')),
                    const SizedBox(height: 12),
                    if (_step.choices.isNotEmpty)
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final option in _step.choices)
                            ChoiceChip(
                              key: ValueKey('tutor-choice-$option'),
                              label: Text(option),
                              selected: _choice == option,
                              onSelected: (_) => setState(() {
                                _choice = option;
                                _feedback = null;
                              }),
                            ),
                        ],
                      )
                    else
                      for (final (i, label) in _step.fields.indexed)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: TextField(
                            key: ValueKey('tutor-input-$i'),
                            controller: _controllers[i],
                            keyboardType: TextInputType.text,
                            decoration: InputDecoration(
                              labelText: label,
                              border: const OutlineInputBorder(),
                              helperText: 'Integer, decimal or fraction',
                            ),
                            onChanged: (_) => setState(() => _feedback = null),
                          ),
                        ),
                    const SizedBox(height: 8),
                    FilledButton(
                      key: const ValueKey('tutor-check'),
                      onPressed: _check,
                      child: const Text('Check this step'),
                    ),
                    if (_feedback case final f?)
                      Text(
                        f.message,
                        key: const ValueKey('tutor-feedback'),
                        style: TextStyle(
                          color: f.status == TutorCheck.correct
                              ? Theme.of(context).colorScheme.primary
                              : Theme.of(context).colorScheme.error,
                        ),
                      ),
                    OutlinedButton.icon(
                      key: const ValueKey('tutor-hint'),
                      onPressed: _hintLevel >= 2
                          ? null
                          : () => setState(() => _hintLevel++),
                      icon: const Icon(Icons.lightbulb_outline),
                      label: Text(hintLabel),
                    ),
                    if (_hintLevel > 0)
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          _step.hint(_hintLevel, _entries),
                          key: const ValueKey('tutor-hint-text'),
                        ),
                      ),
                    if (adaptive != null)
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          'Adaptive hint: ${adaptive.text}',
                          key: const ValueKey('tutor-model-hint'),
                        ),
                      ),
                    TextButton(
                      key: const ValueKey('tutor-reveal'),
                      onPressed: _revealed
                          ? null
                          : () => setState(() => _revealed = true),
                      child: const Text('Reveal this step’s answer'),
                    ),
                    if (_revealed)
                      SelectableText(
                        _step.answer,
                        key: const ValueKey('tutor-revealed-answer'),
                      ),
                    if (_revealed || _feedback?.status == TutorCheck.correct)
                      FilledButton(
                        key: const ValueKey('tutor-next'),
                        onPressed: _next,
                        child: Text(
                          _revealed
                              ? 'Continue with help'
                              : _index + 1 == tutor.steps.length
                              ? 'Finish practice'
                              : 'Next step',
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
