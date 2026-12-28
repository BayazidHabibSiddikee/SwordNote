import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:swordnote/features/canvas/models/study_content.dart';

import '../../study/domain/recall_excerpt.dart';
import '../../sources/domain/saved_source_question.dart';

class StudyContentScreen extends StatefulWidget {
  const StudyContentScreen({
    super.key,
    required this.noteTitle,
    required this.initial,
    required this.onSave,
    required this.onVisualize,
    this.onExport,
    this.onRecall,
    this.onOpenQuestion,
  });

  final String noteTitle;
  final StudyContent initial;
  final Future<void> Function(StudyContent, StudyContent expected) onSave;
  final Future<void> Function(String) onVisualize;
  final Future<void> Function(StudyContent)? onExport;
  final Future<void> Function(String, RecallExcerpt)? onRecall;
  final Future<void> Function(SavedSourceQuestion)? onOpenQuestion;

  @override
  State<StudyContentScreen> createState() => _StudyContentScreenState();
}

enum _ConflictChoice { copyAndReload, discard }

class _DraftSection {
  _DraftSection(StudySection section)
    : question = section.question,
      title = TextEditingController(text: section.title),
      text = TextEditingController(text: section.text);
  final TextEditingController title, text;
  final SavedSourceQuestion? question;
  StudySection snapshot() => question == null
      ? StudySection(title: title.text, text: text.text)
      : StudySection.savedQuestion(question!);
  void dispose() {
    title.dispose();
    text.dispose();
  }
}

