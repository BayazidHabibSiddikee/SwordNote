import 'dart:math';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'curriculum_examples.dart';
import 'curriculum_practice_screen.dart';
import 'curriculum_practice_progress.dart';
import '../../biology/energy_transfer_study.dart';
import '../../biology/energy_transfer_study_screen.dart';
import '../../biology/hardy_weinberg_study.dart';
import '../../biology/hardy_weinberg_study_screen.dart';
import '../../biology/mark_recapture_study.dart';
import '../../biology/mark_recapture_study_screen.dart';
import '../../biology/punnett_square_study.dart';
import '../../biology/punnett_square_study_screen.dart';
import '../../biology/transcription_study.dart';
import '../../biology/transcription_study_screen.dart';
import '../../biology/mitosis_study.dart';
import '../../biology/mitosis_study_screen.dart';
import '../../biology/selection_study.dart';
import '../../biology/selection_study_screen.dart';
import '../../chemistry/limiting_reactant_study.dart';
import '../../chemistry/limiting_reactant_study_screen.dart';
import '../../chemistry/moles_study.dart';
import '../../chemistry/moles_study_screen.dart';
import '../../chemistry/particle_count_study.dart';
import '../../chemistry/particle_count_study_screen.dart';
import '../../chemistry/titration_study.dart';
import '../../chemistry/titration_study_screen.dart';

class CurriculumExamplesScreen extends StatefulWidget {
  const CurriculumExamplesScreen({super.key, this.initialQuery = ''});
  final String initialQuery;
  @override
  State<CurriculumExamplesScreen> createState() =>
      _CurriculumExamplesScreenState();
}

class _CurriculumExamplesScreenState extends State<CurriculumExamplesScreen> {
  late final _query = TextEditingController(text: widget.initialQuery);
  final _scroll = ScrollController();
  late final CurriculumPracticeProgress _progress =
      CurriculumPracticeProgress(SharedPreferences.getInstance);
  Set<String> _reviewIds = {};
  ExampleLevel? _level;
  ExampleSubject? _subject;
  bool _modelOnly = false;
  @override
  void initState() {
    super.initState();
    _refreshReviewIds();
  }

  Future<void> _refreshReviewIds() async {
    try {
      final ids = await _progress.loadReviewIds();
      if (mounted) setState(() => _reviewIds = ids.toSet());
    } catch (_) {
      if (mounted) setState(() => _reviewIds = {});
    }
  }

  @override
  void dispose() {
    _query.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _change(VoidCallback fn) {
    setState(fn);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _clear() => _change(() {
    _query.clear();
    _level = null;
    _subject = null;
    _modelOnly = false;
  });

  int _availableCount({
    ExampleLevel? level,
    ExampleSubject? subject,
    bool modelOnly = false,
  }) => CurriculumExamples.entries
      .where(
        (example) =>
            (level == null || example.level == level) &&
            (subject == null || example.subject == subject) &&
            (!modelOnly || example.hasModel),
      )
      .length;

  Widget _filter<T>({
    required String label,
    required String key,
    required T? value,
    required Iterable<T> choices,
    required String Function(T) format,
    required void Function(T?) choose,
  }) => InputDecorator(
    decoration: InputDecoration(
      labelText: label,
      border: const OutlineInputBorder(),
    ),
    child: DropdownButtonHideUnderline(
      child: DropdownButton<T?>(
        key: ValueKey(key),
        isExpanded: true,
        value: value,
        items: [
          const DropdownMenuItem(value: null, child: Text('All')),
          for (final v in choices)
            DropdownMenuItem(
              value: v,
              child: Text(format(v), overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: choose,
      ),
    ),
  );
  Future<void> _open(CurriculumExampleMatch match) async {
    final selected = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => _ExampleDetail(match: match)),
    );
    if (mounted && selected != null) Navigator.of(context).pop(selected);
  }

  Future<void> _openPractice(List<CurriculumExample> questions) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => CurriculumPracticeScreen(
          questions: questions,
          progress: _progress,
        ),
      ),
    );
    if (mounted) await _refreshReviewIds();
  }

