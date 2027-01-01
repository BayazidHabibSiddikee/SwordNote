import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/pdf_source_importer.dart';
import '../data/pdf_text_search.dart';
import '../domain/study_source.dart';
import 'pdf_search_screen.dart';

enum PdfReaderExitAction { annotateOnCanvas }
enum _PdfPageMarkAction { toggleHighlighter, blue, red, gold, clear, retrySave }
enum _PdfReadingPane { page, text }

/// Temporary page workspace. Only the explicitly selected extracted page
/// becomes a normal immutable notebook source after the caller confirms.
class PdfStudyReaderScreen extends StatefulWidget {
  const PdfStudyReaderScreen({
    super.key,
    required this.session,
    this.initialPage = 1,
    this.onPageRead,
    this.onLoadPageMarks,
    this.onSavePageMarks,
    this.onAddVisual,
    this.onVisualizeText,
    this.onRecognizePageImage,
  });
  final int initialPage;
  final Future<void> Function(int)? onPageRead;
  final Future<String?> Function(int)? onLoadPageMarks;
  final Future<void> Function(int, String)? onSavePageMarks;
  final Future<void> Function(String title, Uint8List pngBytes)? onAddVisual;
  final Future<void> Function(String text)? onVisualizeText;
  final Future<String?> Function(Uint8List pngBytes)? onRecognizePageImage;
  final PdfStudySession session;
  @override
  State<PdfStudyReaderScreen> createState() => _PdfStudyReaderScreenState();
}

class _PdfStudyReaderScreenState extends State<PdfStudyReaderScreen> {
  final GlobalKey _pagePreviewKey = GlobalKey();
  final TransformationController _pageZoomController =
      TransformationController();
  late final TextEditingController _jump;
  late final TextEditingController _pageOcrEditor;
  PdfStudyPage? _page;
  PdfSearchHit? _hit;
  int _requested = 1;
  bool _busy = true;
  bool _addingVisual = false;
  bool _markingPage = false;
  bool _pageZoomMode = false;
  bool _pageZoomed = false;
  _PdfReadingPane _readingPane = _PdfReadingPane.page;
  bool _highlightMode = false;
  Color _markColor = const Color(0xFF2463A6);
  final Map<int, List<_PdfInkPath>> _marksByPage = {};
  _PdfInkPath? _activePageMark;
  Future<void> _pageMarkSaveTail = Future<void>.value();
  int _pendingPageMarkSaves = 0;
  bool _pageMarkSaveFailed = false;
  bool _pageMarkPopInFlight = false;
  bool _pageOcrBusy = false;
  String? _error;
  String? _pageOcrText;
  String? _pageOcrError;
  int _pageReadGeneration = 0;
  int _pageOcrGeneration = 0;

  List<_PdfInkPath> get _pageMarks =>
      _marksByPage.putIfAbsent(_requested, () => <_PdfInkPath>[]);