class _StudyContentScreenState extends State<StudyContentScreen>
    with WidgetsBindingObserver {
  static const suggestions = [
    'Mathematics',
    'Physics',
    'Chemistry',
    'Biology',
    'Engineering',
    'Computing',
    'History',
    'Languages',
    'Economics',
    'Art',
  ];
  late final List<_DraftSection> _drafts;
  late final List<String> _subjects;
  final _tag = TextEditingController();
  final _deleted = <_DraftSection>[];
  Timer? _idle;
  Future<bool>? _inFlight;
  int _revision = 0, _savedRevision = 0;
  bool _saving = false,
      _leaving = false,
      _exporting = false,
      _recalling = false,
      _openingQuestion = false,
      _reviewingConflict = false;
  String? _error, _tagError;
  late StudyContent _baseline;
  StudyContentConflict? _conflict;
  bool get _dirty => _savedRevision != _revision;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _baseline = widget.initial;
    _drafts = widget.initial.sections.map(_DraftSection.new).toList();
    _subjects = List.of(widget.initial.subjects);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _idle?.cancel();
    for (final section in [..._drafts, ..._deleted]) {
      section.dispose();
    }
    _tag.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      if (_dirty) unawaited(_save());
    }
  }

  void _changed() {
    if (!mounted || widget.initial.unavailable) return;
    setState(() {
      _revision++;
      if (_conflict == null) _error = null;
    });
    _idle?.cancel();
    if (_conflict != null) return;
    _idle = Timer(const Duration(milliseconds: 1800), () {
      if (mounted && _dirty) unawaited(_save());
    });
  }

  Future<bool> _save() {
    if (widget.initial.unavailable || _conflict != null)
      return Future.value(false);
    if (_inFlight != null) return _inFlight!;
    if (!_dirty) return Future.value(true);
    _idle?.cancel();
    return _inFlight = Future<bool>.microtask(_drain);
  }

  Future<bool> _drain() async {
    if (!mounted) {
      _inFlight = null;
      return false;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      do {
        final revision = _revision;
        final snapshot = StudyContent.create([
          for (final s in _drafts) s.snapshot(),
        ], _subjects);
        await widget.onSave(snapshot, _baseline);
        _baseline = snapshot;
        if (!mounted) return true;
        setState(() {
          _savedRevision = revision;
        });
      } while (_dirty);
      return true;
    } on StudyContentConflict catch (conflict) {
      _idle?.cancel();
      if (mounted)
        setState(() {
          _conflict = conflict;
          _error =
              'Newer study text was saved elsewhere. Your draft is retained.';
        });
      return false;
    } on FormatException catch (e) {
      if (mounted) setState(() => _error = e.message);
      return false;
    } catch (_) {
      if (mounted)
        setState(
          () => _error =
              'Could not save study text. Your edits are retained; retry.',
        );
      return false;
    } finally {
      _inFlight = null;
      if (mounted) setState(() => _saving = false);
    }
  }

  String _draftText() => [
    if (_subjects.isNotEmpty) 'Subjects: ${_subjects.join(', ')}',
    for (final section in _drafts)
      '${section.title.text}\n${section.text.text}',
  ].join('\n\n');

  Future<void> _reviewConflict() async {
    final conflict = _conflict;
    if (conflict == null || _saving || _reviewingConflict) return;
    _reviewingConflict = true;
    final draftRevision = _revision;
    final draft = _draftText();
    final saved = conflict.current;
    try {
      final choice = await showDialog<_ConflictChoice>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Review newer saved study text'),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Your draft remains in the editor until you choose to copy it and load the saved version. Nothing is merged automatically.',
                ),
                const SizedBox(height: 12),
                const Text('Saved version at the time of conflict'),
                SelectableText(
                  [
                    if (saved.subjects.isNotEmpty)
                      'Subjects: ${saved.subjects.join(', ')}',
                    saved.searchableText,
                  ].join('\n\n'),
                ),
                const SizedBox(height: 12),
                const Text('Your unsaved draft'),
                SelectableText(draft),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Keep draft'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, _ConflictChoice.discard),
              child: const Text('Discard draft…'),
            ),
            FilledButton(
              onPressed: () =>
                  Navigator.pop(context, _ConflictChoice.copyAndReload),
              child: const Text('Copy draft and load saved version'),
            ),
          ],
        ),
      );
      if (!mounted ||
          choice == null ||
          _conflict != conflict ||
          _revision != draftRevision)
        return;
      if (choice == _ConflictChoice.discard) {
        final discard = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Discard your unsaved draft?'),
            content: const Text(
              'Only the saved version will remain. If you need your draft, keep it or copy it first.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Discard draft'),
              ),
            ],
          ),
        );
        if (!mounted || discard != true) return;
      } else {
        try {
          // Do not discard the draft if clipboard transfer fails.
          await Clipboard.setData(ClipboardData(text: draft));
        } catch (_) {
          if (mounted)
            setState(
              () => _error = 'Could not copy your draft. It is still here; try reviewing again.',
            );
          return;
        }
      }
      if (!mounted || _conflict != conflict) return;
      if (_revision != draftRevision) {
        setState(
          () => _error = 'Your draft changed while copying. Review it again.',
        );
        return;
      }
      setState(() {
        _deleted.addAll(_drafts);
        _drafts
          ..clear()
          ..addAll(saved.sections.map(_DraftSection.new));
        _subjects
          ..clear()
          ..addAll(saved.subjects);
        _baseline = saved;
        _savedRevision = ++_revision;
        _conflict = null;
        _error = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            choice == _ConflictChoice.copyAndReload
                ? 'Draft copied. Saved version loaded; review and paste edits you want to keep.'
                : 'Saved version loaded.',
          ),
        ),
      );
    } finally {
      _reviewingConflict = false;
    }
  }

  void _addSubject(String raw) {
    final label = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (label.isEmpty ||
        label.length > StudyContent.maxSubjectLength ||
        _subjects.length >= StudyContent.maxSubjects) {
      setState(() => _tagError = 'Enter 1–32 characters; up to 12 subjects.');
      return;
    }
    if (_subjects.any((s) => s.toLowerCase() == label.toLowerCase())) {
      setState(() => _tagError = 'This subject is already selected.');
      return;
    }
    _subjects.add(label);
    _tag.clear();
    setState(() => _tagError = null);
    _changed();
  }

  void _removeSubject(String label) {
    _subjects.remove(label);
    _changed();
  }

  Future<void> _removeSection(_DraftSection section) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove this typed section?'),
        content: const Text(
          'Your handwriting and other sections stay unchanged.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    _drafts.remove(section);
    _deleted.add(section);
    _changed();
  }

  Future<void> _visualize(_DraftSection section) async {
    final selection = section.text.selection;
    final text =
        selection.isValid &&
            !selection.isCollapsed &&
            selection.start >= 0 &&
            selection.end <= section.text.text.length
        ? selection.textInside(section.text.text)
        : section.text.text;
    if (text.trim().isEmpty) return;
    if (!await _save() || !mounted) return;
    FocusScope.of(context).unfocus();
    await widget.onVisualize(text);
  }

  Future<void> _reopenQuestion(_DraftSection section) async {
    final open = widget.onOpenQuestion;
    final question = section.question;
    if (open == null || question == null || _openingQuestion) return;
    setState(() => _openingQuestion = true);
    try {
      if (!await _save() || !mounted || !_drafts.contains(section)) return;
      FocusScope.of(context).unfocus();
      await open(question);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Question could not be opened. Return to the notebook and retry.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _openingQuestion = false);
    }
  }

  Future<void> _recall(_DraftSection section) async {
    if (_recalling || widget.onRecall == null) return;
    final source = section.text.text;
    final selection = section.text.selection;
    final title = section.title.text;
    try {
      final excerpt = RecallExcerpt.fromSelection(
        source,
        selection.start,
        selection.end,
      );
      setState(() => _recalling = true);
      if (!await _save() || !mounted || _dirty) return;
      if (!_drafts.contains(section) ||
          source != section.text.text ||
          title != section.title.text) {
        throw const FormatException(
          'The section changed. Select the passage again.',
        );
      }
      FocusScope.of(context).unfocus();
      await widget.onRecall!(title, excerpt);
    } on FormatException catch (error) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Cannot prepare recall card. Return to the notebook and retry.',
            ),
          ),
        );
    } finally {
      if (mounted) setState(() => _recalling = false);
    }
  }

  Future<void> _export() async {
    if (_exporting || widget.onExport == null || widget.initial.unavailable)
      return;
    setState(() => _exporting = true);
    try {
      if (!await _save() || !mounted || _dirty) return;
      final snapshot = StudyContent.create([
        for (final s in _drafts) s.snapshot(),
      ], _subjects);
      FocusScope.of(context).unfocus();
      await widget.onExport!(snapshot);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Cannot prepare study export. Return to the notebook and try again.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_dirty && !_saving,
    onPopInvokedWithResult: (didPop, _) async {
      if (didPop || _leaving) return;
      _leaving = true;
      try {
        if (await _save() && context.mounted && !_dirty)
          Navigator.of(context).pop();
      } finally {
        _leaving = false;
      }
    },
    child: Scaffold(
      appBar: AppBar(
        title: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Typed notes & subjects'),
            Text(
              _saving
                  ? 'Saving…'
                  : _conflict != null
                  ? 'Review conflict'
                  : _error != null
                  ? 'Save failed'
                  : _dirty
                  ? 'Unsaved changes'
                  : 'Local study text',
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ],
        ),
        actions: [
          if (widget.onExport != null)
            IconButton(
              tooltip: 'Export selected study text',
              onPressed:
                  _exporting ||
                      _saving ||
                      widget.initial.unavailable ||
                      _drafts.isEmpty
                  ? null
                  : _export,
              icon: const Icon(Icons.ios_share_outlined),
            ),
          IconButton(
            tooltip: _conflict == null
                ? 'Save study content'
                : 'Review save conflict',
            onPressed: _saving
                ? null
                : _conflict != null
                ? _reviewConflict
                : !_dirty
                ? null
                : () => _save(),
            icon: Icon(
              _conflict == null
                  ? Icons.save_outlined
                  : Icons.warning_amber_rounded,
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  widget.noteTitle,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Typed sections are separate from recognized ink. Text and subjects stay on this device.',
                ),
                if (widget.initial.unavailable)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Text(
                        'Saved study content cannot be read safely. It has not been overwritten.',
                      ),
                    ),
                  )
                else ...[
                  if (_error != null)
                    Card(
                      child: ListTile(
                        title: Text(_error!),
                        trailing: TextButton(
                          onPressed: _saving
                              ? null
                              : _conflict != null
                              ? _reviewConflict
                              : () => _save(),
                          child: Text(_conflict != null ? 'Review' : 'Retry'),
                        ),
                      ),
                    ),
                  const SizedBox(height: 16),
                  Text(
                    'Subjects and connections',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const Text('Choose more than one subject, or add your own.'),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      for (final subject in _subjects)
                        InputChip(
                          label: Text(subject),
                          onDeleted: () => _removeSubject(subject),
                        ),
                    ],
                  ),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      for (final subject in suggestions.where(
                        (s) => !_subjects.any(
                          (x) => x.toLowerCase() == s.toLowerCase(),
                        ),
                      ))
                        ActionChip(
                          label: Text(subject),
                          onPressed: () => _addSubject(subject),
                        ),
                    ],
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          key: const ValueKey('custom-subject'),
                          controller: _tag,
                          maxLength: StudyContent.maxSubjectLength,
                          decoration: InputDecoration(
                            labelText: 'Custom subject',
                            counterText: '',
                            errorText: _tagError,
                          ),
                          onSubmitted: _addSubject,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Add subject',
                        icon: const Icon(Icons.add_circle_outline),
                        onPressed: () => _addSubject(_tag.text),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Your typed study sections',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  if (_drafts.isEmpty)
                    const Text(
                      'Add a section for a definition, lecture summary, problem or project idea.',
                    ),
                  for (var i = 0; i < _drafts.length; i++)
                    _section(_drafts[i], i),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    key: const ValueKey('add-study-section'),
                    onPressed: _drafts.length >= StudyContent.maxSections
                        ? null
                        : () {
                            _drafts.add(
                              _DraftSection(
                                const StudySection(title: '', text: ''),
                              ),
                            );
                            _changed();
                          },
                    icon: const Icon(Icons.add),
                    label: const Text('Add typed section'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    ),
  );

  Widget _section(_DraftSection draft, int index) => Card(
    key: ObjectKey(draft),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Section ${index + 1}',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              IconButton(
                tooltip: 'Remove typed section ${index + 1}',
                onPressed: () => _removeSection(draft),
                icon: const Icon(Icons.delete_outline),
              ),
            ],
          ),
          if (draft.question != null) ...[
            Text(
              draft.title.text,
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const Text(
              'Saved PDF question · original and reviewed text retained',
            ),
            SelectableText(draft.question!.reviewed),
            if (widget.onOpenQuestion != null)
              FilledButton.tonalIcon(
                key: ValueKey('reopen-source-question-$index'),
                onPressed: _saving || _openingQuestion
                    ? null
                    : () => _reopenQuestion(draft),
                icon: const Icon(Icons.school_outlined),
                label: const Text('Practice or solve question'),
              ),
          ] else ...[
            TextField(
              key: ValueKey('study-section-title-$index'),
              controller: draft.title,
              maxLength: StudyContent.maxTitle,
              decoration: const InputDecoration(labelText: 'Section title'),
              onChanged: (_) => _changed(),
            ),
            TextField(
              key: ValueKey('study-section-text-$index'),
              controller: draft.text,
              maxLength: StudyContent.maxSectionText,
              minLines: 5,
              maxLines: 12,
              decoration: const InputDecoration(
                labelText: 'Study text',
                hintText: 'Explain what you learned or write an equation.',
              ),
              onChanged: (_) => _changed(),
            ),
            OutlinedButton.icon(
              onPressed: draft.text.text.trim().isEmpty || _saving
                  ? null
                  : () => _visualize(draft),
              icon: const Icon(Icons.auto_graph),
              label: const Text('Visualize typed text'),
            ),
            if (widget.onRecall != null) ...[
              OutlinedButton.icon(
                key: ValueKey('recall-typed-section-$index'),
                onPressed:
                    draft.text.text.trim().isEmpty || _saving || _recalling
                    ? null
                    : () => _recall(draft),
                icon: const Icon(Icons.psychology_outlined),
                label: const Text('Create recall card'),
              ),
              const Text(
                'Select a passage first, or use the whole section if it is short.',
              ),
            ],
          ],
        ],
      ),
    ),
  );
}
