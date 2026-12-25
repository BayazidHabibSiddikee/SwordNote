import 'package:flutter/material.dart';

import 'algebra_tutor.dart';

/// Practice stays independent of the solver's graph bounds, saved values and
/// notebook. This session is temporary; it does not infer mastery.
class AlgebraPracticeScreen extends StatefulWidget {
  const AlgebraPracticeScreen({super.key, required this.tutor});
  final AlgebraTutor tutor;

  @override
  State<AlgebraPracticeScreen> createState() => _AlgebraPracticeScreenState();
}

class _AlgebraPracticeScreenState extends State<AlgebraPracticeScreen> {
  final _controllers = List.generate(3, (_) => TextEditingController());
  final _scroll = ScrollController();
  int _index = 0, _hintLevel = 0, _helped = 0, _independent = 0;
  String? _choice;
  TutorFeedback? _feedback;
  bool _revealed = false;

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
  }

  void _topAfterLayout() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _scroll.hasClients) _scroll.jumpTo(0);
    });
  }

  void _next() {
    if (!_revealed && _feedback?.status != TutorCheck.correct) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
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
    final tutor = widget.tutor;
    return Scaffold(
      appBar: AppBar(title: const Text('Algebra practice')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              controller: _scroll,
              padding: const EdgeInsets.all(16),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              children: [
                SelectableText(
                  tutor.question.source,
                  key: const ValueKey('tutor-source'),
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Offline rule-based tutor. Work from the original equation; exact algebraic roots are not restricted to the graph interval. No notebook or saved study is changed.',
                ),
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
                  FilledButton(
                    key: const ValueKey('tutor-restart'),
                    onPressed: () {
                      setState(() {
                        _index = 0;
                        _helped = 0;
                        _independent = 0;
                        _clear();
                      });
                      _topAfterLayout();
                    },
                    child: const Text('Practice again'),
                  ),
                  OutlinedButton(
                    onPressed: () => Navigator.pop(context),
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
                    style: Theme.of(context).textTheme.titleLarge,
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
                    onPressed: () =>
                        setState(() => _feedback = _step.check(_entries)),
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
                    label: Text(
                      _hintLevel == 0
                          ? 'Give me a hint'
                          : _hintLevel == 1
                          ? 'Give me a more specific hint'
                          : 'Specific hint shown',
                    ),
                  ),
                  if (_hintLevel > 0)
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        _step.hint(_hintLevel, _entries),
                        key: const ValueKey('tutor-hint-text'),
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
    );
  }
}
