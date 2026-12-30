import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/pdf_source_importer.dart';
import '../data/pdf_text_search.dart';
import '../domain/study_source.dart';
import 'pdf_search_screen.dart';

enum PdfReaderExitAction { annotateOnCanvas }

/// Temporary page workspace. Only the explicitly selected extracted page
/// becomes a normal immutable notebook source after the caller confirms.
class PdfStudyReaderScreen extends StatefulWidget {
  const PdfStudyReaderScreen({
    super.key,
    required this.session,
    this.initialPage = 1,
    this.onPageRead,
    this.onAddVisual,
    this.onVisualizeText,
    this.onRecognizePageImage,
  });
  final int initialPage;
  final Future<void> Function(int)? onPageRead;
  final Future<void> Function(String title, Uint8List pngBytes)? onAddVisual;
  final Future<void> Function(String text)? onVisualizeText;
  final Future<String?> Function(Uint8List pngBytes)? onRecognizePageImage;
  final PdfStudySession session;
  @override
  State<PdfStudyReaderScreen> createState() => _PdfStudyReaderScreenState();
}

class _PdfStudyReaderScreenState extends State<PdfStudyReaderScreen> {
  late final TextEditingController _jump;
  late final TextEditingController _pageOcrEditor;
  PdfStudyPage? _page;
  PdfSearchHit? _hit;
  int _requested = 1;
  bool _busy = true;
  bool _addingVisual = false;
  bool _pageOcrBusy = false;
  String? _error;
  String? _pageOcrText;
  String? _pageOcrError;
  int _pageReadGeneration = 0;
  int _pageOcrGeneration = 0;
  @override
  void initState() {
    super.initState();
    _jump = TextEditingController(text: '${widget.initialPage}');
    _pageOcrEditor = TextEditingController();
    _read(widget.initialPage);
  }

  @override
  void dispose() {
    _jump.dispose();
    _pageOcrEditor.dispose();
    super.dispose();
  }

