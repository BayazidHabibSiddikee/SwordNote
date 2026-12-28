import 'package:flutter/material.dart';
import 'package:swordnote/features/canvas/models/canvas_note.dart';
import '../domain/revision_planner.dart';

/// A note's existing local flashcards form the deck. No network or AI is used.
class StudyCardsScreen extends StatefulWidget {
  const StudyCardsScreen({
    super.key,
    required this.noteTitle,
    required this.cards,
    required this.onSave,
    this.recognizedText = '',
    this.onReview,
  });

  final String noteTitle;
  final List<CanvasFlashcard> cards;
  final String recognizedText;
  final Future<bool> Function(List<CanvasFlashcard>) onSave;
  final Future<void> Function(CanvasFlashcard, RecallRating)? onReview;

  @override
  State<StudyCardsScreen> createState() => _StudyCardsScreenState();
}

class _StudyCardsScreenState extends State<StudyCardsScreen> {
  late List<CanvasFlashcard> _cards = List.of(widget.cards);
  bool _saving = false;
  bool _saveFailed = false;

  Future<void> _persist(List<CanvasFlashcard> cards) async {
    if (_saving) return;
    setState(() {
      _cards = List.of(cards);
      _saving = true;
      _saveFailed = false;
    });
    bool saved = false;
    try {
      saved = await widget.onSave(List.unmodifiable(cards));
    } catch (_) {
      saved = false;
    }
    if (!mounted) return;
    setState(() {
      _saving = false;
      _saveFailed = !saved;
    });
  }

  Future<void> _edit([int? index]) async {
    final existing = index == null ? null : _cards[index];
    final result = await showDialog<CanvasFlashcard>(
      context: context,
      builder: (_) => _CardEditor(existing: existing),
    );
    if (!mounted || result == null) return;
    final next = List<CanvasFlashcard>.of(_cards);
    if (index == null) {
      next.add(result);
    } else {
      next[index] = result;
    }
    await _persist(next);
  }