  Future<void> _practice(List<CurriculumExampleMatch> matches) async {
    var level = _level;
    if (level == null) {
      level = await showDialog<ExampleLevel>(
        context: context,
        builder: (context) => SimpleDialog(
          title: const Text('Choose a learning level'),
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(24, 0, 24, 12),
              child: Text('Each practice round stays at one level.'),
            ),
            for (final option in ExampleLevel.values)
              if (matches.any((match) => match.example.level == option))
                SimpleDialogOption(
                  key: ValueKey('practice-level-${option.name}'),
                  onPressed: () => Navigator.of(context).pop(option),
                  child: Row(
                    children: [
                      Expanded(child: Text(option.label)),
                      Text(
                        '${matches.where((match) => match.example.level == option).length} examples',
                      ),
                    ],
                  ),
                ),
          ],
        ),
      );
    }
    if (!mounted || level == null) return;
    final questions = matches
        .where((match) => match.example.level == level)
        .map((match) => match.example)
        .toList()
      ..shuffle(Random());
    _openPractice(questions.take(5).toList());
  }

  void _reviewMarked() {
    final questions = CurriculumExamples.entries
        .where((example) => _reviewIds.contains(example.id))
        .toList();
    _openPractice(questions);
  }

  @override
  Widget build(BuildContext context) {
    final matches = CurriculumExamples.search(
      _query.text,
      level: _level,
      subject: _subject,
      modelOnly: _modelOnly,
    );
    final practiceCount = min(matches.length, 5);
    return Scaffold(
      appBar: AppBar(title: const Text('Textbook-style examples')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView.builder(
              controller: _scroll,
              padding: const EdgeInsets.all(16),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              itemCount: matches.isEmpty ? 2 : matches.length + 1,
              itemBuilder: (context, i) {
                if (i == 0)
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Find a worked example',
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const Text(
                        'Original examples from Grade 1 through undergraduate study. Levels are approximate international learning stages, not a school-specific syllabus.',
                      ),
                      const Text(
                        'Every example has an optional hint before its worked solution.',
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        key: const ValueKey('example-search'),
                        controller: _query,
                        decoration: InputDecoration(
                          labelText: 'Search topic, formula or question',
                          prefixIcon: const Icon(Icons.search),
                          suffixIcon: _query.text.isEmpty
                              ? null
                              : IconButton(
                                  onPressed: () => _change(_query.clear),
                                  tooltip: 'Clear example search',
                                  icon: const Icon(Icons.clear),
                                ),
                        ),
                        onChanged: (_) => _change(() {}),
                      ),
                      const SizedBox(height: 10),
                      LayoutBuilder(
                        builder: (context, c) {
                          final level = _filter<ExampleLevel>(
                            key: 'example-level',
                            label: 'Learning level',
                            value: _level,
                            choices: ExampleLevel.values,
                            format: (v) {
                              final count = _availableCount(
                                level: v,
                                subject: _subject,
                                modelOnly: _modelOnly,
                              );
                              return '${v.label} ($count)';
                            },
                            choose: (v) => _change(() => _level = v),
                          );
                          final subject = _filter<ExampleSubject>(
                            key: 'example-subject',
                            label: 'Subject',
                            value: _subject,
                            choices: ExampleSubject.values,
                            format: (v) {
                              final count = _availableCount(
                                level: _level,
                                subject: v,
                                modelOnly: _modelOnly,
                              );
                              return '${v.label} ($count)';
                            },
                            choose: (v) => _change(() => _subject = v),
                          );
                          return c.maxWidth >= 500
                              ? Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(child: level),
                                    const SizedBox(width: 8),
                                    Expanded(child: subject),
                                  ],
                                )
                              : Column(
                                  children: [
                                    level,
                                    const SizedBox(height: 8),
                                    subject,
                                  ],
                                );
                        },
                      ),
                      const Padding(
                        padding: EdgeInsets.only(top: 4),
                        child: Text(
                          'Counts show available examples for these filters. Search can narrow the results.',
                        ),
                      ),
                      CheckboxListTile(
                        key: const ValueKey('examples-model-only'),
                        title: const Text(
                          'Only examples with an interactive model',
                        ),
                        contentPadding: EdgeInsets.zero,
                        value: _modelOnly,
                        onChanged: (v) =>
                            _change(() => _modelOnly = v ?? false),
                      ),
                      const Text(
                        'A matching question is the same bank question; a matching model may use different example values. Related practice is a suggestion, not an answer to your writing.',
                      ),
                      const SizedBox(height: 8),
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          '${matches.length} ${matches.length == 1 ? 'example' : 'examples'} · ${matches.where((m) => m.example.hasModel).length} with model links',
                          key: const ValueKey('example-count'),
                        ),
                      ),
                      if (matches.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        FilledButton.icon(
                          key: const ValueKey('start-example-practice'),
                          onPressed: () => _practice(matches),
                          icon: const Icon(Icons.quiz_outlined),
                          label: Text(
                            _level == null
                                ? 'Choose level to practice'
                                : 'Practice $practiceCount ${practiceCount == 1 ? 'question' : 'questions'}',
                          ),
                        ),
                        const Text(
                          'Keep each round at one learning level. Subject, search and model filters still apply.',
                        ),
                      ],
                      if (_reviewIds.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          key: const ValueKey('review-marked-examples'),
                          onPressed: _reviewMarked,
                          icon: const Icon(Icons.replay),
                          label: Text('Review marked (${_reviewIds.length})'),
                        ),
                        const Text(
                          'Only review marks are saved on this device. Written answers are not saved.',
                        ),
                      ],
                      if (_query.text.trim().isNotEmpty && matches.isNotEmpty)
                        Semantics(
                          liveRegion: true,
                          child: Text(
                            matches.any((m) => m.kind.direct)
                                ? '${matches.where((m) => m.kind == ExampleMatchKind.question).length} matching questions · ${matches.where((m) => m.kind == ExampleMatchKind.model).length} matching models · ${matches.where((m) => m.kind == ExampleMatchKind.related).length} related'
                                : 'No direct match. These are related practice suggestions only.',
                            key: const ValueKey('example-match-summary'),
                          ),
                        ),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton(
                          onPressed: _clear,
                          child: const Text('Clear filters'),
                        ),
                      ),
                    ],
                  );
                if (matches.isEmpty)
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Text(
                      _query.text.length > 512
                          ? 'Search is too long. Shorten it to one topic or question.'
                          : 'No related examples found. Try a shorter topic, a formula, or clear filters.',
                      key: const ValueKey('examples-empty'),
                    ),
                  );
                final match = matches[i - 1];
                final e = match.example;
                return Card(
                  child: ListTile(
                    key: ValueKey('example-${e.id}'),
                    title: Text(e.title),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${e.level.label} · ${e.subject.label}'),
                        if (match.kind != ExampleMatchKind.browse)
                          Text(
                            match.kind.label,
                            key: ValueKey('example-match-${e.id}'),
                            style: Theme.of(context).textTheme.labelLarge,
                          ),
                        Text(
                          e.problem,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          e.hasModel
                              ? 'Interactive model link'
                              : 'Worked example only',
                          style: Theme.of(context).textTheme.labelMedium,
                        ),
                      ],
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _open(match),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _ExampleDetail extends StatefulWidget {
  const _ExampleDetail({required this.match});
  final CurriculumExampleMatch match;
  @override
  State<_ExampleDetail> createState() => _ExampleDetailState();
}

class _ExampleDetailState extends State<_ExampleDetail> {
  bool _revealed = false;
  bool _hintRevealed = false;
  final _attempt = TextEditingController();

  @override
  void dispose() {
    _attempt.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.match.example;
    return Scaffold(
      appBar: AppBar(title: const Text('Worked example')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  '${e.level.label} · ${e.subject.label}',
                  style: Theme.of(context).textTheme.labelLarge,
                ),
                const SizedBox(height: 8),
                Text(e.title, style: Theme.of(context).textTheme.headlineSmall),
                if (widget.match.kind != ExampleMatchKind.browse)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(switch (widget.match.kind) {
                      ExampleMatchKind.question =>
                        'Matching question: this is the same bank question.',
                      ExampleMatchKind.model => 'Matching model: review this example’s own question and values before using its solution.',
                      _ => 'Related practice: this example may have different values or assumptions. It is not a solution to your writing.',
                    }, key: const ValueKey('example-detail-match')),
                  ),
                const SizedBox(height: 12),
                Text(
                  'Question',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                SelectableText(
                  e.problem,
                  key: const ValueKey('example-problem'),
                ),
                const SizedBox(height: 12),
                TextField(
                  key: const ValueKey('example-attempt'),
                  controller: _attempt,
                  minLines: 2,
                  maxLines: 5,
                  maxLength: 1200,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Your attempt',
                    hintText: 'Write your answer or show your steps',
                    helperText: 'Try it first, request a hint if useful, then compare with the solution.',
                    border: OutlineInputBorder(),
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 4),
                if (e.hint != null) ...[
                  OutlinedButton.icon(
                    key: const ValueKey('reveal-example-hint'),
                    onPressed: () => setState(
                      () => _hintRevealed = !_hintRevealed,
                    ),
                    icon: const Icon(Icons.lightbulb_outline),
                    label: Text(
                      _hintRevealed ? 'Hide hint' : 'Show a hint',
                    ),
                  ),
                  if (_hintRevealed)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: SelectableText(
                          e.hint!,
                          key: const ValueKey('example-hint'),
                        ),
                      ),
                    ),
                ],
                OutlinedButton.icon(
                  key: const ValueKey('reveal-example-solution'),
                  onPressed: () => setState(() => _revealed = !_revealed),
                  icon: Icon(
                    _revealed ? Icons.visibility_off : Icons.visibility,
                  ),
                  label: Text(
                    _revealed
                        ? 'Hide worked solution'
                        : 'Reveal worked solution',
                  ),
                ),
                if (_revealed)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: SelectableText(
                        e.worked,
                        key: const ValueKey('example-solution'),
                      ),
                    ),
                  ),
                const SizedBox(height: 12),
                if (e.hasModel) ...[
                  Text(
                    switch (e.modelKind) {
                      ExampleModelKind.energyTransfer =>
                        'Explore the energy estimate',
                      ExampleModelKind.hardyWeinberg =>
                        'Explore genotype frequencies',
                      ExampleModelKind.markRecapture =>
                        'Explore the population estimate',
                      ExampleModelKind.limitingReactant =>
                        'Explore the limiting reactant',
                      ExampleModelKind.moles => 'Explore mass and moles',
                      ExampleModelKind.particleCount =>
                        'Explore particle counts',
                      ExampleModelKind.punnettSquare =>
                        'Explore the inheritance cross',
                      ExampleModelKind.titration =>
                        'Explore the titration equivalence point',
                      ExampleModelKind.transcription =>
                        'Explore DNA transcription',
                      ExampleModelKind.mitosis => 'Explore chromosome copies',
                      ExampleModelKind.selection =>
                        'Explore variation across generations',
                      ExampleModelKind.visualizationInput =>
                        'Explore a supported model',
                    },
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  Text(e.modelInstruction!),
                  const SizedBox(height: 8),
                  SelectableText(e.modelInput!),
                  const SizedBox(height: 8),
                  FilledButton.icon(
                    key: const ValueKey('load-example-model'),
                    onPressed: () {
                      switch (e.modelKind) {
                        case ExampleModelKind.energyTransfer:
                          Navigator.of(context).push<void>(
                            MaterialPageRoute<void>(
                              builder: (_) => EnergyTransferStudyScreen(
                                initial: EnergyTransferStudy.parse(
                                  e.modelInput!,
                                ),
                              ),
                            ),
                          );
                          break;
                        case ExampleModelKind.hardyWeinberg:
                          Navigator.of(context).push<void>(
                            MaterialPageRoute<void>(
                              builder: (_) => HardyWeinbergStudyScreen(
                                initial: HardyWeinbergStudy.parse(
                                  e.modelInput!,
                                ),
                              ),
                            ),
                          );
                          break;
                        case ExampleModelKind.markRecapture:
                          Navigator.of(context).push<void>(
                            MaterialPageRoute<void>(
                              builder: (_) => MarkRecaptureStudyScreen(
                                initial: MarkRecaptureStudy.parse(
                                  e.modelInput!,
                                ),
                              ),
                            ),
                          );
                          break;
                        case ExampleModelKind.limitingReactant:
                          Navigator.of(context).push<void>(
                            MaterialPageRoute<void>(
                              builder: (_) => LimitingReactantStudyScreen(
                                initial: LimitingReactantStudy.parse(
                                  e.modelInput!,
                                ),
                              ),
                            ),
                          );
                          break;
                        case ExampleModelKind.moles:
                          Navigator.of(context).push<void>(
                            MaterialPageRoute<void>(
                              builder: (_) => MolesStudyScreen(
                                initial: MolesStudy.parse(e.modelInput!),
                              ),
                            ),
                          );
                          break;
                        case ExampleModelKind.particleCount:
                          Navigator.of(context).push<void>(
                            MaterialPageRoute<void>(
                              builder: (_) => ParticleCountStudyScreen(
                                initial: ParticleCountStudy.parse(
                                  e.modelInput!,
                                ),
                              ),
                            ),
                          );
                          break;
                        case ExampleModelKind.punnettSquare:
                          Navigator.of(context).push<void>(
                            MaterialPageRoute<void>(
                              builder: (_) => PunnettSquareStudyScreen(
                                initial: PunnettSquareStudy.parse(
                                  e.modelInput!,
                                ),
                              ),
                            ),
                          );
                          break;
                        case ExampleModelKind.titration:
                          Navigator.of(context).push<void>(
                            MaterialPageRoute<void>(
                              builder: (_) => TitrationStudyScreen(
                                initial: TitrationStudy.parse(e.modelInput!),
                              ),
                            ),
                          );
                          break;
                        case ExampleModelKind.transcription:
                          Navigator.of(context).push<void>(
                            MaterialPageRoute<void>(
                              builder: (_) => TranscriptionStudyScreen(
                                initial: TranscriptionStudy.parse(
                                  e.modelInput!,
                                ),
                              ),
                            ),
                          );
                          break;
                        case ExampleModelKind.mitosis:
                          Navigator.of(context).push<void>(
                            MaterialPageRoute<void>(
                              builder: (_) => MitosisStudyScreen(
                                initial: MitosisStudy.parse(e.modelInput!),
                              ),
                            ),
                          );
                          break;
                        case ExampleModelKind.selection:
                          Navigator.of(context).push<void>(
                            MaterialPageRoute<void>(
                              builder: (_) => SelectionStudyScreen(
                                initial: SelectionStudy.parse(e.modelInput!),
                              ),
                            ),
                          );
                          break;
                        case ExampleModelKind.visualizationInput:
                          Navigator.pop(context, e.modelInput);
                          break;
                      }
                    },
                    icon: const Icon(Icons.science_outlined),
                    label: Text(
                      e.modelKind == ExampleModelKind.visualizationInput
                          ? 'Load model input'
                          : 'Open interactive model',
                    ),
                  ),
                  if (e.modelKind == ExampleModelKind.visualizationInput)
                    const Text(
                      'This opens the validated model input for review; it does not replace your original notebook.',
                    ),
                ] else
                  const Text(
                    'Worked example only. An interactive model for this question is not implemented yet.',
                    key: ValueKey('example-no-model'),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
