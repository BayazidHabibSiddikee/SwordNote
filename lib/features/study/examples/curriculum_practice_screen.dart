import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'curriculum_examples.dart';
import 'curriculum_practice_progress.dart';

/// A short offline practice round with student-controlled self-rating.
class CurriculumPracticeScreen extends StatefulWidget {
  const CurriculumPracticeScreen({
    super.key,
    required this.questions,
    this.initialAttempts = const {},
    this.progress,
  });
  final List<CurriculumExample> questions;
  final Map<String, String> initialAttempts;
  final CurriculumPracticeProgress? progress;

  @override
  State<CurriculumPracticeScreen> createState() =>
      _CurriculumPracticeScreenState();
}

class _CurriculumPracticeScreenState extends State<CurriculumPracticeScreen> {
  late final TextEditingController _attempt;
  final _attempts = <String, String>{};
  final _reviewQuestions = <CurriculumExample>[];
  late final CurriculumPracticeProgress _progress =
      widget.progress ??
      CurriculumPracticeProgress(SharedPreferences.getInstance);
  int _index = 0, _recalled = 0, _needReview = 0;
  bool _revealed = false, _hintRevealed = false, _savingRating = false;

  @override
  void initState() {
    super.initState();
    _attempts.addAll(widget.initialAttempts);
    final initialText = widget.questions.isEmpty
        ? null
        : _attempts[widget.questions.first.id];
    _attempt = TextEditingController(text: initialText);
  }

  @override
  void dispose() {
    _attempt.dispose();
    super.dispose();
  }

  Future<void> _rate({required bool recalled}) async {
    setState(() => _savingRating = true);
    var saved = true;
    try {
      await _progress.rate(
        widget.questions[_index].id,
        needsReview: !recalled,
      );
    } catch (_) {
      saved = false;
    }
    if (!mounted) return;
    setState(() {
      final question = widget.questions[_index];
      _attempts[question.id] = _attempt.text;
      if (recalled) {
        _recalled++;
      } else {
        _needReview++;
        _reviewQuestions.add(question);
      }
      _index++;
      _revealed = false;
      _hintRevealed = false;
      _attempt.text = _index < widget.questions.length
          ? _attempts[widget.questions[_index].id] ?? ''
          : '';
      _savingRating = false;
    });
    if (!saved) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not save this review mark on your device.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.questions.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Practice questions')),
        body: const Center(child: Text('No questions match these filters.')),
      );
    }
    final complete = _index >= widget.questions.length;
    final question =
        widget.questions[_index.clamp(0, widget.questions.length - 1)];
    return Scaffold(
      appBar: AppBar(title: const Text('Practice questions')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: complete
                  ? [
                      Text(
                        'Practice complete',
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 12),
                      Text('Recalled: $_recalled'),
                      Text('Need another look: $_needReview'),
                      const SizedBox(height: 8),
                      const Text(
                        'This is your self-rating, not an automatic score. Review marks save on this device; written answers stay in this session, not in your notes.',
                      ),
                      const SizedBox(height: 12),
                      if (_reviewQuestions.isNotEmpty) ...[
                        OutlinedButton.icon(
                          key: const ValueKey('retry-marked-practice'),
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => CurriculumPracticeScreen(
                                questions: List.of(_reviewQuestions),
                                initialAttempts: Map.of(_attempts),
                                progress: _progress,
                              ),
                            ),
                          ),
                          icon: const Icon(Icons.replay),
                          label: Text(
                            'Retry ${_reviewQuestions.length} marked ${_reviewQuestions.length == 1 ? 'question' : 'questions'}',
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],
                      FilledButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('Back to examples'),
                      ),
                    ]
                  : [
                      Text(
                        'Question ${_index + 1} of ${widget.questions.length}',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      LinearProgressIndicator(
                        value: _index / widget.questions.length,
                        semanticsLabel: 'Practice round progress',
                      ),
                      const SizedBox(height: 12),
                      Text(
                        '${question.level.label} · ${question.subject.label}',
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        question.title,
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 12),
                      Text(question.problem),
                      const SizedBox(height: 12),
                      TextField(
                        key: const ValueKey('practice-attempt'),
                        controller: _attempt,
                        minLines: 2,
                        maxLines: 5,
                        maxLength: 1200,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: const InputDecoration(
                          labelText: 'Your attempt',
                          hintText: 'Write your answer or show your steps',
                          helperText:
                              'A partial attempt is useful. Show a hint if you get stuck, then compare with the worked answer.',
                          border: OutlineInputBorder(),
                          alignLabelWithHint: true,
                        ),
                      ),
                      if (question.hint != null)
                        OutlinedButton.icon(
                          key: const ValueKey('reveal-practice-hint'),
                          onPressed: () => setState(
                            () => _hintRevealed = !_hintRevealed,
                          ),
                          icon: const Icon(Icons.lightbulb_outline),
                          label: Text(
                            _hintRevealed ? 'Hide hint' : 'Show a hint',
                          ),
                        ),
                      if (_hintRevealed && question.hint != null)
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Text(
                              question.hint!,
                              key: const ValueKey('practice-hint'),
                            ),
                          ),
                        ),
                      OutlinedButton.icon(
                        key: const ValueKey('reveal-practice-solution'),
                        onPressed: () => setState(() => _revealed = !_revealed),
                        icon: Icon(
                          _revealed ? Icons.visibility_off : Icons.visibility,
                        ),
                        label: Text(
                          _revealed ? 'Hide solution' : 'Show worked solution',
                        ),
                      ),
                      if (_revealed) ...[
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Text(
                              question.worked,
                              key: const ValueKey('practice-solution'),
                            ),
                          ),
                        ),
                        const Text('How did your answer compare?'),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            OutlinedButton(
                              key: const ValueKey('rate-practice-again'),
                              onPressed: _savingRating
                                  ? null
                                  : () => _rate(recalled: false),
                              child: const Text('Need another look'),
                            ),
                            FilledButton.tonal(
                              key: const ValueKey('rate-practice-recalled'),
                              onPressed: _savingRating
                                  ? null
                                  : () => _rate(recalled: true),
                              child: const Text('I recalled it'),
                            ),
                          ],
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
