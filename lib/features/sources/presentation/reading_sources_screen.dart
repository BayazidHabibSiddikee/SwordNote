import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../domain/study_source.dart';
import '../data/text_source_importer.dart';
import '../data/pdf_source_importer.dart';
import 'pdf_study_reader_screen.dart';
import 'pdf_bookshelf_screen.dart';
import 'source_question.dart';

class ReadingSourcesScreen extends StatefulWidget {
  const ReadingSourcesScreen({
    super.key,
    required this.noteTitle,
    required this.load,
    required this.onAdd,
    required this.loadAnnotations,
    required this.onAnnotate,
    required this.onRemoveAnnotation,
    required this.onRemoveSource,
    required this.onAddToStudy,
    this.importText = pickLocalStudyText,
    this.importPdf = pickLocalStudyPdf,
    this.bookshelf,
    this.onSaveQuestion,
  });
  final String noteTitle;
  final Future<List<StudySource>> Function() load;
  final Future<StudySource> Function(StudySourceDraft) onAdd;
  final Future<List<SourceAnnotation>> Function(String) loadAnnotations;
  final Future<SourceAnnotation> Function(String, int, int, String) onAnnotate;
  final Future<void> Function(String, String) onRemoveAnnotation;
  final Future<void> Function(String) onRemoveSource;
  final Future<void> Function(StudySource, SourceAnnotation) onAddToStudy;
  final Future<StudySourceDraft?> Function() importText;
  final Future<PdfStudySession?> Function() importPdf;
  final PdfBookshelfActions? bookshelf;
  final Future<void> Function(StudySource, SourceAnnotation, String)? onSaveQuestion;
  @override
  State<ReadingSourcesScreen> createState() => _ReadingSourcesScreenState();
}

class _ReadingSourcesScreenState extends State<ReadingSourcesScreen> {
  late Future<List<StudySource>> _items = widget.load();
  bool _busy = false;
  String? _error;
  StudySourceDraft? _pending;
  void _reload() {
    if (!mounted) return;
    final next = widget.load();
    setState(() {
      _items = next;
    });
  }

