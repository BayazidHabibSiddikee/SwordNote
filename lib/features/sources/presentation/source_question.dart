import 'package:flutter/material.dart';

import '../domain/study_source.dart';
import '../domain/saved_source_question.dart';
import '../../science_lab/text_visualization_screen.dart';

/// A question is always an exact excerpt of an identified source. The
/// editable solver draft is separate; neither marks nor original text change.
Future<void> openSourceQuestion(
  BuildContext context,
  StudySource source, {
  int initialLine = 1,
  int? endLine,
  SourceAnnotation? annotation,
  Future<void> Function(SourceAnnotation, String)? onSaveQuestion,
}) async {
  SourceAnnotation? selected = annotation;
  if (selected == null) {
    selected = await showDialog<SourceAnnotation>(
      context: context,
      builder: (_) => _QuestionRangeDialog(
        source: source,
        line: initialLine,
        endLine: endLine ?? initialLine,
      ),
    );
  }
  if (!context.mounted || selected == null) return;
  // This validates the source ID, digest and exact quote (including line breaks).
  try {
    selected.studyText(source);
  } on FormatException {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'The marked question no longer matches its original source.',
        ),
      ),
    );
    return;
  }
  final excerpt = selected;
  await Navigator.of(context).push<void>(
    MaterialPageRoute(
      builder: (_) => TextVisualizationScreen(
        initialText: excerpt.quote,
        onSaveSourceQuestion: source.draft.isPdfPage && onSaveQuestion != null
            ? (reviewed) => onSaveQuestion(excerpt, reviewed)
            : null,
        sourceQuestionReference: _SourceQuestionReference(
          source: source,
          excerpt: excerpt,
        ),
      ),
    ),
  );
}

/// Reopen the immutable snapshot in the normal offline review composer.
Future<void> openSavedSourceQuestion(
  BuildContext context,
  SavedSourceQuestion question,
) => Navigator.of(context).push<void>(
  MaterialPageRoute(
    builder: (_) => TextVisualizationScreen(
      initialText: question.reviewed,
      sourceQuestionReference: _QuestionReference(
        title: '${question.sourceTitle} · ${question.anchor}',
        quote: question.quote,
        origin: question.origin,
      ),
    ),
  ),
);

class _QuestionRangeDialog extends StatefulWidget {
  const _QuestionRangeDialog({
    required this.source,
    required this.line,
    required this.endLine,
  });
  final StudySource source;
  final int line, endLine;

  @override
  State<_QuestionRangeDialog> createState() => _QuestionRangeDialogState();
}

class _QuestionRangeDialogState extends State<_QuestionRangeDialog> {
  late final _from = TextEditingController(text: '${widget.line}');
  late final _to = TextEditingController(text: '${widget.endLine}');

  SourceAnnotation? get _excerpt {
    final start = int.tryParse(_from.text), end = int.tryParse(_to.text);
    if (start == null || end == null) return null;
    try {
      return SourceAnnotation.create(
        widget.source,
        id: 'question-preview',
        start: start,
        end: end,
        comment: '',
      );
    } on FormatException {
      return null;
    }
  }

  @override
  void dispose() {
    _from.dispose();
    _to.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final excerpt = _excerpt;
    return AlertDialog(
      title: const Text('Select question lines'),
      scrollable: true,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${widget.source.draft.title} · ${widget.source.lines.length} lines',
          ),
          const Text(
            'Choose all lines of one question. Compare the excerpt with the original page.',
          ),
          Row(
            children: [
              Expanded(
                child: TextField(
                  key: const ValueKey('question-start'),
                  controller: _from,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'From line'),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  key: const ValueKey('question-end'),
                  controller: _to,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'To line'),
                  onChanged: (_) => setState(() {}),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (excerpt == null)
            const Text(
              'Choose 1–20 nonempty source lines (up to 4000 characters).',
            )
          else
            SelectableText(
              excerpt.quote,
              key: const ValueKey('question-excerpt'),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: excerpt == null
              ? null
              : () => Navigator.pop(context, excerpt),
          child: const Text('Review question'),
        ),
      ],
    );
  }
}

class _SourceQuestionReference extends StatelessWidget {
  const _SourceQuestionReference({required this.source, required this.excerpt});
  final StudySource source;
  final SourceAnnotation excerpt;

  @override
  Widget build(BuildContext context) => _QuestionReference(
    title: '${source.draft.title} · ${excerpt.anchor}',
    quote: excerpt.quote,
    origin: source.draft.origin,
  );
}

class _QuestionReference extends StatelessWidget {
  const _QuestionReference({
    required this.title,
    required this.quote,
    required this.origin,
  });
  final String title, quote, origin;
  @override
  Widget build(BuildContext context) => ExpansionTile(
    key: const ValueKey('source-question-reference'),
    initiallyExpanded: true,
    title: Text(title),
    subtitle: const Text('Original excerpt — read only'),
    children: [
      Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SelectableText(
              quote,
              key: const ValueKey('source-question-original'),
            ),
            const SizedBox(height: 8),
            Text(origin, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
    ],
  );
}