  Future<void> _delete(int index) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove this study card?'),
        content: const Text('Your notebook and ink will stay unchanged.'),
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
    await _persist(List.of(_cards)..removeAt(index));
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: Scaffold(
      appBar: AppBar(title: const Text('Study cards')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  widget.noteTitle,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 6),
                Text(
                  '${_cards.length} cards · saved with this note · works offline',
                ),
                const SizedBox(height: 12),
                const Text(
                  'Turn a concept, equation or definition into a question. Recall the answer before revealing it.',
                ),
                const SizedBox(height: 16),
                if (_saving) const LinearProgressIndicator(),
                if (_saveFailed)
                  Card(
                    child: ListTile(
                      title: const Text('Cards are not saved yet'),
                      subtitle: const Text(
                        'Keep your note open and retry the local save.',
                      ),
                      trailing: TextButton(
                        onPressed: _saving ? null : () => _persist(_cards),
                        child: const Text('Retry'),
                      ),
                    ),
                  ),
                FilledButton.icon(
                  onPressed: _saving ? null : () => _edit(),
                  icon: const Icon(Icons.add),
                  label: const Text('New study card'),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _cards.isEmpty || _saving || _saveFailed
                      ? null
                      : () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => StudyReviewScreen(
                              cards: List.unmodifiable(_cards),
                              onRate: widget.onReview == null
                                  ? null
                                  : (entry, rating) =>
                                        widget.onReview!(entry.card, rating),
                            ),
                          ),
                        ),
                  icon: const Icon(Icons.psychology_outlined),
                  label: const Text('Start recall practice'),
                ),
                if (widget.recognizedText.trim().isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Card(
                    child: ExpansionTile(
                      title: const Text('Recognized notebook text'),
                      subtitle: const Text(
                        'Reference while writing your own cards',
                      ),
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: SelectableText(widget.recognizedText),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                if (_cards.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(20),
                      child: Text(
                        'No study cards yet. Add your first question and answer.',
                      ),
                    ),
                  ),
                for (var i = 0; i < _cards.length; i++)
                  Card(
                    child: ListTile(
                      title: Text(
                        _cards[i].front,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: const Text('Tap to edit question and answer'),
                      onTap: _saving ? null : () => _edit(i),
                      trailing: IconButton(
                        tooltip: 'Remove study card ${i + 1}',
                        onPressed: _saving ? null : () => _delete(i),
                        icon: const Icon(Icons.delete_outline),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _CardEditor extends StatefulWidget {
  const _CardEditor({this.existing});
  final CanvasFlashcard? existing;
  @override
  State<_CardEditor> createState() => _CardEditorState();
}

class _CardEditorState extends State<_CardEditor> {
  late final _front = TextEditingController(text: widget.existing?.front);
  late final _back = TextEditingController(text: widget.existing?.back);
  final _form = GlobalKey<FormState>();

  @override
  void dispose() {
    _front.dispose();
    _back.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.existing == null ? 'New study card' : 'Edit study card'),
    content: Form(
      key: _form,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              key: const ValueKey('study-card-question'),
              controller: _front,
              maxLength: 300,
              minLines: 1,
              maxLines: 4,
              decoration: const InputDecoration(labelText: 'Question'),
              validator: (value) => value == null || value.trim().isEmpty
                  ? 'Write a question.'
                  : null,
            ),
            TextFormField(
              key: const ValueKey('study-card-answer'),
              controller: _back,
              maxLength: 1500,
              minLines: 2,
              maxLines: 6,
              decoration: const InputDecoration(labelText: 'Answer'),
              validator: (value) => value == null || value.trim().isEmpty
                  ? 'Write an answer.'
                  : null,
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () {
          if (_form.currentState!.validate()) {
            Navigator.pop(
              context,
              CanvasFlashcard(
                front: _front.text.trim(),
                back: _back.text.trim(),
              ),
            );
          }
        },
        child: const Text('Save card'),
      ),
    ],
  );
}

/// Recall practice is session-based; it never claims long-term mastery.
class StudyReviewScreen extends StatefulWidget {
  const StudyReviewScreen({
    super.key,
    this.cards = const [],
    this.entries,
    this.onRate,
    this.returnLabel = 'Back to deck',
  });
  final List<CanvasFlashcard> cards;
  final List<ReviewCard>? entries;
  final String returnLabel;
  final Future<void> Function(ReviewCard, RecallRating)? onRate;
  @override
  State<StudyReviewScreen> createState() => _StudyReviewScreenState();
}

class _StudyReviewScreenState extends State<StudyReviewScreen> {
  late List<ReviewCard> _round = List.of(
    widget.entries ??
        widget.cards.map(
          (card) => ReviewCard(noteId: '', noteTitle: '', card: card),
        ),
  );
  final List<ReviewCard> _again = [];
  int _index = 0;
  int _known = 0;
  bool _revealed = false;
  bool _savingRating = false;
  String? _ratingError;

  Future<void> _score(bool known) async {
    if (!_revealed || _index >= _round.length || _savingRating) return;
    final entry = _round[_index];
    if (widget.onRate != null) {
      setState(() {
        _savingRating = true;
        _ratingError = null;
      });
      try {
        await widget.onRate!(
          entry,
          known ? RecallRating.recalled : RecallRating.again,
        );
      } catch (_) {
        if (mounted)
          setState(() {
            _savingRating = false;
            _ratingError =
                'Rating was not saved. Your card is unchanged; retry.';
          });
        return;
      }
      if (!mounted) return;
    }
    setState(() {
      _savingRating = false;
      if (known) {
        _known++;
      } else {
        _again.add(_round[_index]);
      }
      _index++;
      _revealed = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final finished = _index >= _round.length;
    return PopScope(
      canPop: !_savingRating,
      child: Scaffold(
        appBar: AppBar(title: const Text('Recall practice')),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  Text(
                    finished
                        ? 'Round complete'
                        : 'Card ${_index + 1} of ${_round.length}',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 12),
                  LinearProgressIndicator(
                    value: _round.isEmpty ? 1 : _index / _round.length,
                  ),
                  const SizedBox(height: 20),
                  if (finished) ...[
                    Text(
                      'Recalled: $_known · Practice again: ${_again.length}',
                    ),
                    const SizedBox(height: 8),
                    Text(
                      widget.onRate == null
                          ? 'These are your self-ratings for this round, not a saved mastery score.'
                          : 'Ratings and next review times saved locally. These are self-ratings, not mastery scores.',
                    ),
                    const SizedBox(height: 16),
                    if (_again.isNotEmpty)
                      FilledButton(
                        onPressed: () => setState(() {
                          _round = List.of(_again);
                          _again.clear();
                          _index = _known = 0;
                          _revealed = false;
                        }),
                        child: const Text('Review missed cards'),
                      ),
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: Text(widget.returnLabel),
                    ),
                  ] else ...[
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('QUESTION'),
                            const SizedBox(height: 12),
                            SelectableText(
                              _round[_index].card.front,
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            if (_revealed) ...[
                              const Divider(height: 32),
                              const Text('ANSWER'),
                              const SizedBox(height: 8),
                              SelectableText(_round[_index].card.back),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (_savingRating) const LinearProgressIndicator(),
                    if (_ratingError != null) Text(_ratingError!),
                    if (!_revealed)
                      FilledButton(
                        onPressed: () => setState(() => _revealed = true),
                        child: const Text('Reveal answer'),
                      )
                    else ...[
                      OutlinedButton(
                        onPressed: _savingRating ? null : () => _score(false),
                        child: const Text('Practice again'),
                      ),
                      const SizedBox(height: 8),
                      FilledButton(
                        onPressed: _savingRating ? null : () => _score(true),
                        child: const Text('I recalled it'),
                      ),
                    ],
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
