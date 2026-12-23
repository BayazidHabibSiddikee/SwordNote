import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/providers/auth_providers.dart';
import '../../canvas/models/canvas_note.dart';
import '../domain/recall_excerpt.dart';

class RecallExcerptScreen extends ConsumerStatefulWidget {
  const RecallExcerptScreen({
    super.key,
    required this.excerpt,
    required this.sectionTitle,
    required this.owner,
    required this.onSave,
  });

  final RecallExcerpt excerpt;
  final String sectionTitle;
  final String? owner;

  /// Returns false when this exact question/answer pair already exists.
  final Future<bool> Function(CanvasFlashcard) onSave;

  @override
  ConsumerState<RecallExcerptScreen> createState() =>
      _RecallExcerptScreenState();
}

class _RecallExcerptScreenState extends ConsumerState<RecallExcerptScreen> {
  final _question = TextEditingController();
  bool _saving = false, _invalidated = false, _confirming = false;
  String? _error;

  bool get _sameProfile {
    final auth = ref.read(authUserProvider).asData;
    return !_invalidated && auth != null && auth.value?.id == widget.owner;
  }

  @override
  void dispose() {
    _question.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !_sameProfile) return;
    final CanvasFlashcard card;
    try {
      card = widget.excerpt.card(_question.text);
    } on FormatException catch (e) {
      setState(() => _error = e.message);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final added = await widget.onSave(card);
      if (!mounted) return;
      if (!_sameProfile) return;
      Navigator.of(context)
          .pop(added ? 'Study card saved.' : 'This exact card already exists.');
    } catch (_) {
      if (mounted && _sameProfile) {
        setState(
          () => _error = 'Could not save card. Your question is retained; retry or check notebook storage.',
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _leave(bool didPop, Object? result) async {
    if (didPop ||
        _saving ||
        _confirming ||
        _question.text.isEmpty ||
        _invalidated)
      return;
    _confirming = true;
    final discard = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Discard unsaved question?'),
        content: const Text('The original passage remains in your note.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep editing'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    _confirming = false;
    if (mounted && discard == true) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authUserProvider).asData;
    final valid =
        !_invalidated && auth != null && auth.value?.id == widget.owner;
    ref.listen(authUserProvider, (previous, next) {
      if (next.asData == null || next.asData!.value?.id != widget.owner) {
        if (mounted) {
          setState(() {
            _invalidated = true;
            _question.clear();
            _error = null;
          });
        }
      }
    });
    return PopScope(
      canPop: !_saving && (_invalidated || _question.text.isEmpty),
      onPopInvokedWithResult: _leave,
      child: Scaffold(
        appBar: AppBar(title: const Text('Recall from study text')),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: !valid
                  ? const Padding(
                      padding: EdgeInsets.all(16),
                      child: Text(
                        'Profile unavailable. Return to the notebook and start again.',
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        Text(
                          widget.sectionTitle.isEmpty
                              ? 'Untitled section'
                              : widget.sectionTitle,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Write your own question for the selected passage. The answer is copied exactly; no AI generates or grades it.',
                        ),
                        const SizedBox(height: 16),
                        TextField(
                          key: const ValueKey('excerpt-question'),
                          controller: _question,
                          enabled: !_saving,
                          onChanged: (_) => setState(() => _error = null),
                          maxLength: RecallExcerpt.maxQuestion,
                          minLines: 2,
                          maxLines: 4,
                          decoration: const InputDecoration(
                            labelText: 'Your question',
                            hintText: 'What relationship, definition or result should I recall?',
                            border: OutlineInputBorder(),
                          ),
                        ),
                        FilledButton.icon(
                          key: const ValueKey('save-excerpt-card'),
                          onPressed: _saving || _question.text.trim().isEmpty
                              ? null
                              : _save,
                          icon: const Icon(Icons.psychology_outlined),
                          label: Text(_saving ? 'Saving…' : 'Save recall card'),
                        ),
                        if (_error != null)
                          Semantics(
                            liveRegion: true,
                            child: Text(
                              _error!,
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.error,
                              ),
                            ),
                          ),
                        const SizedBox(height: 16),
                        Text(
                          'Answer · exact excerpt',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 8),
                        SelectableText(
                          widget.excerpt.text,
                          key: const ValueKey('excerpt-answer'),
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'This is a snapshot, not a live link. Find the new card in Study cards and the revision planner. Your typed study section remains unchanged.',
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