  Future<void> _read(int number, {PdfSearchHit? hit}) async {
    if (number < 1 || number > widget.session.pageCount) return;
    final generation = ++_pageReadGeneration;
    _pageOcrGeneration++;
    setState(() {
      _busy = true;
      _pageOcrBusy = false;
      _requested = number;
      _page = null;
      _hit = null;
      _error = null;
      _pageOcrText = null;
      _pageOcrEditor.clear();
      _pageOcrError = null;
      _jump.text = '$number';
    });
    try {
      final page = await widget.session.readPage(number);
      if (!mounted || generation != _pageReadGeneration) return;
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
          if (mounted && generation == _pageReadGeneration)
            setState(
              () => _error =
                  'Page opened, but reading position could not be saved.',
            );
        }
      }
    } catch (_) {
      if (mounted && generation == _pageReadGeneration)
        setState(
          () => _error = 'Could not read this page. You can retry or choose a different page.',
        );
    } finally {
      if (mounted && generation == _pageReadGeneration) {
        setState(() => _busy = false);
      }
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

  void _openPagePreview(PdfStudyPage page) {
    final preview = page.preview;
    if (preview == null || _busy) return;
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => PdfPagePreviewScreen(
          filename: widget.session.filename,
          page: page.number,
          pageCount: widget.session.pageCount,
          preview: preview,
        ),
      ),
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

  Future<void> _addPageVisual(PdfStudyPage page) async {
    final addVisual = widget.onAddVisual;
    final preview = page.preview;
    if (_addingVisual || addVisual == null || preview == null) return;
    setState(() => _addingVisual = true);
    try {
      await addVisual(
        '${widget.session.filename} · page ${page.number}',
        preview,
      );
      if (!mounted) return;
      Navigator.of(context).pop(PdfReaderExitAction.annotateOnCanvas);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Could not add this PDF page to the notebook. The PDF remains open; try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _addingVisual = false);
    }
  }

  Future<void> _recognizePageImage(PdfStudyPage page) async {
    final recognize = widget.onRecognizePageImage;
    final preview = page.preview;
    if (_pageOcrBusy || recognize == null || preview == null) return;
    final generation = ++_pageOcrGeneration;
    final pageNumber = page.number;
    setState(() {
      _pageOcrBusy = true;
      _pageOcrText = null;
      _pageOcrEditor.clear();
      _pageOcrError = null;
    });
    try {
      final renderer = widget.session;
      var image = preview;
      if (renderer is PdfOcrPageRenderer) {
        try {
          image = await renderer.renderPageForOcr(pageNumber) ?? preview;
        } catch (_) {
          // Keep OCR available through the existing preview if the larger
          // render is unsupported or fails for this particular PDF page.
        }
      }
      final candidate = await recognize(image);
      if (!mounted ||
          generation != _pageOcrGeneration ||
          _page?.number != pageNumber) {
        return;
      }
      setState(() {
        _pageOcrText = candidate;
        _pageOcrEditor.text = candidate ?? '';
        if (candidate == null || candidate.trim().isEmpty) {
          _pageOcrError = 'No usable text was found on this page.';
        }
      });
    } catch (_) {
      if (mounted &&
          generation == _pageOcrGeneration &&
          _page?.number == pageNumber) {
        setState(() => _pageOcrError = 'On-device page OCR failed. Try again.');
      }
    } finally {
      if (mounted && generation == _pageOcrGeneration) {
        setState(() => _pageOcrBusy = false);
      }
    }
  }

  void _saveOcrTextSource(PdfStudyPage page) {
    final text = _pageOcrText;
    if (text == null || text.trim().isEmpty || _busy) return;
    try {
      final source = StudySourceDraft.fromPdfImageOcr(
        filename: widget.session.filename,
        page: page.number,
        pageCount: widget.session.pageCount,
        pdfDigest: widget.session.pdfDigest,
        recognizedText: text,
      );
      Navigator.of(context).pop<StudySourceDraft>(source);
    } on FormatException catch (error) {
      setState(() => _pageOcrError = error.message);
    }
  }

  Widget _buildPagePreviewPane(BuildContext context, PdfStudyPage page) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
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
          if (page.preview != null)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                key: const ValueKey('pdf-open-page-preview'),
                onPressed: _busy ? null : () => _openPagePreview(page),
                icon: const Icon(Icons.zoom_in),
                label: const Text('Open zoomable page view'),
              ),
            ),
        ],
      );

  Widget _buildPageTextPane(
    BuildContext context,
    PdfStudyPage page,
    StudySourceDraft? source,
  ) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Extracted page text',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const Text(
            'Text order and line breaks come from the PDF engine. Compare with the rendered page before citing.',
          ),
          const SizedBox(height: 8),
          if (source == null) ...[
            Text(page.textIssue ?? 'No extractable page text.'),
            if (page.preview != null && widget.onRecognizePageImage != null) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                key: const ValueKey('pdf-run-on-device-ocr'),
                onPressed: _busy || _pageOcrBusy
                    ? null
                    : () => _recognizePageImage(page),
                icon: _pageOcrBusy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.document_scanner_outlined),
                label: Text(
                  _pageOcrBusy
                      ? 'Reading page with Google OCR…'
                      : 'Try Google image OCR',
                ),
              ),
              const Text(
                'This creates an editable candidate from the page image. Review it against the PDF; handwriting and math accuracy are not guaranteed.',
              ),
            ] else if (page.preview != null)
              const Text(
                'On-device image OCR is unavailable on this platform.',
              ),
            if (_pageOcrError != null)
              Text(
                _pageOcrError!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            if (_pageOcrText != null) ...[
              const SizedBox(height: 8),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Google ML Kit Text Recognition candidate',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        key: const ValueKey('pdf-page-ocr-candidate'),
                        controller: _pageOcrEditor,
                        minLines: 5,
                        maxLines: 14,
                        keyboardType: TextInputType.multiline,
                        textCapitalization: TextCapitalization.none,
                        autocorrect: false,
                        enableSuggestions: false,
                        decoration: const InputDecoration(
                          labelText: 'Review and correct OCR text',
                          alignLabelWithHint: true,
                          border: OutlineInputBorder(),
                        ),
                        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          height: 1.5,
                        ),
                        onChanged: (value) => setState(() {
                          _pageOcrText = value;
                        }),
                      ),
                      OutlinedButton.icon(
                        key: const ValueKey('pdf-save-ocr-source'),
                        onPressed: _busy || _pageOcrText!.trim().isEmpty
                            ? null
                            : () => _saveOcrTextSource(page),
                        icon: const Icon(Icons.bookmark_add_outlined),
                        label: const Text('Add OCR text to notebook'),
                      ),
                      const Text(
                        'Review before saving. You can add line annotations to the saved OCR text in Reading Sources.',
                      ),
                      if (widget.onVisualizeText != null)
                        OutlinedButton.icon(
                          onPressed: _pageOcrText!.trim().isEmpty
                              ? null
                              : () =>
                                    widget.onVisualizeText!(_pageOcrText!),
                          icon: const Icon(Icons.auto_graph),
                          label: const Text('Visualize OCR candidate'),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ] else ...[
            SelectableText(
              source.body,
              key: const ValueKey('pdf-page-text'),
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                height: 1.55,
              ),
            ),
            const SizedBox(height: 12),
            Text(source.origin, style: Theme.of(context).textTheme.bodySmall),
            const Text(
              'Add this page to the notebook, then select exact lines and write study comments in Reading Sources. The original PDF stays only if you also save it to the bookshelf.',
            ),
            if (widget.onVisualizeText != null) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                key: const ValueKey('pdf-visualize-page-text'),
                onPressed: _busy
                    ? null
                    : () => widget.onVisualizeText!(source.body),
                icon: const Icon(Icons.auto_graph),
                label: const Text('Visualize extracted page text'),
              ),
              const Text(
                'Review the page text and choose a supported equation or relationship to visualize.',
              ),
            ],
          ],
        ],
      );

  Widget _buildResponsivePageContent(
    BuildContext context,
    PdfStudyPage page,
    StudySourceDraft? source,
  ) =>
      LayoutBuilder(
        builder: (context, constraints) {
          final preview = _buildPagePreviewPane(context, page);
          final text = _buildPageTextPane(context, page, source);
          if (constraints.maxWidth < 900) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [preview, const SizedBox(height: 16), text],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: preview),
              const SizedBox(width: 24),
              Expanded(child: text),
            ],
          );
        },
      );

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
              tooltip: 'Search all PDF pages (Ctrl/Command+F)',
              onPressed: _busy ? null : _openSearch,
              icon: const Icon(Icons.search),
            ),
          ],
        ),
        body: CallbackShortcuts(
          bindings: {
            const SingleActivator(
              LogicalKeyboardKey.keyF,
              control: true,
            ): _openSearch,
            const SingleActivator(
              LogicalKeyboardKey.keyF,
              meta: true,
            ): _openSearch,
          },
          child: Focus(
            autofocus: true,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1240),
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
                              style: Theme.of(context).textTheme.bodyLarge
                                  ?.copyWith(height: 1.5),
                            ),
                            const Text(
                              'Use this page as source to save and cite this line.',
                            ),
                          ],
                        ),
                      ),
                    ),
                  const SizedBox(height: 12),
                  _buildResponsivePageContent(context, page, source),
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
                if (widget.onAddVisual != null && page?.preview != null) ...[
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    key: const ValueKey('pdf-add-page-visual'),
                    onPressed: _busy || _addingVisual
                        ? null
                        : () => _addPageVisual(page!),
                    icon: _addingVisual
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.draw_outlined),
                    label: Text(
                      _addingVisual
                          ? 'Adding page to canvas…'
                          : 'Add page and mark',
                    ),
                  ),
                  const Text(
                    'Saves the page and returns to the canvas for handwriting and visuals.',
                  ),
                ],
                const SizedBox(height: 24),
              ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class PdfPagePreviewScreen extends StatefulWidget {
  const PdfPagePreviewScreen({
    super.key,
    required this.filename,
    required this.page,
    required this.pageCount,
    required this.preview,
  });

  final String filename;
  final int page;
  final int pageCount;
  final Uint8List preview;

  @override
  State<PdfPagePreviewScreen> createState() => _PdfPagePreviewScreenState();
}

