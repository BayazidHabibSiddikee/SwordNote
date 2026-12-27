import 'package:flutter/material.dart';

import '../data/pdf_source_importer.dart';
import '../data/pdf_text_search.dart';
import 'pdf_search_screen.dart';
import 'source_question.dart';
import '../domain/study_source.dart';

/// Temporary page workspace. Only the explicitly selected extracted page
/// becomes a normal immutable notebook source after the caller confirms.
class PdfStudyReaderScreen extends StatefulWidget {
  const PdfStudyReaderScreen({
    super.key,
    required this.session,
    this.initialPage = 1,
    this.onPageRead,
  });
  final int initialPage;
  final Future<void> Function(int)? onPageRead;
  final PdfStudySession session;
  @override
  State<PdfStudyReaderScreen> createState() => _PdfStudyReaderScreenState();
}

class _PdfStudyReaderScreenState extends State<PdfStudyReaderScreen> {
  late final TextEditingController _jump;
  PdfStudyPage? _page;
  PdfSearchHit? _hit;
  (int, int)? _selectedQuestionLines;
  int _requested = 1;
  bool _busy = true;
  String? _error;
  @override
  void initState() {
    super.initState();
    _jump = TextEditingController(text: '${widget.initialPage}');
    _read(widget.initialPage);
  }

  @override
  void dispose() {
    _jump.dispose();
    super.dispose();
  }

