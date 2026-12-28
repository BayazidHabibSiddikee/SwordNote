import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';

import '../data/pdf_source_importer.dart';
import '../data/pdf_text_search.dart';
import 'pdf_search_screen.dart';
import 'source_question.dart';
import 'pdf_raster_question_screen.dart';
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
  final _scroll = ScrollController();
  PdfStudyPage? _page;
  PdfSearchHit? _hit;
  (int, int)? _selectedQuestionLines;
  bool _markMode = false;
  Offset? _dragStart, _dragEnd;
  String? _markIssue;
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
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _read(int number, {PdfSearchHit? hit}) async {
    if (number < 1 || number > widget.session.pageCount) return;
    if (_scroll.hasClients) _scroll.jumpTo(0);
    setState(() {
      _busy = true;
      _requested = number;
      _page = null;
      _hit = null;
      _selectedQuestionLines = null;
      _markMode = false;
      _dragStart = _dragEnd = null;
      _markIssue = null;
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
    if (!mounted ||
        _page?.source?.digest != source.digest ||
        _page?.source?.origin != source.origin) {
      return;
    }
    // The PDF text selection indexes the exact extracted string. Expand
    // to complete lines for review rather than guessing question boundaries.
    if (!selection.isValid ||
        selection.isCollapsed ||
        selection.start < 0 ||
        selection.end > source.body.length) {
      return;
    }
    int lineAt(int offset) =>
        1 + '\n'.allMatches(source.body.substring(0, offset)).length;
    final selected = (lineAt(selection.start), lineAt(selection.end - 1));
    if (_selectedQuestionLines != selected) {
      setState(() => _selectedQuestionLines = selected);
    }
  }

  bool _canMark(PdfStudyPage? page, StudySourceDraft? source) =>
      page?.preview != null &&
      source != null &&
      (page!.markLayout?.matches(source) ?? false) &&
      (page.previewSize?.isFinite ?? false) &&
      !page.previewSize!.isEmpty;

  bool _canMarkRaster(PdfStudyPage? page, StudySourceDraft? source) =>
      page?.preview != null &&
      (page?.previewSize?.isFinite ?? false) &&
      !page!.previewSize!.isEmpty &&
      !_canMark(page, source);

  Future<void> _openRaster(PdfStudyPage page) async {
    if (_busy || _page != page) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) =>
            PdfRasterQuestionScreen(session: widget.session, page: page),
      ),
    );
  }

  void _toggleMarkMode() => setState(() {
    _markMode = !_markMode;
    _dragStart = _dragEnd = null;
    _markIssue = null;
  });

  Future<void> _reviewQuestion(StudySourceDraft source) => openSourceQuestion(
    context,
    StudySource(id: 'temporary-pdf-page', noteId: 'temporary', draft: source),
    initialLine: _selectedQuestionLines?.$1 ?? _hit?.line ?? 1,
    endLine: _selectedQuestionLines?.$2,
  );

  Widget _pagePreview(PdfStudyPage page, StudySourceDraft? source) {
    final layout = page.markLayout;
    final size = page.previewSize;
    final image = Image.memory(
      page.preview!,
      key: ValueKey('pdf-preview-${page.number}'),
      fit: BoxFit.contain,
      semanticLabel: 'PDF physical page ${page.number} rendered preview',
    );
    if (!_canMark(page, source)) return image;
    // _canMark has checked the provenance and the actual rendered image size.
    final markLayout = layout!;
    final imageSize = size!;
    final markSource = source!;
    final color = Theme.of(context).colorScheme.primary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              key: const ValueKey('pdf-mark-question'),
              onPressed: _toggleMarkMode,
              icon: Icon(_markMode ? Icons.close : Icons.highlight_alt),
              label: Text(_markMode ? 'Finish marking' : 'Mark question'),
            ),
            if (_selectedQuestionLines != null)
              TextButton(
                onPressed: () => setState(() {
                  _selectedQuestionLines = null;
                  _markIssue = null;
                }),
                child: const Text('Clear mark'),
              ),
            if (_selectedQuestionLines != null)
              FilledButton.tonal(
                key: const ValueKey('pdf-review-page-mark'),
                onPressed: () => _reviewQuestion(markSource),
                child: const Text('Review marked question'),
              ),
          ],
        ),
        if (_markMode)
          const Text(
            'Drag across the question on the page. Whole lines are marked for review. Use the top toolbar to finish marking and scroll.',
          ),
        if (_markIssue != null) Text(_markIssue!),
        AspectRatio(
          aspectRatio: imageSize.aspectRatio,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final w = constraints.maxWidth, h = constraints.maxHeight;
              Rect display(Rect r) => Rect.fromLTRB(
                r.left * w,
                r.top * h,
                r.right * w,
                r.bottom * h,
              );
              final selection = _selectedQuestionLines;
              final dragStart = _dragStart, dragEnd = _dragEnd;
              return GestureDetector(
                key: const ValueKey('pdf-mark-surface'),
                dragStartBehavior: DragStartBehavior.down,
                onPanStart: !_markMode
                    ? null
                    : (e) => setState(() {
                        _dragStart = _dragEnd = e.localPosition;
                        _selectedQuestionLines = null;
                        _markIssue = null;
                      }),
                onPanUpdate: !_markMode
                    ? null
                    : (e) => setState(() => _dragEnd = e.localPosition),
                onPanCancel: !_markMode
                    ? null
                    : () => setState(() => _dragStart = _dragEnd = null),
                onPanEnd: !_markMode
                    ? null
                    : (_) {
                        if (_dragStart == null || _dragEnd == null) return;
                        final band = Rect.fromPoints(
                          _dragStart!,
                          _dragEnd!,
                        ).inflate(5);
                        final normalized = Rect.fromLTRB(
                          band.left / w,
                          band.top / h,
                          band.right / w,
                          band.bottom / h,
                        );
                        final chosen = markLayout.select(
                          normalized,
                          markSource,
                        );
                        setState(() {
                          _dragStart = _dragEnd = null;
                          _selectedQuestionLines = chosen;
                          _markIssue = chosen == null
                              ? 'No clear question lines selected. Drag again or use extracted text.'
                              : null;
                        });
                      },
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    image,
                    if (selection != null)
                      for (final e in markLayout.lines.entries)
                        if (e.key >= selection.$1 && e.key <= selection.$2)
                          Positioned.fromRect(
                            rect: display(e.value),
                            child: IgnorePointer(
                              child: ColoredBox(
                                color: color.withValues(alpha: .24),
                              ),
                            ),
                          ),
                    if (dragStart != null && dragEnd != null)
                      Positioned.fromRect(
                        rect: Rect.fromPoints(dragStart, dragEnd).inflate(2),
                        child: IgnorePointer(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: color.withValues(alpha: .15),
                              border: Border.all(color: color),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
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
            if (!_busy && _canMarkRaster(page, source))
              IconButton(
                tooltip: 'Mark image question',
                onPressed: () => _openRaster(page!),
                icon: const Icon(Icons.crop),
              ),
            if (!_busy && _canMark(page, source))
              IconButton(
                tooltip: _markMode ? 'Finish page marking' : 'Mark on PDF page',
                onPressed: _toggleMarkMode,
                icon: Icon(_markMode ? Icons.close : Icons.highlight_alt),
              ),
            if (!_busy && source != null && _selectedQuestionLines != null)
              IconButton(
                tooltip: 'Review selected question',
                onPressed: () => _reviewQuestion(source),
                icon: const Icon(Icons.school_outlined),
              ),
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
              controller: _scroll,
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
                      child: _pagePreview(page, source),
                    )
                  else
                    Text(page.previewIssue ?? 'Preview unavailable.'),
                  if (_canMarkRaster(page, source))
                    OutlinedButton.icon(
                      key: const ValueKey('pdf-mark-raster-question'),
                      onPressed: _busy ? null : () => _openRaster(page),
                      icon: const Icon(Icons.crop),
                      label: const Text('Mark image question'),
                    ),
                  if (page.preview != null &&
                      source != null &&
                      !_canMark(page, source))
                    const Text(
                      'Page marking is unavailable for this layout. Select extracted text below instead.',
                    ),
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
                      onPressed: _busy ? null : () => _reviewQuestion(source),
                      label: Text(
                        _selectedQuestionLines == null
                            ? 'Study a question'
                            : 'Study marked lines ${_selectedQuestionLines!.$1}–${_selectedQuestionLines!.$2}',
                      ),
                    ),
                    SelectableText(
                      source.body,
                      key: const ValueKey('pdf-page-text'),
                      onSelectionChanged: (selection, _) =>
                          _markQuestionText(selection, source),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      source.origin,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const Text(
                      'Add this page to the notebook, then reopen it in Reading Sources to save reviewed questions or write study comments. The original PDF stays only if you also save it to the bookshelf.',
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