class _PdfPagePreviewScreenState extends State<PdfPagePreviewScreen> {
  final TransformationController _transform = TransformationController();

  double get _scale => _transform.value.getMaxScaleOnAxis();

  @override
  void dispose() {
    _transform.dispose();
    super.dispose();
  }

  void _zoomBy(double factor) {
    final nextScale = (_scale * factor).clamp(1.0, 5.0).toDouble();
    final matrix = _transform.value.clone()..scale(nextScale / _scale);
    _transform.value = matrix;
  }

  void _resetZoom() {
    _transform.value = _transform.value.clone()..setIdentity();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Page ${widget.page} of ${widget.pageCount}'),
          Text(widget.filename, style: Theme.of(context).textTheme.labelSmall),
        ],
      ),
    ),
    body: SafeArea(
      child: Column(
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 8, 16, 2),
            child: Text('Pinch or use a trackpad to zoom. Pan to inspect details.'),
          ),
          AnimatedBuilder(
            animation: _transform,
            builder: (context, _) {
              final scale = _scale;
              return Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    tooltip: 'Zoom out',
                    onPressed: scale > 1.001 ? () => _zoomBy(1 / 1.25) : null,
                    icon: const Icon(Icons.remove),
                  ),
                  IconButton(
                    tooltip: 'Reset zoom',
                    onPressed: (scale - 1).abs() > 0.001 ? _resetZoom : null,
                    icon: const Icon(Icons.center_focus_strong),
                  ),
                  IconButton(
                    tooltip: 'Zoom in',
                    onPressed: scale < 4.999 ? () => _zoomBy(1.25) : null,
                    icon: const Icon(Icons.add),
                  ),
                  SizedBox(
                    width: 56,
                    child: Text(
                      '${(scale * 100).round()}%',
                      textAlign: TextAlign.center,
                      semanticsLabel: 'Zoom ${(scale * 100).round()} percent',
                    ),
                  ),
                ],
              );
            },
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) => InteractiveViewer(
                key: const ValueKey('pdf-page-zoom-viewer'),
                transformationController: _transform,
                minScale: 1,
                maxScale: 5,
                boundaryMargin: const EdgeInsets.all(48),
                child: Image.memory(
                  widget.preview,
                  width: constraints.maxWidth,
                  height: constraints.maxHeight,
                  fit: BoxFit.contain,
                  semanticLabel:
                      'Zoomable PDF page ${widget.page} of ${widget.pageCount} from ${widget.filename}',
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
