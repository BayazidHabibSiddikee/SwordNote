import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';

import '../data/pdf_source_importer.dart';
import '../data/offline_math_scan.dart';
import '../domain/scan_formula_draft.dart';
import '../../science_lab/text_visualization_screen.dart';

/// A separate image selection route; never creates a fabricated text quote.
class PdfRasterQuestionScreen extends StatefulWidget {
  const PdfRasterQuestionScreen({
    super.key,
    required this.session,
    required this.page,
    this.recognize,
  });
  final PdfStudySession session;
  final PdfStudyPage page;
  final Future<String> Function(Uint8List)? recognize;

  @override
  State<PdfRasterQuestionScreen> createState() =>
      _PdfRasterQuestionScreenState();
}

class _PdfRasterQuestionScreenState extends State<PdfRasterQuestionScreen> {
  Offset? _start, _end;
  Rect? _region;
  bool _busy = false;
  String? _issue;

  Future<void> _review({bool recognize = false}) async {
    final region = _region;
    if (_busy || region == null) return;
    setState(() {
      _busy = true;
      _issue = null;
    });
    try {
      final crop = await widget.session.readQuestionCrop(
        widget.page.number,
        region,
      );
      if (!mounted) return;
      if (crop.page != widget.page.number ||
          crop.pdfDigest != widget.session.pdfDigest) {
        throw StateError('Crop source changed.');
      }
      if (crop.isUniformWhite) {
        setState(
          () => _issue =
              'This region is completely white. Mark the question itself.',
        );
        return;
      }
      final raw = recognize
          ? await (widget.recognize ?? OfflineMathScan().recognize)(crop.png)
          : null;
      if (!mounted) return;
      final draft = raw == null ? null : ScanFormulaDraft.tryFromOcr(raw);
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => TextVisualizationScreen(
            initialText: draft?.reviewText ?? '',
            sourceQuestionReference: _RasterQuestionReference(
              crop: crop,
              raw: raw,
            ),
          ),
        ),
      );
    } catch (_) {
      if (mounted)
        setState(
          () => _issue = recognize
              ? 'Could not recognize this equation. Try a tighter selection or review it manually.'
              : 'Could not prepare this region. Mark it again and retry.',
        );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.page.previewSize!;
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        appBar: AppBar(
          title: Text('Mark page ${widget.page.number}'),
          actions: [
            IconButton(
              tooltip: 'Clear selected region',
              onPressed: _busy || _region == null
                  ? null
                  : () => setState(() {
                      _region = null;
                      _start = _end = null;
                      _issue = null;
                    }),
              icon: const Icon(Icons.clear),
            ),
            IconButton(
              tooltip: 'Review selected image',
              onPressed: _busy || _region == null ? null : () => _review(),
              icon: const Icon(Icons.school_outlined),
            ),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              const Padding(
                padding: EdgeInsets.all(8),
                child: Text(
                  'Mark one equation closely, leaving a little margin. Compare recognized text with the image before using it.',
                ),
              ),
              if (_busy) const LinearProgressIndicator(),
              if (_issue != null) Text(_issue!),
              Expanded(
                child: Center(
                  child: AspectRatio(
                    aspectRatio: size.aspectRatio,
                    child: LayoutBuilder(
                      builder: (context, c) {
                        Offset norm(Offset p) => Offset(
                          (p.dx / c.maxWidth).clamp(0.0, 1.0),
                          (p.dy / c.maxHeight).clamp(0.0, 1.0),
                        );
                        Rect display(Rect r) => Rect.fromLTRB(
                          r.left * c.maxWidth,
                          r.top * c.maxHeight,
                          r.right * c.maxWidth,
                          r.bottom * c.maxHeight,
                        );
                        final selected = _start != null && _end != null
                            ? Rect.fromPoints(_start!, _end!)
                            : _region;
                        return GestureDetector(
                          key: const ValueKey('pdf-raster-mark-surface'),
                          dragStartBehavior: DragStartBehavior.down,
                          behavior: HitTestBehavior.opaque,
                          onPanStart: _busy
                              ? null
                              : (d) => setState(() {
                                  _start = _end = norm(d.localPosition);
                                  _region = null;
                                  _issue = null;
                                }),
                          onPanUpdate: _busy
                              ? null
                              : (d) => setState(
                                  () => _end = norm(d.localPosition),
                                ),
                          onPanCancel: _busy
                              ? null
                              : () => setState(() => _start = _end = null),
                          onPanEnd: _busy
                              ? null
                              : (_) => setState(() {
                                  if (_start != null && _end != null) {
                                    final r = Rect.fromPoints(_start!, _end!);
                                    if (r.width >= .01 && r.height >= .01) {
                                      _region = r;
                                    } else {
                                      _issue = 'Drag a larger rectangle around the question.';
                                    }
                                  }
                                  _start = _end = null;
                                }),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              Image.memory(
                                widget.page.preview!,
                                fit: BoxFit.fill,
                                semanticLabel:
                                    'Rendered PDF physical page ${widget.page.number}',
                              ),
                              if (selected != null)
                                Positioned.fromRect(
                                  rect: display(selected),
                                  child: IgnorePointer(
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        border: Border.all(
                                          color: Theme.of(context)
                                              .colorScheme
                                              .primary,
                                          width: 2,
                                        ),
                                        color: Theme.of(context)
                                            .colorScheme
                                            .primary
                                            .withValues(alpha: .15),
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
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(8),
                child: Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (!kIsWeb)
                      FilledButton.icon(
                        key: const ValueKey('pdf-recognize-equation'),
                        onPressed: _busy || _region == null
                            ? null
                            : () => _review(recognize: true),
                        icon: const Icon(Icons.document_scanner_outlined),
                        label: const Text('Recognize equation'),
                      ),
                    FilledButton.tonalIcon(
                      key: const ValueKey('pdf-review-raster-region'),
                      onPressed: _busy || _region == null
                          ? null
                          : () => _review(),
                      icon: const Icon(Icons.edit_outlined),
                      label: const Text('Type instead'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RasterQuestionReference extends StatelessWidget {
  const _RasterQuestionReference({required this.crop, this.raw});
  final PdfQuestionCrop crop;
  final String? raw;

  @override
  Widget build(BuildContext context) => ExpansionTile(
    initiallyExpanded: true,
    key: const ValueKey('pdf-raster-reference'),
    title: Text('${crop.filename} · physical page ${crop.page}'),
    subtitle: const Text('Marked image — transcription is not verified'),
    children: [
      Image.memory(
        crop.png,
        key: const ValueKey('pdf-question-crop'),
        fit: BoxFit.contain,
        semanticLabel: 'Original marked question image',
      ),
      if (raw != null) ...[
        const Text(
          'Recognized text — check every sign, power and symbol against the image.',
        ),
        SelectableText(raw!, key: const ValueKey('pdf-ocr-raw')),
        if (ScanFormulaDraft.tryFromOcr(raw!) == null)
          const Text(
            'This result could not be converted safely. Type the equation below.',
          ),
      ] else
        const Text(
          'Type the question below, including all signs, powers and units.',
        ),
      const Text(
        'This is a temporary review and is not a saved text citation.',
      ),
      SelectableText(
        'PDF SHA-256: ${crop.pdfDigest}\nCrop SHA-256: ${crop.imageDigest}',
        style: Theme.of(context).textTheme.bodySmall,
      ),
    ],
  );
}
