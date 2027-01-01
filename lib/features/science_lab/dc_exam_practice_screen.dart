import 'package:flutter/material.dart';

import 'dc_circuit_study.dart';
import 'dc_exam_practice.dart';
import 'study_result_section.dart';

class DcExamPracticeScreen extends StatefulWidget {
  const DcExamPracticeScreen({super.key, required this.openCircuit});
  final ValueChanged<DcCircuitStudy> openCircuit;

  @override
  State<DcExamPracticeScreen> createState() => _DcExamPracticeScreenState();
}

class _DcExamPracticeScreenState extends State<DcExamPracticeScreen> {
  DcExamSession _session = DcExamSession();
  final _answer = TextEditingController();
  final _scroll = ScrollController();
  String? _feedback;

  @override
  void dispose() {
    _answer.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _check() {
    FocusScope.of(context).unfocus();
    final value = _session.question.parseAnswer(_answer.text);
    setState(() {
      if (value == null) {
        _feedback = 'Enter a nonnegative number or fraction, without units.';
      } else if (_session.check(value)) {
        _feedback = 'Correct!';
      } else {
        _feedback = 'Not quite. Check the circuit topology and try a hint.';
      }
    });
  }

  void _advance() {
    FocusScope.of(context).unfocus();
    if (_scroll.hasClients) _scroll.jumpTo(0);
    setState(() {
      _session.next();
      _answer.clear();
      _feedback = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = _session;
    final phoneLayout = MediaQuery.sizeOf(context).shortestSide < 600;
    final hintButtonLabel =
        phoneLayout && s.hintsShown == 0 ? 'Show hint' : 'Show next hint';
    return Scaffold(
      appBar: AppBar(title: const Text('Circuit exam practice')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: ListView(
              controller: _scroll,
              padding: EdgeInsets.all(phoneLayout ? 12 : 14),
              children: s.finished
                  ? [
                      StudyResultSection(
                        title: 'Practice complete',
                        children: [
                          Text(
                            'First try, no hints: ${s.count(DcExamOutcome.independent)} / ${s.questions.length}',
                          ),
                          Text(
                            'Correct with help or retry: ${s.count(DcExamOutcome.withHelp)}',
                          ),
                          Text(
                            'Solution revealed: ${s.count(DcExamOutcome.revealed)}',
                          ),
                          const Text(
                            'Session results only. Not an official exam grade.',
                          ),
                          FilledButton(
                            onPressed: () => setState(() {
                              _session = DcExamSession();
                              _answer.clear();
                              _feedback = null;
                            }),
                            child: const Text('Practise again'),
                          ),
                        ],
                      ),
                    ]
                  : [
                      StudyResultSection(
                        title:
                            'Question ${s.index + 1} of ${s.questions.length}',
                        children: [
                          Text(
                            s.question.prompt,
                            key: const ValueKey('dc-exam-question'),
                          ),
                          Text(
                            phoneLayout
                                ? 'Within 1% of the exact value; fractions accepted.'
                                : 'Give your answer within 1% of the exact value. Fractions are accepted.',
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            key: const ValueKey('dc-exam-answer'),
                            enabled: !s.resolved,
                            controller: _answer,
                            keyboardType: TextInputType.text,
                            decoration: InputDecoration(
                              labelText: 'Answer (${s.question.unit})',
                              border: const OutlineInputBorder(),
                            ),
                            onSubmitted: s.resolved ? null : (_) => _check(),
                          ),
                          if (_feedback != null)
                            Semantics(
                              liveRegion: true,
                              child: Text(
                                _feedback!,
                                key: const ValueKey('dc-exam-feedback'),
                              ),
                            ),
                          if (!s.resolved) ...[
                            FilledButton(
                              onPressed: _check,
                              child: const Text('Check answer'),
                            ),
                            OutlinedButton(
                              onPressed: s.hintsShown < s.question.hints.length
                                  ? () => setState(s.hint)
                                  : null,
                              child: Text(hintButtonLabel),
                            ),
                            for (var i = 0; i < s.hintsShown; i++)
                              if (phoneLayout)
                                Padding(
                                  padding: const EdgeInsets.only(top: 8),
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .surfaceContainerHighest,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.all(10),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Hint ${i + 1}',
                                            style: Theme.of(context)
                                                .textTheme
                                                .labelLarge
                                                ?.copyWith(
                                                  color: Theme.of(context)
                                                      .colorScheme
                                                      .primary,
                                                ),
                                          ),
                                          Text(s.question.hints[i]),
                                        ],
                                      ),
                                    ),
                                  ),
                                )
                              else
                                Text(
                                  'Hint ${i + 1}: ${s.question.hints[i]}',
                                ),
                            TextButton(
                              onPressed: () => setState(() {
                                s.reveal();
                                _feedback = null;
                              }),
                              child: const Text('Reveal solution'),
                            ),
                          ],
                        ],
                      ),
                      if (s.resolved) ...[
                        const SizedBox(height: 10),
                        StudyResultSection(
                          title: 'Worked solution',
                          children: [
                            for (final step in s.question.solution) Text(step),
                            OutlinedButton(
                              onPressed: () =>
                                  widget.openCircuit(s.question.circuit),
                              child: const Text('Explore this circuit'),
                            ),
                            FilledButton(
                              onPressed: _advance,
                              child: Text(
                                s.index + 1 == s.questions.length
                                    ? 'Finish practice'
                                    : 'Next question',
                              ),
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
