import 'package:flutter/material.dart';

import 'dc_circuit_study.dart';
import 'dc_exam_practice.dart';
import 'formula_visualization_screen.dart';
import 'study_result_section.dart';

class DcExamPracticeScreen extends StatefulWidget {
  const DcExamPracticeScreen({super.key, required this.openCircuit});
  final ValueChanged<DcCircuitStudy> openCircuit;

  @override
  State<DcExamPracticeScreen> createState() => _DcExamPracticeScreenState();
}

class _DcExamPracticeScreenState extends State<DcExamPracticeScreen> {
  DcExamSession _session = DcExamSession();
  bool _challenge = false;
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

  void _restart({required bool fresh}) {
    FocusScope.of(context).unfocus();
    if (_scroll.hasClients) _scroll.jumpTo(0);
    setState(() {
      _session = fresh
          ? _session.fresh()
          : DcExamSession(questions: _session.questions);
      _answer.clear();
      _feedback = null;
    });
  }

  void _chooseMode(bool challenge) {
    if (_challenge == challenge) return;
    FocusScope.of(context).unfocus();
    if (_scroll.hasClients) _scroll.jumpTo(0);
    setState(() {
      _challenge = challenge;
      _session = DcExamSession(
        questions: challenge
            ? DcExamQuestion.challengeBank
            : DcExamQuestion.bank,
      );
      _answer.clear();
      _feedback = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = _session;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Circuit exam practice'),
        actions: [
          if (s.finished ||
              (s.index == 0 &&
                  !s.resolved &&
                  s.incorrect == 0 &&
                  s.hintsShown == 0 &&
                  _feedback == null))
            PopupMenuButton<bool>(
              tooltip: 'Choose circuit practice type',
              onSelected: _chooseMode,
              itemBuilder: (_) => const [
                PopupMenuItem(value: false, child: Text('Direct calculations')),
                PopupMenuItem(
                  value: true,
                  child: Text('Inverse and graph challenge'),
                ),
              ],
            ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: ListView(
              controller: _scroll,
              padding: const EdgeInsets.all(14),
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
                            onPressed: () => _restart(fresh: true),
                            child: const Text('New questions'),
                          ),
                          OutlinedButton(
                            onPressed: () => _restart(fresh: false),
                            child: const Text('Repeat these questions'),
                          ),
                          const Text(
                            'New questions use the same concepts with different values.',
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
                            _challenge
                                ? 'Inverse and graph challenge'
                                : 'Direct calculations',
                          ),
                          if (s.question.hasGraph)
                            Semantics(
                              label: 'Current versus voltage graph. The endpoints are described below.',
                              child: SizedBox(
                                height: 180,
                                width: double.infinity,
                                child: CustomPaint(
                                  key: const ValueKey('dc-exam-graph'),
                                  painter: FormulaGraphPainter(
                                    s.question.circuit.plot,
                                    DcCircuitStudy.voltageAxis,
                                    'I',
                                    'A',
                                    s.question.graphCurrent,
                                    12,
                                  ),
                                ),
                              ),
                            ),
                          Text(
                            s.question.prompt,
                            key: const ValueKey('dc-exam-question'),
                          ),
                          const Text(
                            'Give your answer within 1% of the exact value. Fractions are accepted.',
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
                              child: const Text('Show next hint'),
                            ),
                            for (var i = 0; i < s.hintsShown; i++)
                              Text('Hint ${i + 1}: ${s.question.hints[i]}'),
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
