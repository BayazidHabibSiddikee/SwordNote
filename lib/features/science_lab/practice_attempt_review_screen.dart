import 'package:flutter/material.dart';

import 'algebra_practice_screen.dart';
import 'algebra_tutor.dart';
import 'experiment_snapshot.dart';
import 'practice_attempt_snapshot.dart';

class PracticeAttemptReviewScreen extends StatelessWidget {
  const PracticeAttemptReviewScreen({
    super.key,
    required this.attempt,
    this.onSave,
  });
  final PracticeAttemptSnapshot attempt;
  final Future<void> Function(ExperimentSnapshot)? onSave;

  void _retry(BuildContext context, Iterable<TutorKind> kinds) {
    final tutor = attempt.tutor.focus(kinds);
    if (tutor == null) return;
    Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => AlgebraPracticeScreen(tutor: tutor, onSave: onSave),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        attempt.isPhysics ? 'Saved physics practice' : 'Saved algebra practice',
      ),
    ),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              SelectableText(
                attempt.source,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              Text(
                attempt.isFocused
                    ? 'Focused practice attempt'
                    : 'Full practice attempt',
              ),
              Text(
                '${attempt.records.length} steps completed · ${attempt.helped} with help · ${attempt.struggled} to review',
                key: const ValueKey('practice-review-summary'),
              ),
              const Text(
                'Private saved evidence of one session, not a mastery score. Retrying makes a new attempt; the original is unchanged.',
              ),
              if (attempt.difficultKinds.isNotEmpty)
                FilledButton.icon(
                  key: const ValueKey('practice-retry-difficult'),
                  onPressed: () => _retry(context, attempt.difficultKinds),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Retry difficult steps'),
                ),
              OutlinedButton(
                key: const ValueKey('practice-retry-all'),
                onPressed: () =>
                    _retry(context, attempt.tutor.steps.map((s) => s.kind)),
                child: const Text('Practice whole equation again'),
              ),
              for (final r in attempt.records)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          attempt.stepFor(r.kind).title,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        Text(
                          '${r.incorrect} incorrect checks · ${r.invalid} invalid checks · hint level ${r.hints}${r.revealed ? ', answer revealed' : ''}',
                        ),
                        if (r.lastWrong != null)
                          SelectableText(
                            'Last incorrect answer: ${r.lastWrong!.join(' · ')}',
                            key: ValueKey(
                              'practice-review-wrong-${r.kind.name}',
                            ),
                          ),
                        if (r.answer != null)
                          SelectableText(
                            'Checked correct answer: ${r.answer!.join(' · ')}',
                          )
                        else
                          const Text(
                            'Continued with a revealed answer; no correct submission recorded.',
                          ),
                        if (r.struggled)
                          OutlinedButton(
                            key: ValueKey('practice-retry-${r.kind.name}'),
                            onPressed: () => _retry(context, [r.kind]),
                            child: const Text('Retry this step'),
                          ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}