  Future<void> _read(int number, {PdfSearchHit? hit}) async {
    if (number < 1 || number > widget.session.pageCount) return;
    setState(() {
      _busy = true;
      _requested = number;
      _page = null;
      _hit = null;
      _selectedQuestionLines = null;
      _error = null;
      _jump.text = '$number';
    });
    try {
      final page = await widget.session.readPage(number);
      if (!mounted) return;
      if (page.number != number) throw StateError('Page identity mismatch.');
      setState(() {
        _page = page;
        if (hit != null &&
            page.source?.digest == hit.digest &&
            hit.page == number &&
            hit.line > 0 &&
            hit.line <= page.source!.body.split('\n').length) {
          _hit = hit;
        } else if (hit != null) {
          _error = 'The extracted text changed. Check the page before citing.';
        }
      });
      if (widget.onPageRead != null &&
          (page.source != null || page.preview != null)) {
        try {
          await widget.onPageRead!(number);
        } catch (_) {
          if (mounted)
            setState(
              () => _error =
                  'Page opened, but reading position could not be saved.',
            );
        }
      }
    } catch (_) {
      if (mounted)
        setState(
          () => _error = 'Could not read this page. You can retry or choose a different page.',
        );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openSearch() async {
    if (_busy) return;
    final hit = await Navigator.of(context).push<PdfSearchHit>(
      MaterialPageRoute(
        builder: (_) => PdfSearchScreen(session: widget.session),
      ),
    );
    if (mounted && hit != null) await _read(hit.page, hit: hit);
  }

  void _markQuestionText(TextSelection selection, StudySourceDraft source) {
    if (!mounted || _page?.source?.digest != source.digest) return;
    // The PDF text selection indexes the exact extracted string. Expand
    // to complete lines for review rather than guessing question boundaries.
    if (!selection.isValid || selection.isCollapsed ||
        selection.start < 0 || selection.end > source.body.length) return;
    int lineAt(int offset) =>
        1 + '\n'.allMatches(source.body.substring(0, offset)).length;
    final selected = (lineAt(selection.start), lineAt(selection.end - 1));
    if (_selectedQuestionLines != selected) {
      setState(() => _selectedQuestionLines = selected);
    }
  }

  void _go() {
    if (_busy) return;
    final page = int.tryParse(_jump.text.trim());
    if (page == null || page < 1 || page > widget.session.pageCount) {
      setState(
        () => _error =
            'Enter a physical page number from 1 to ${widget.session.pageCount}.',
      );
      return;
    }
    FocusScope.of(context).unfocus();
    _read(page);
  }

  @override
  Widget build(BuildContext context) {
    final page = _page;
    final source = page?.source;
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Read PDF page'),
          actions: [
            IconButton(
              tooltip: 'Search all PDF pages',
              onPressed: _busy ? null : _openSearch,
              icon: const Icon(Icons.search),
            ),
          ],
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  widget.session.filename,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                Text(
                  'Physical page $_requested of ${widget.session.pageCount}',
                  key: const ValueKey('pdf-page-index'),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: !_busy && _requested > 1
                          ? () => _read(_requested - 1)
                          : null,
                      icon: const Icon(Icons.chevron_left),
                      label: const Text('Previous'),
                    ),
                    OutlinedButton.icon(
                      onPressed: !_busy && _requested < widget.session.pageCount
                          ? () => _read(_requested + 1)
                          : null,
                      icon: const Icon(Icons.chevron_right),
                      label: const Text('Next'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        key: const ValueKey('pdf-page-jump'),
                        controller: _jump,
                        enabled: !_busy,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Physical page number',
                        ),
                        onSubmitted: (_) => _go(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: _busy ? null : _go,
                      child: const Text('Go'),
                    ),
                  ],
                ),
                if (_busy)
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: LinearProgressIndicator(
                      semanticsLabel: 'Reading PDF page',
                    ),
                  ),
                if (_error != null) ...[
                  Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                  if (page == null)
                    TextButton(
                      onPressed: _busy ? null : () => _read(_requested),
                      child: const Text('Retry page'),
                    ),
                ],
                if (page != null) ...[
                  if (_hit != null && source != null)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Search match · extracted line ${_hit!.line}'),
                            SelectableText(
                              source.body.split('\n')[_hit!.line - 1],
                            ),
                            const Text(
                              'Use this page as source to save and cite this line.',
                            ),
                          ],
                        ),
                      ),
                    ),
                  const SizedBox(height: 12),
                  Text(
                    'Rendered page preview',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  if (page.preview != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Image.memory(
                        page.preview!,
                        key: ValueKey('pdf-preview-${page.number}'),
                        fit: BoxFit.contain,
                        semanticLabel:
                            'PDF physical page ${page.number} rendered preview',
                      ),
                    )
                  else
                    Text(page.previewIssue ?? 'Preview unavailable.'),
                  const SizedBox(height: 12),
                  Text(
                    'Extracted page text',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const Text(
                    'Text order and line breaks come from the PDF engine. Select question text, then study the marked lines. Compare with the rendered page first.',
                  ),
                  const SizedBox(height: 8),
                  if (source == null)
                    Text(page.textIssue ?? 'No extractable page text.')
                  else ...[
                    OutlinedButton.icon(
                      key: const ValueKey('pdf-study-question'),
                      icon: const Icon(Icons.school_outlined),
                      onPressed: _busy ? null : () => openSourceQuestion(
                        context,
                        StudySource(id: 'temporary-pdf-page', noteId: 'temporary', draft: source),
                        initialLine: _selectedQuestionLines?.$1 ?? _hit?.line ?? 1,
                        endLine: _selectedQuestionLines?.$2,
                      ),
                      label: Text(_selectedQuestionLines == null ? 'Study a question' : 'Study marked lines ${_selectedQuestionLines!.$1}–${_selectedQuestionLines!.$2}'),
                    ),
                    SelectableText(
                      source.body,
                      key: const ValueKey('pdf-page-text'),
                      onSelectionChanged: (selection, _) => _markQuestionText(selection, source),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      source.origin,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const Text(
                      'Add this page to the notebook, then select exact lines and write study comments in Reading Sources. The original PDF stays only if you also save it to the bookshelf.',
                    ),
                  ],
                ],
                const SizedBox(height: 16),
                FilledButton.icon(
                  key: const ValueKey('pdf-select-page'),
                  onPressed: !_busy && source != null
                      ? () => Navigator.of(context).pop(source)
                      : null,
                  icon: const Icon(Icons.bookmark_add_outlined),
                  label: const Text('Add page to notebook'),
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