  String _markColorLabel(Color color) {
    return color == const Color(0xFF2463A6)
        ? 'Blue ink'
        : color == const Color(0xFFC23A35)
        ? 'Red ink'
        : 'Gold ink';
  }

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
    _pageZoomController.dispose();
    super.dispose();
  }

  Future<void> _read(int number, {PdfSearchHit? hit}) async {
    if (number < 1 || number > widget.session.pageCount) return;
    if (_pageChangeBlocked) {
      setState(() {
        _error = 'Save or retry this page’s marks before changing pages.';
      });
      return;
    }
    final generation = ++_pageReadGeneration;
    _pageOcrGeneration++;
    _pageZoomController.value = Matrix4.identity();
    setState(() {
      _busy = true;
      _pageOcrBusy = false;
      _requested = number;
      _page = null;
      _hit = null;
      _markingPage = false;
      _pageZoomMode = false;
      _pageZoomed = false;
      _activePageMark = null;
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
      final savedMarks = await widget.onLoadPageMarks?.call(number);
      final restoredMarks = savedMarks == null
          ? <_PdfInkPath>[]
          : (jsonDecode(savedMarks) as List)
              .map((value) => _PdfInkPath.fromJson(value as Map<String, dynamic>))
              .toList();
      if (!mounted || generation != _pageReadGeneration) return;
      setState(() {
        _page = page;
        _marksByPage[number] = restoredMarks;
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
    if (_busy || _pageChangeBlocked) return;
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
    if (_pageChangeBlocked) {
      setState(() {
        _error = 'Save or retry this page’s marks before changing pages.';
      });
      return;
    }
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

  Future<void> _promptPageJump() async {
    if (!_canChangePage) return;
    _jump.text = '$_requested';
    final go = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Go to page'),
        content: TextField(
          key: const ValueKey('pdf-page-jump'),
          controller: _jump,
          autofocus: true,
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.go,
          decoration: const InputDecoration(labelText: 'Physical page number'),
          onSubmitted: (_) => Navigator.of(dialogContext).pop(true),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Go'),
          ),
        ],
      ),
    );
    if (mounted && go == true) _go();
  }

  Future<void> _addPageVisual(PdfStudyPage page) async {
    final addVisual = widget.onAddVisual;
    final preview = page.preview;
    if (_addingVisual || addVisual == null || preview == null) return;
    setState(() => _addingVisual = true);
    try {
      final imageBytes = _pageMarks.isEmpty
          ? preview
          : await _renderMarkedPage(preview, _pageMarks);
      await addVisual(
        '${widget.session.filename} · page ${page.number}',
        imageBytes,
      );
      if (!mounted) return;
      if (_pageMarkSaveFailed) {
        setState(() => _pageMarkSaveFailed = false);
      }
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

  Future<Uint8List> _renderMarkedPage(
    Uint8List preview,
    List<_PdfInkPath> pageMarks,
  ) async {
    final codec = await ui.instantiateImageCodec(preview);
    final frame = await codec.getNextFrame();
    final source = frame.image;
    try {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.drawImage(source, Offset.zero, Paint());
      final marks = [
        ...pageMarks,
        if (_activePageMark != null) _activePageMark!,
      ];
      for (final mark in marks) {
        if (mark.points.isEmpty) continue;
        final points = mark.points;
        final path = Path()
          ..moveTo(points.first.dx * source.width, points.first.dy * source.height);
        for (final point in points.skip(1)) {
          path.lineTo(point.dx * source.width, point.dy * source.height);
        }
        canvas.drawPath(
          path,
          Paint()
            ..color = mark.color
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.min(source.width, source.height) * mark.widthFactor
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round,
        );
      }
      final picture = recorder.endRecording();
      try {
        final output = await picture.toImage(source.width, source.height);
        try {
          final data = await output.toByteData(format: ui.ImageByteFormat.png);
          if (data == null) throw StateError('Could not encode page marks.');
          final bytes = data.buffer.asUint8List(
            data.offsetInBytes,
            data.lengthInBytes,
          );
          if (bytes.length > 3 * 1024 * 1024) {
            throw const FormatException(
              'This marked page is too large for a portable notebook archive. Clear some marks or use a shorter stroke.',
            );
          }
          return bytes;
        } finally {
          output.dispose();
        }
      } finally {
        picture.dispose();
      }
    } finally {
      source.dispose();
      codec.dispose();
    }
  }

  Offset _normalizedMarkPoint(Offset point, Size size) => Offset(
    (point.dx / size.width).clamp(0.0, 1.0).toDouble(),
    (point.dy / size.height).clamp(0.0, 1.0).toDouble(),
  );

  void _startPageMark(DragStartDetails details) {
    if (!_markingPage || _busy || _addingVisual) return;
    final previewBox = _pagePreviewRenderBox();
    if (previewBox == null || previewBox.size.isEmpty) return;
    setState(() {
      _activePageMark = _PdfInkPath(
        color: _highlightMode ? _markColor.withValues(alpha: 0.3) : _markColor,
        widthFactor: _highlightMode ? 0.022 : 0.0032,
        points: [_normalizedMarkPoint(previewBox.globalToLocal(details.globalPosition), previewBox.size)],
      );
    });
  }

  void _updatePageMark(DragUpdateDetails details) {
    final previewBox = _pagePreviewRenderBox();
    final active = _activePageMark;
    if (!_markingPage || previewBox == null || active == null) return;
    if (active.points.length >= 10000) return;
    setState(() {
      active.points.add(
        _normalizedMarkPoint(previewBox.globalToLocal(details.globalPosition), previewBox.size),
      );
    });
  }

  void _finishPageMark(DragEndDetails _) {
    final active = _activePageMark;
    if (active == null) return;
    setState(() {
      if (active.points.length > 1 && _pageMarks.length < 500) {
        _pageMarks.add(active);
      } else if (_pageMarks.length >= 500 && mounted) {
        _error = 'This page already has the maximum of 500 marks.';
      }
      _activePageMark = null;
    });
    _persistPageMarks();
  }

  void _persistPageMarks() {
    final save = widget.onSavePageMarks;
    if (save == null) return;
    final page = _requested;
    final encoded = jsonEncode(_pageMarks.map((mark) => mark.toJson()).toList());
    _pageMarkSaveFailed = false;
    _pendingPageMarkSaves++;
    setState(() {});
    _pageMarkSaveTail = _pageMarkSaveTail
        .then((_) async {
          await save(page, encoded);
          _pageMarkSaveFailed = false;
          if (mounted &&
              (_error == 'Could not save PDF marks.' ||
                  _error ==
                      'Save or retry this page’s marks before changing pages.')) {
            setState(() => _error = null);
          }
        })
        .catchError((Object _) {
          _pageMarkSaveFailed = true;
          if (mounted) setState(() => _error = 'Could not save PDF marks.');
        })
        .whenComplete(() {
          _pendingPageMarkSaves--;
          if (mounted) setState(() {});
        });
  }

  Future<void> _finishPendingPageMarkSaves(Object? result) async {
    await _pageMarkSaveTail;
    if (!mounted) return;
    if (_pendingPageMarkSaves != 0 || _pageMarkSaveFailed || _busy) {
      _pageMarkPopInFlight = false;
      return;
    }
    Navigator.of(context).pop(result);
  }

  void _handleReaderPop(bool didPop, Object? result) {
    if (didPop || _busy || _pageMarkPopInFlight || _pageMarkSaveFailed) return;
    if (_pendingPageMarkSaves == 0) return;
    _pageMarkPopInFlight = true;
    _finishPendingPageMarkSaves(result);
  }

  bool get _canPopReader =>
      !_busy && _pendingPageMarkSaves == 0 && !_pageMarkSaveFailed;
  bool get _pageChangeBlocked =>
      _pendingPageMarkSaves != 0 || _pageMarkSaveFailed;
  bool get _canChangePage => !_busy && !_pageChangeBlocked;

  RenderBox? _pagePreviewRenderBox() {
    final key = _pagePreviewKey;
    final context = key.currentContext;
    final renderObject = context?.findRenderObject();
    return renderObject is RenderBox ? renderObject : null;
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
          image = await (renderer as PdfOcrPageRenderer).renderPageForOcr(pageNumber) ?? preview;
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

  Widget _buildCompactPageMarkControls(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 4,
        children: [
          FilledButton.tonalIcon(
            key: const ValueKey('pdf-toggle-page-marking'),
            onPressed: _busy || _addingVisual
                ? null
                : () => setState(() => _markingPage = !_markingPage),
            icon: Icon(_markingPage ? Icons.draw : Icons.draw_outlined),
            label: Text(_markingPage ? 'Finish marking' : 'Mark page'),
          ),
          IconButton(
            tooltip: _pageZoomMode
                ? (_pageZoomed ? 'Fit and finish zooming' : 'Finish zooming')
                : 'Enable pinch zoom',
            onPressed: _markingPage
                ? null
                : () => setState(() {
                    if (_pageZoomMode) {
                      _pageZoomController.value = Matrix4.identity();
                      _pageZoomed = false;
                    }
                    _pageZoomMode = !_pageZoomMode;
                  }),
            icon: Icon(
              !_pageZoomMode
                  ? Icons.zoom_in
                  : _pageZoomed
                  ? Icons.fit_screen
                  : Icons.close,
            ),
          ),
          IconButton(
            tooltip: 'Undo last page mark',
            onPressed: _pageMarks.isEmpty || _busy
                ? null
                : () {
                    setState(() => _pageMarks.removeLast());
                    _persistPageMarks();
                  },
            icon: const Icon(Icons.undo),
          ),
          PopupMenuButton<_PdfPageMarkAction>(
            tooltip: 'More mark tools',
            enabled: !_busy,
            onSelected: (action) {
              switch (action) {
                case _PdfPageMarkAction.toggleHighlighter:
                  setState(() => _highlightMode = !_highlightMode);
                  break;
                case _PdfPageMarkAction.blue:
                  setState(() => _markColor = const Color(0xFF2463A6));
                  break;
                case _PdfPageMarkAction.red:
                  setState(() => _markColor = const Color(0xFFC23A35));
                  break;
                case _PdfPageMarkAction.gold:
                  setState(() => _markColor = const Color(0xFFB88A13));
                  break;
                case _PdfPageMarkAction.clear:
                  if (_pageMarks.isEmpty) return;
                  setState(_pageMarks.clear);
                  _persistPageMarks();
                  break;
                case _PdfPageMarkAction.retrySave:
                  _persistPageMarks();
                  break;
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                value: _PdfPageMarkAction.toggleHighlighter,
                child: Row(
                  children: [
                    Icon(
                      _highlightMode
                          ? Icons.edit_outlined
                          : Icons.highlight_outlined,
                    ),
                    const SizedBox(width: 12),
                    Text(_highlightMode ? 'Use pen' : 'Use highlighter'),
                  ],
                ),
              ),
              const PopupMenuDivider(),
              for (final entry in const [
                (color: Color(0xFF2463A6), action: _PdfPageMarkAction.blue),
                (color: Color(0xFFC23A35), action: _PdfPageMarkAction.red),
                (color: Color(0xFFB88A13), action: _PdfPageMarkAction.gold),
              ])
                PopupMenuItem(
                  value: entry.action,
                  child: Row(
                    children: [
                      Icon(
                        _markColor == entry.color
                            ? Icons.radio_button_checked
                            : Icons.circle_outlined,
                        color: entry.color,
                      ),
                      const SizedBox(width: 12),
                      Text(_markColorLabel(entry.color)),
                    ],
                  ),
                ),
              const PopupMenuDivider(),
              PopupMenuItem(
                value: _PdfPageMarkAction.clear,
                enabled: _pageMarks.isNotEmpty,
                child: const Row(
                  children: [
                    Icon(Icons.delete_sweep_outlined),
                    SizedBox(width: 12),
                    Text('Clear page marks'),
                  ],
                ),
              ),
              if (_pageMarkSaveFailed)
                const PopupMenuItem(
                  value: _PdfPageMarkAction.retrySave,
                  child: Row(
                    children: [
                      Icon(Icons.sync),
                      SizedBox(width: 12),
                      Text('Retry saving marks'),
                    ],
                  ),
                ),
            ],
            icon: const Icon(Icons.more_horiz),
          ),
        ],
      ),
      Text(
        _markingPage
            ? '${_highlightMode ? 'Highlighter' : 'Pen'} · ${_markColorLabel(_markColor)} · Draw on the page.'
            : _pageZoomMode
            ? 'Pinch to zoom${_pageZoomed ? ' · drag to pan' : ''} · tap Fit to finish.'
            : 'Tap Zoom for pinch gestures · Mark page to annotate.',
        style: Theme.of(context).textTheme.bodySmall,
      ),
    ],
  );

  Widget _buildPagePreviewPane(BuildContext context, PdfStudyPage page) {
    final phoneLayout = MediaQuery.sizeOf(context).shortestSide < 600;
    final pageImage = DecoratedBox(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border.all(
          color: Theme.of(context).colorScheme.outlineVariant,
        ),
        borderRadius: BorderRadius.circular(4),
        boxShadow: [
          BoxShadow(
            color: Theme.of(context).colorScheme.shadow.withValues(alpha: 0.12),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(3),
        child: GestureDetector(
          key: _pagePreviewKey,
          behavior: HitTestBehavior.opaque,
          onPanStart: _markingPage ? _startPageMark : null,
          onPanUpdate: _markingPage ? _updatePageMark : null,
          onPanEnd: _markingPage ? _finishPageMark : null,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.memory(
                page.preview!,
                key: ValueKey('pdf-preview-${page.number}'),
                fit: BoxFit.fill,
                semanticLabel: _pageMarks.isEmpty
                    ? 'PDF physical page ${page.number} rendered preview'
                    : 'PDF physical page ${page.number} rendered preview with ${_pageMarks.length} annotation marks',
              ),
              IgnorePointer(
                child: CustomPaint(
                  painter: _PdfMarksPainter([
                    ..._pageMarks,
                    if (_activePageMark != null) _activePageMark!,
                  ]),
                  child: const SizedBox.expand(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    final zoomablePage = InteractiveViewer(
      transformationController: _pageZoomController,
      constrained: true,
      panEnabled: !_markingPage && _pageZoomed,
      scaleEnabled: !_markingPage,
      minScale: 1,
      maxScale: 4,
      clipBehavior: Clip.hardEdge,
      onInteractionEnd: (_) {
        final zoomed = _pageZoomController.value.getMaxScaleOnAxis() > 1.01;
        if (mounted && zoomed != _pageZoomed) {
          setState(() => _pageZoomed = zoomed);
        }
      },
      child: pageImage,
    );
    return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Rendered page preview',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          if (page.preview != null)
            Padding(
              padding: const EdgeInsets.only(top: 8, bottom: 4),
              child: AspectRatio(
                aspectRatio: _pngAspectRatio(page.preview!),
                child: phoneLayout && !_pageZoomMode
                    ? pageImage
                    : zoomablePage,
              ),
            )
          else
            Text(page.previewIssue ?? 'Preview unavailable.'),
          if (page.preview != null &&
              (widget.onSavePageMarks != null || widget.onAddVisual != null)) ...[
            const SizedBox(height: 6),
            if (phoneLayout)
              _buildCompactPageMarkControls(context)
            else
              Wrap(
              alignment: WrapAlignment.start,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 4,
              runSpacing: 4,
              children: [
                FilledButton.tonalIcon(
                  key: const ValueKey('pdf-toggle-page-marking'),
                  onPressed: _busy || _addingVisual
                      ? null
                      : () => setState(() => _markingPage = !_markingPage),
                  icon: Icon(
                    _markingPage ? Icons.draw : Icons.draw_outlined,
                  ),
                  label: Text(_markingPage ? 'Finish marking' : 'Mark page'),
                ),
                IconButton(
                  tooltip: 'Undo last page mark',
                  onPressed: _pageMarks.isEmpty || _busy
                      ? null
                      : () {
                          setState(() => _pageMarks.removeLast());
                          _persistPageMarks();
                        },
                  icon: const Icon(Icons.undo),
                ),
                IconButton(
                  tooltip: 'Clear page marks',
                  onPressed: _pageMarks.isEmpty || _busy
                      ? null
                      : () {
                          setState(_pageMarks.clear);
                          _persistPageMarks();
                        },
                  icon: const Icon(Icons.delete_sweep_outlined),
                ),
                Semantics(
                  button: true,
                  selected: _highlightMode,
                  label: _highlightMode ? 'Highlighter' : 'Pen',
                  onTap: _busy
                      ? null
                      : () => setState(() => _highlightMode = !_highlightMode),
                  child: ExcludeSemantics(
                    child: IconButton(
                      tooltip: _highlightMode
                          ? 'Use pen (highlighter selected)'
                          : 'Use highlighter (pen selected)',
                      onPressed: _busy
                          ? null
                          : () => setState(
                              () => _highlightMode = !_highlightMode,
                            ),
                      icon: Icon(
                        _highlightMode
                            ? Icons.edit_outlined
                            : Icons.highlight_outlined,
                      ),
                    ),
                  ),
                ),
                for (final color in const [
                  Color(0xFF2463A6),
                  Color(0xFFC23A35),
                  Color(0xFFB88A13),
                ])
                  Semantics(
                    button: true,
                    selected: _markColor == color,
                    label: _markColorLabel(color),
                    onTap: _busy
                        ? null
                        : () => setState(() => _markColor = color),
                    child: ExcludeSemantics(
                      child: IconButton(
                        tooltip: _markColorLabel(color),
                        onPressed: _busy
                            ? null
                            : () => setState(() => _markColor = color),
                        icon: Icon(
                          _markColor == color
                              ? Icons.radio_button_checked
                              : Icons.circle_outlined,
                          color: color,
                        ),
                      ),
                    ),
                  ),
                if (_pageMarkSaveFailed)
                  OutlinedButton.icon(
                    key: const ValueKey('pdf-retry-save-page-marks'),
                    onPressed: _pendingPageMarkSaves == 0
                        ? _persistPageMarks
                        : null,
                    icon: const Icon(Icons.sync),
                    label: const Text('Retry saving marks'),
                  ),
                Text(
                  _markingPage
                      ? widget.onSavePageMarks != null
                            ? 'Draw on the page. Marks save with this PDF.'
                            : 'Draw on the page. Save the marked page to canvas to keep these marks.'
                      : widget.onSavePageMarks != null
                            ? 'Mark this page to save annotations with the PDF.'
                            : 'Mark this page, then save it to canvas to keep the annotations.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ],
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
  }

  double _pngAspectRatio(Uint8List bytes) {
    if (bytes.length >= 24 &&
        bytes[0] == 137 &&
        bytes[1] == 80 &&
        bytes[2] == 78 &&
        bytes[3] == 71) {
      final header = ByteData.sublistView(bytes);
      final width = header.getUint32(16, Endian.big);
      final height = header.getUint32(20, Endian.big);
      if (width > 0 && height > 0) return width / height;
    }
    return 0.707;
  }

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
          final phoneLayout = MediaQuery.sizeOf(context).shortestSide < 600;
          if (phoneLayout) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SegmentedButton<_PdfReadingPane>(
                  key: const ValueKey('pdf-reading-pane-switch'),
                  segments: const [
                    ButtonSegment(
                      value: _PdfReadingPane.page,
                      icon: Icon(Icons.menu_book_outlined),
                      label: Text('Page'),
                    ),
                    ButtonSegment(
                      value: _PdfReadingPane.text,
                      icon: Icon(Icons.text_snippet_outlined),
                      label: Text('Text / OCR'),
                    ),
                  ],
                  selected: {_readingPane},
                  onSelectionChanged: (selected) => setState(
                    () => _readingPane = selected.first,
                  ),
                ),
                const SizedBox(height: 12),
                if (_readingPane == _PdfReadingPane.page) preview else text,
              ],
            );
          }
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
    final phoneLayout = MediaQuery.sizeOf(context).shortestSide < 600;
    return PopScope(
      canPop: _canPopReader,
      onPopInvokedWithResult: _handleReaderPop,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            phoneLayout ? widget.session.filename : 'Read PDF page',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          actions: [
            IconButton(
              tooltip: 'Search all PDF pages (Ctrl/Command+F)',
              onPressed: _canChangePage ? _openSearch : null,
              icon: const Icon(Icons.search),
            ),
          ],
        ),
        bottomNavigationBar: phoneLayout && page != null
            ? SafeArea(
                top: false,
                child: Material(
                  color: Theme.of(context).colorScheme.surface,
                  elevation: 8,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                    child: Row(
                      children: [
                        Expanded(
                          child: Tooltip(
                            message: 'Add extracted page text to notebook',
                            child: FilledButton.icon(
                              key: const ValueKey('pdf-select-page'),
                              onPressed: !_busy && source != null
                                  ? () => Navigator.of(context).pop(source)
                                  : null,
                              icon: const Icon(Icons.bookmark_add_outlined),
                              label: const Text('Add text', maxLines: 1),
                            ),
                          ),
                        ),
                        if (widget.onAddVisual != null && page.preview != null) ...[
                          const SizedBox(width: 8),
                          Expanded(
                            child: Tooltip(
                              message: _pageMarks.isEmpty
                                  ? 'Add rendered PDF page image to canvas'
                                  : 'Save rendered page with annotations to canvas',
                              child: OutlinedButton.icon(
                                key: const ValueKey('pdf-add-page-visual'),
                                onPressed: _busy || _addingVisual
                                    ? null
                                    : () => _addPageVisual(page),
                                icon: _addingVisual
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Icon(Icons.draw_outlined),
                                label: Text(
                                  _addingVisual
                                      ? 'Adding…'
                                      : _pageMarks.isEmpty
                                      ? 'Page image'
                                      : 'Marked image',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              )
            : null,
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
              padding: EdgeInsets.all(phoneLayout ? 12 : 16),
              children: [
                if (!phoneLayout) ...[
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
                        onPressed: _canChangePage && _requested > 1
                            ? () => _read(_requested - 1)
                            : null,
                        icon: const Icon(Icons.chevron_left),
                        label: const Text('Previous'),
                      ),
                      OutlinedButton.icon(
                        onPressed: _canChangePage &&
                                _requested < widget.session.pageCount
                            ? () => _read(_requested + 1)
                            : null,
                        icon: const Icon(Icons.chevron_right),
                        label: const Text('Next'),
                      ),
                    ],
                  ),
                ] else
                  Row(
                    children: [
                      IconButton(
                        tooltip: 'Previous page',
                        onPressed: _canChangePage && _requested > 1
                            ? () => _read(_requested - 1)
                            : null,
                        icon: const Icon(Icons.chevron_left),
                      ),
                      Expanded(
                        child: TextButton(
                          key: const ValueKey('pdf-page-jump-open'),
                          onPressed: _canChangePage ? _promptPageJump : null,
                          child: Text(
                            'Page $_requested of ${widget.session.pageCount}',
                            key: const ValueKey('pdf-page-index'),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Next page',
                        onPressed: _canChangePage &&
                                _requested < widget.session.pageCount
                            ? () => _read(_requested + 1)
                            : null,
                        icon: const Icon(Icons.chevron_right),
                      ),
                    ],
                  ),
                const SizedBox(height: 8),
                if (!phoneLayout) ...[
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          key: const ValueKey('pdf-page-jump'),
                          controller: _jump,
                          enabled: _canChangePage,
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
                  const SizedBox(height: 8),
                ],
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
                if (!phoneLayout) ...[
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
                            : _pageMarks.isEmpty
                            ? 'Add page image to canvas'
                            : 'Save marked page to canvas',
                      ),
                    ),
                    const Text(
                      'Page marks are included in the saved image. Move it or add more ink from the canvas.',
                    ),
                  ],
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

class _PdfInkPath {
  _PdfInkPath({
    required this.color,
    required this.widthFactor,
    required this.points,
  });

  final Color color;
  final double widthFactor;
  final List<Offset> points;

  Map<String, Object> toJson() => {
    'color': color.toARGB32(), 'width': widthFactor,
    'points': [for (final point in points) [point.dx, point.dy]],
  };

  factory _PdfInkPath.fromJson(Map<String, dynamic> json) => _PdfInkPath(
    color: Color(json['color'] as int),
    widthFactor: (json['width'] as num).toDouble(),
    points: (json['points'] as List)
        .map((point) => Offset((point[0] as num).toDouble(), (point[1] as num).toDouble()))
        .toList(),
  );
}

class _PdfMarksPainter extends CustomPainter {
  const _PdfMarksPainter(this.marks);

  final List<_PdfInkPath> marks;

  @override
  void paint(Canvas canvas, Size size) {
    for (final mark in marks) {
      if (mark.points.length < 2) continue;
      final path = Path()
        ..moveTo(mark.points.first.dx * size.width, mark.points.first.dy * size.height);
      for (final point in mark.points.skip(1)) {
        path.lineTo(point.dx * size.width, point.dy * size.height);
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = mark.color
          ..style = PaintingStyle.stroke
          ..strokeWidth = size.shortestSide * mark.widthFactor
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _PdfMarksPainter oldDelegate) =>
      !identical(marks, oldDelegate.marks) || marks != oldDelegate.marks;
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