  Future<void> _add({
    bool file = false,
    bool pdf = false,
    bool shelf = false,
  }) async {
    if (_busy || _pending != null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      StudySourceDraft? draft;
      if (shelf) {
        draft = await Navigator.of(context).push<StudySourceDraft>(
          MaterialPageRoute(
            builder: (_) => PdfBookshelfScreen(
              actions: widget.bookshelf!,
              pick: widget.importPdf,
            ),
          ),
        );
      } else if (pdf) {
        final session = await widget.importPdf();
        if (session == null) return;
        try {
          if (!mounted) return;
          draft = await Navigator.of(context).push<StudySourceDraft>(
            MaterialPageRoute(
              builder: (_) => PdfStudyReaderScreen(session: session),
            ),
          );
        } finally {
          await session.close();
        }
      } else {
        draft = file
            ? await widget.importText()
            : await showDialog<StudySourceDraft>(
                context: context,
                builder: (_) => const _PasteSourceDialog(),
              );
      }
      if (!mounted || draft == null) return;
      final selected = draft;
      // Text is read only by explicit selection. Confirm persistence separately.
      if (file || pdf || shelf) {
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Save imported source?'),
            content: Text(
              '${selected.title}\n${selected.origin}\n${selected.body.length} characters will stay on this device.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Save source'),
              ),
            ],
          ),
        );
        if (!mounted || confirmed != true) return;
      }
      setState(() {
        _pending = selected;
      });
      await _persistPending();
    } on FormatException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted)
        setState(
          () => _error =
              'Could not import source. Please retry or paste the text.',
        );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _persistPending() async {
    final pending = _pending;
    if (pending == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.onAdd(pending);
      if (mounted) {
        setState(() => _pending = null);
        _reload();
      }
    } catch (_) {
      if (mounted)
        setState(
          () => _error = 'Source not saved. Your original text is retained here for retry.',
        );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _discardPending() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Discard unsaved source?'),
        content: const Text(
          'The unsaved draft will be lost. Existing sources remain.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep draft'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    if (mounted && yes == true)
      setState(() {
        _pending = null;
        _error = null;
      });
  }

  Future<void> _remove(StudySource source) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove this source?'),
        content: const Text(
          'Typed study sections remain. Sources with annotations cannot be removed until those annotations are removed.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remove source'),
          ),
        ],
      ),
    );
    if (!mounted || yes != true) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.onRemoveSource(source.id);
      _reload();
    } catch (_) {
      if (mounted)
        setState(
          () => _error = 'Could not remove source. Remove its saved annotations first, or retry.',
        );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _open(StudySource source) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SourceReaderScreen(
          source: source,
          loadAnnotations: () => widget.loadAnnotations(source.id),
          onAnnotate: (start, end, comment) =>
              widget.onAnnotate(source.id, start, end, comment),
          onRemoveAnnotation: (id) => widget.onRemoveAnnotation(source.id, id),
          onAddToStudy: (annotation) => widget.onAddToStudy(source, annotation),
          onSaveQuestion: widget.onSaveQuestion == null ? null :
            (annotation, reviewed) => widget.onSaveQuestion!(source, annotation, reviewed),
        ),
      ),
    );
    _reload();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy && _pending == null,
    child: Scaffold(
      appBar: AppBar(title: const Text('Reading sources')),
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
                  'Read local PDFs by physical page and save selected extracted text with page provenance. Text and Markdown keep original line citations.',
                ),
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: _busy || _pending != null ? null : () => _add(),
                  icon: const Icon(Icons.content_paste),
                  label: const Text('Paste source text'),
                ),
                OutlinedButton.icon(
                  onPressed: _busy || _pending != null
                      ? null
                      : () => _add(file: true),
                  icon: const Icon(Icons.file_open),
                  label: const Text('Import .txt or .md'),
                ),
                OutlinedButton.icon(
                  key: const ValueKey('open-study-pdf'),
                  onPressed: _busy || _pending != null
                      ? null
                      : () => _add(pdf: true),
                  icon: const Icon(Icons.picture_as_pdf_outlined),
                  label: const Text('Read PDF and cite a page'),
                ),
                if (widget.bookshelf != null)
                  OutlinedButton.icon(
                    key: const ValueKey('open-pdf-bookshelf'),
                    onPressed: _busy || _pending != null
                        ? null
                        : () => _add(shelf: true),
                    icon: const Icon(Icons.library_books_outlined),
                    label: const Text('PDF bookshelf'),
                  ),

                if (_pending != null)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text('Unsaved source: ${_pending!.title}'),
                          TextButton(
                            onPressed: _busy ? null : _persistPending,
                            child: const Text('Retry source save'),
                          ),
                          TextButton(
                            onPressed: _busy ? null : _discardPending,
                            child: const Text('Discard unsaved source'),
                          ),
                        ],
                      ),
                    ),
                  ),
                if (_busy) const Text('Opening or saving source…'),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(_error!),
                  ),
                FutureBuilder<List<StudySource>>(
                  future: _items,
                  builder: (context, result) {
                    if (result.connectionState != ConnectionState.done)
                      return const LinearProgressIndicator();
                    if (result.hasError)
                      return TextButton(
                        onPressed: _reload,
                        child: const Text('Could not load sources. Retry'),
                      );
                    final sources = result.data ?? [];
                    return Column(
                      children: [
                        if (sources.isEmpty)
                          const Padding(
                            padding: EdgeInsets.all(16),
                            child: Text('No sources in this notebook yet.'),
                          ),
                        for (final source in sources)
                          Card(
                            child: ListTile(
                              title: Text(
                                source.draft.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              subtitle: Text(
                                '${source.draft.origin} · ${source.lines.length} lines',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              onTap: () => _open(source),
                              trailing: IconButton(
                                tooltip: 'Remove reading source',
                                onPressed: _busy ? null : () => _remove(source),
                                icon: const Icon(Icons.delete_outline),
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _PasteSourceDialog extends StatefulWidget {
  const _PasteSourceDialog();
  @override
  State<_PasteSourceDialog> createState() => _PasteSourceDialogState();
}

class _PasteSourceDialogState extends State<_PasteSourceDialog> {
  final title = TextEditingController(),
      origin = TextEditingController(text: 'Pasted text'),
      body = TextEditingController();
  String? error;
  @override
  void dispose() {
    title.dispose();
    origin.dispose();
    body.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Paste a study source'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            key: const ValueKey('source-title'),
            controller: title,
            maxLength: 120,
            maxLengthEnforcement: MaxLengthEnforcement.none,
            decoration: const InputDecoration(labelText: 'Source title'),
          ),
          TextField(
            key: const ValueKey('source-origin'),
            controller: origin,
            maxLength: 160,
            maxLengthEnforcement: MaxLengthEnforcement.none,
            decoration: const InputDecoration(
              labelText: 'Origin or your own reference',
            ),
          ),
          TextField(
            key: const ValueKey('source-body'),
            controller: body,
            minLines: 5,
            maxLines: 10,
            maxLength: StudySourceDraft.maxText,
            maxLengthEnforcement: MaxLengthEnforcement.none,
            decoration: const InputDecoration(labelText: 'Original text'),
          ),
          if (error != null) Text(error!),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () {
          try {
            Navigator.pop(
              context,
              StudySourceDraft.create(
                title: title.text,
                origin: origin.text,
                body: body.text,
              ),
            );
          } on FormatException catch (e) {
            setState(() => error = e.message);
          }
        },
        child: const Text('Save source'),
      ),
    ],
  );
}

class SourceReaderScreen extends StatefulWidget {
  const SourceReaderScreen({
    super.key,
    required this.source,
    required this.loadAnnotations,
    required this.onAnnotate,
    required this.onRemoveAnnotation,
    required this.onAddToStudy,
    this.onSaveQuestion,
  });
  final StudySource source;
  final Future<List<SourceAnnotation>> Function() loadAnnotations;
  final Future<SourceAnnotation> Function(int, int, String) onAnnotate;
  final Future<void> Function(String) onRemoveAnnotation;
  final Future<void> Function(SourceAnnotation) onAddToStudy;
  final Future<void> Function(SourceAnnotation, String)? onSaveQuestion;
  @override
  State<SourceReaderScreen> createState() => _SourceReaderScreenState();
}

class _SourceReaderScreenState extends State<SourceReaderScreen> {
  String query = '';
  late Future<List<SourceAnnotation>> _annotations = widget.loadAnnotations();
  bool _busy = false;
  String? _error;
  SourceAnnotation? _pending;
  void _reload() {
    if (!mounted) return;
    final next = widget.loadAnnotations();
    setState(() {
      _annotations = next;
    });
  }

  Future<void> _newAnnotation([int line = 1]) async {
    if (_busy || _pending != null) return;
    final request = await showDialog<SourceAnnotation>(
      context: context,
      builder: (_) => _AnnotationDialog(source: widget.source, line: line),
    );
    if (!mounted || request == null) return;
    setState(() {
      _pending = request;
    });
    await _persistAnnotation();
  }

  Future<void> _persistAnnotation() async {
    final request = _pending;
    if (_busy || request == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.onAnnotate(request.start, request.end, request.comment);
      if (mounted) {
        setState(() => _pending = null);
        _reload();
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Annotation saved.')));
      }
    } catch (_) {
      if (mounted)
        setState(
          () => _error = 'Annotation not saved. Your exact range and commentary are retained for retry.',
        );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _discardAnnotation() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Discard unsaved annotation?'),
        content: const Text(
          'Your existing source and other annotations will remain.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep draft'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    if (mounted && yes == true)
      setState(() {
        _pending = null;
        _error = null;
      });
  }

  Future<void> _manageAnnotations() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _AnnotationsScreen(
          source: widget.source,
          load: widget.loadAnnotations,
          remove: widget.onRemoveAnnotation,
          copy: widget.onAddToStudy,
          onSaveQuestion: widget.onSaveQuestion,
        ),
      ),
    );
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    final lines = widget.source.search(query);
    return PopScope(
      canPop: !_busy && _pending == null,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            widget.source.draft.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 800),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                    child: TextField(
                      key: const ValueKey('source-line-search'),
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.search),
                        labelText: 'Find in original text',
                      ),
                      onChanged: (v) => setState(() => query = v),
                    ),
                  ),
                  if (widget.source.draft.isPdfPage)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 4,
                      ),
                      child: Text(
                        'PDF page text. Line numbers refer to extracted text, not printed line numbers. The citation includes the original PDF fingerprint.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${lines.length} of ${widget.source.lines.length} ${widget.source.draft.isPdfPage ? 'extracted PDF lines' : 'original lines'}',
                          ),
                        ),
                        FutureBuilder<List<SourceAnnotation>>(
                          future: _annotations,
                          builder: (context, result) => TextButton(
                            onPressed: _busy ? null : _manageAnnotations,
                            child: Text(
                              result.hasError
                                  ? 'Annotations (unavailable)'
                                  : result.hasData
                                  ? 'Annotations (${result.data!.length})'
                                  : 'Annotations',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_busy) const LinearProgressIndicator(),
                  if (_error != null) Text(_error!),
                  if (_pending != null)
                    Row(
                      children: [
                        Expanded(
                          child: TextButton(
                            onPressed: _busy ? null : _persistAnnotation,
                            child: const Text('Retry annotation save'),
                          ),
                        ),
                        Expanded(
                          child: TextButton(
                            onPressed: _busy ? null : _discardAnnotation,
                            child: const Text('Discard unsaved annotation'),
                          ),
                        ),
                      ],
                    ),
                  Expanded(
                    child: lines.isEmpty
                        ? const Center(child: Text('No matching lines.'))
                        : ListView.builder(
                            itemCount: lines.length,
                            itemBuilder: (context, index) {
                              final line = lines[index];
                              return InkWell(
                                key: ValueKey('source-line-${line.number}'),
                                onTap: _busy
                                    ? null
                                    : () => _newAnnotation(line.number),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 7,
                                  ),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      SizedBox(
                                        width: 48,
                                        child: Text(
                                          '${line.number}',
                                          style: Theme.of(context)
                                              .textTheme
                                              .labelMedium,
                                        ),
                                      ),
                                      Expanded(
                                        child: Text(
                                          line.text.isEmpty ? ' ' : line.text,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Wrap(
                      spacing: 8, runSpacing: 4, alignment: WrapAlignment.center,
                      children: [
                        FilledButton.icon(
                          onPressed: _busy || _pending != null ? null : () => _newAnnotation(),
                          icon: const Icon(Icons.format_quote),
                          label: const Text('Annotate line range'),
                        ),
                        OutlinedButton.icon(
                          key: const ValueKey('source-study-question'),
                          onPressed: _busy || _pending != null || lines.isEmpty ? null
                            : () => openSourceQuestion(context, widget.source, initialLine: lines.first.number, onSaveQuestion: widget.onSaveQuestion),
                          icon: const Icon(Icons.school_outlined),
                          label: const Text('Study a question'),
                        ),
                      ],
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
}

class _AnnotationDialog extends StatefulWidget {
  const _AnnotationDialog({required this.source, required this.line});
  final StudySource source;
  final int line;
  @override
  State<_AnnotationDialog> createState() => _AnnotationDialogState();
}

class _AnnotationDialogState extends State<_AnnotationDialog> {
  late final start = TextEditingController(text: '${widget.line}'),
      end = TextEditingController(text: '${widget.line}');
  final comment = TextEditingController();
  @override
  void dispose() {
    start.dispose();
    end.dispose();
    comment.dispose();
    super.dispose();
  }

  SourceAnnotation? _valid() {
    final a = int.tryParse(start.text.trim()),
        b = int.tryParse(end.text.trim());
    if (a == null || b == null) return null;
    try {
      return SourceAnnotation.create(
        widget.source,
        id: 'preview',
        start: a,
        end: b,
        comment: comment.text,
      );
    } on FormatException {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final draft = _valid();
    return AlertDialog(
      title: const Text('Annotate exact lines'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Original source: ${widget.source.lines.length} lines'),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const ValueKey('annotation-start'),
                    controller: start,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'From line'),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    key: const ValueKey('annotation-end'),
                    controller: end,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'To line'),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              draft == null
                  ? 'Choose a nonempty valid range of 1–20 lines (up to 4000 characters).'
                  : '${draft.anchor} · Exact excerpt',
            ),
            if (draft != null)
              SelectableText(
                draft.quote,
                key: const ValueKey('annotation-quote'),
              ),
            const SizedBox(height: 8),
            TextField(
              key: const ValueKey('annotation-comment'),
              controller: comment,
              maxLength: 2000,
              maxLengthEnforcement: MaxLengthEnforcement.none,
              minLines: 2,
              maxLines: 5,
              decoration: const InputDecoration(
                labelText: 'Your commentary (optional)',
              ),
              onChanged: (_) => setState(() {}),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: draft == null ? null : () => Navigator.pop(context, draft),
          child: const Text('Save annotation'),
        ),
      ],
    );
  }
}

class _AnnotationsScreen extends StatefulWidget {
  const _AnnotationsScreen({
    required this.source,
    required this.load,
    required this.remove,
    required this.copy,
    this.onSaveQuestion,
  });
  final StudySource source;
  final Future<List<SourceAnnotation>> Function() load;
  final Future<void> Function(String) remove;
  final Future<void> Function(SourceAnnotation) copy;
  final Future<void> Function(SourceAnnotation, String)? onSaveQuestion;
  @override
  State<_AnnotationsScreen> createState() => _AnnotationsScreenState();
}

class _AnnotationsScreenState extends State<_AnnotationsScreen> {
  late Future<List<SourceAnnotation>> _items = widget.load();
  bool _busy = false;
  String? _error;
  Future<void> _operation(
    Future<void> Function() action, {
    required bool copy,
  }) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
      if (mounted) {
        if (copy)
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Citation added to typed study sections.'),
            ),
          );
        else {
          final next = widget.load();
          setState(() {
            _items = next;
          });
        }
      }
    } catch (_) {
      if (mounted)
        setState(
          () => _error = copy
              ? 'Could not add citation. Existing sections retained.'
              : 'Could not remove annotation. Retry.',
        );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: Scaffold(
      appBar: AppBar(title: const Text('Source annotations')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: FutureBuilder<List<SourceAnnotation>>(
              future: _items,
              builder: (context, result) => ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text(
                    widget.source.draft.title,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  if (_busy) const LinearProgressIndicator(),
                  if (_error != null) Text(_error!),
                  if (result.connectionState != ConnectionState.done)
                    const CircularProgressIndicator()
                  else if (result.hasError)
                    const Text(
                      'Source annotations unavailable. Original text remains saved.',
                    )
                  else if ((result.data ?? []).isEmpty)
                    const Text('No annotations yet.')
                  else
                    for (final a in result.data!)
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                '${a.anchor} · Exact excerpt',
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              SelectableText(a.quote),
                              OutlinedButton.icon(
                                key: ValueKey('study-annotation-${a.id}'),
                                icon: const Icon(Icons.school_outlined),
                                onPressed: _busy ? null : () => openSourceQuestion(
                                  context, widget.source, annotation: a, onSaveQuestion: widget.onSaveQuestion,
                                ),
                                label: const Text('Study marked question'),
                              ),
                              if (a.comment.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                const Text('My annotation'),
                                SelectableText(a.comment),
                              ],
                              OutlinedButton(
                                onPressed: _busy
                                    ? null
                                    : () => _operation(
                                        () => widget.copy(a),
                                        copy: true,
                                      ),
                                child: const Text(
                                  'Add citation to typed notes',
                                ),
                              ),
                              TextButton(
                                onPressed: _busy
                                    ? null
                                    : () async {
                                        final yes = await showDialog<bool>(
                                          context: context,
                                          builder: (d) => AlertDialog(
                                            title: const Text(
                                              'Remove annotation?',
                                            ),
                                            content: const Text(
                                              'Original source and copied study sections stay.',
                                            ),
                                            actions: [
                                              TextButton(
                                                onPressed: () =>
                                                    Navigator.pop(d, false),
                                                child: const Text('Cancel'),
                                              ),
                                              FilledButton(
                                                onPressed: () =>
                                                    Navigator.pop(d, true),
                                                child: const Text('Remove'),
                                              ),
                                            ],
                                          ),
                                        );
                                        if (mounted && yes == true)
                                          await _operation(
                                            () => widget.remove(a.id),
                                            copy: false,
                                          );
                                      },
                                child: const Text('Remove annotation'),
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
      ),
    ),
  );
}
