import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:crypto/crypto.dart';
import 'package:file_selector/file_selector.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../core/platform/platform_capabilities.dart';
import '../../../core/platform/platform_file_adapter.dart';
import '../domain/study_source.dart';
import '../domain/saved_pdf.dart';
import 'pdf_page_mark_layout.dart';

class PdfStudyPage {
  const PdfStudyPage({
    required this.number,
    required this.source,
    required this.preview,
    this.textIssue,
    this.previewIssue,
    this.markLayout,
    this.previewSize,
  });
  final int number;
  final StudySourceDraft? source;
  final Uint8List? preview;
  final String? textIssue, previewIssue;
  final PdfPageMarkLayout? markLayout;
  final ui.Size? previewSize;
}

enum PdfTextStatus { available, noText, failed }

class PdfStudyText {
  const PdfStudyText(
    this.number,
    this.source,
    this.status, [
    this.issue,
    this.markLayout,
  ]);
  final int number;
  final StudySourceDraft? source;
  final PdfTextStatus status;
  final String? issue;
  final PdfPageMarkLayout? markLayout;
}

/// Temporary raster evidence, not a text-backed source or verified quote.
class PdfQuestionCrop {
  const PdfQuestionCrop({
    required this.filename,
    required this.pdfDigest,
    required this.page,
    required this.region,
    required this.png,
    required this.size,
    required this.imageDigest,
    required this.isUniformWhite,
  });
  final String filename, pdfDigest, imageDigest;
  final int page;
  final ui.Rect region;
  final Uint8List png;
  final ui.Size size;
  // Strict uniform white only; not a general text/blank detector.
  final bool isUniformWhite;
}

abstract class PdfStudySession {
  String get filename;
  String get pdfDigest;
  int get pageCount;
  SavedPdfInput copyForBookshelf();
  Future<PdfStudyPage> readPage(int number);
  Future<PdfStudyText> readText(int number);
  Future<PdfQuestionCrop> readQuestionCrop(int number, ui.Rect normalized);
  Future<void> close();
}

const maxPdfBytes = 12 * 1024 * 1024;
const maxPdfPages = 300;

Future<PdfStudySession?> pickLocalStudyPdf() async {
  if (!PlatformCapabilities.current().localPdfImport) {
    throw UnsupportedError('Local PDF import is unavailable.');
  }
  const group = XTypeGroup(
    label: 'PDF',
    extensions: ['pdf'],
    mimeTypes: ['application/pdf'],
    uniformTypeIdentifiers: ['com.adobe.pdf'],
  );
  final file = await PlatformFileAdapter.current().openFile(group);
  if (file == null) return null;
  final length = await file.length();
  if (length <= 0 || length > maxPdfBytes)
    throw const FormatException('PDF must be nonempty and at most 12 MiB.');
  final buffer = BytesBuilder(copy: false);
  await for (final chunk in file.openRead(0, length)) {
    if (buffer.length + chunk.length > maxPdfBytes)
      throw const FormatException('PDF exceeds 12 MiB.');
    buffer.add(chunk);
  }
  if (buffer.length != length || await file.length() != length)
    throw const FormatException('PDF changed while reading. Select it again.');
  return openStudyPdfBytes(filename: file.name, bytes: buffer.takeBytes());
}

/// Select an explicit local file. Initialization can be injected only for
/// host engine tests; the normal app uses the Flutter platform initializer.
Future<PdfStudySession> openStudyPdfBytes({
  required String filename,
  required Uint8List bytes,
  Future<void> Function()? initialize,
}) async {
  final name = filename.split(RegExp(r'[/\\]')).last;
  if (!RegExp(r'\.pdf$', caseSensitive: false).hasMatch(name) ||
      RegExp(r'[\x00-\x1f\x7f]').hasMatch(name) ||
      bytes.length < 5 ||
      bytes.length > maxPdfBytes ||
      bytes[0] != 37 ||
      bytes[1] != 80 ||
      bytes[2] != 68 ||
      bytes[3] != 70 ||
      bytes[4] != 45) {
    throw const FormatException(
      'Select a valid PDF file no larger than 12 MiB.',
    );
  }
  final input = Uint8List.fromList(bytes);
  final digest = sha256.convert(input).toString();
  PdfDocument? document;
  try {
    if (initialize != null) {
      await initialize();
    } else {
      await pdfrxFlutterInitialize();
    }
    document = await PdfDocument.openData(
      input,
      sourceName: 'study-$digest',
      useProgressiveLoading: false,
      allowDataOwnershipTransfer: false,
    );
    if (document.isEncrypted)
      throw const FormatException('Encrypted PDFs are not supported.');
    if (document.pages.isEmpty || document.pages.length > maxPdfPages) {
      throw const FormatException('Choose a PDF with 1–300 physical pages.');
    }
    return _PdfiumStudySession(document, name, digest, input);
  } on FormatException {
    await document?.dispose();
    rethrow;
  } catch (_) {
    await document?.dispose();
    throw const FormatException(
      'Could not open this PDF locally. Invalid, encrypted or unavailable PDF engine.',
    );
  }
}

class _PdfiumStudySession implements PdfStudySession {
  _PdfiumStudySession(
    this._document,
    this.filename,
    this.pdfDigest,
    this._original,
  );
  final Uint8List _original;
  @override
  SavedPdfInput copyForBookshelf() {
    if (_closed) throw StateError('PDF closed.');
    return SavedPdfInput(
      filename: filename,
      pageCount: pageCount,
      bytes: _original,
    );
  }

  final PdfDocument _document;
  @override
  final String filename, pdfDigest;
  @override
  int get pageCount => _document.pages.length;
  bool _closed = false, _busy = false;
  Completer<void>? _idle;
  Future<PdfStudyText> _extract(
    int number, {
    bool includeLayout = false,
  }) async {
    try {
      final page = _document.pages[number - 1];
      final raw = await page.loadText();
      final extracted = raw?.fullText;
      if (extracted == null || extracted.trim().isEmpty) {
        return PdfStudyText(
          number,
          null,
          PdfTextStatus.noText,
          'No extractable page text. This page may be blank or scanned. Mark a rendered region to review it manually.',
        );
      }
      final source = StudySourceDraft.fromPdfPage(
        filename: filename,
        page: number,
        pageCount: pageCount,
        pdfDigest: pdfDigest,
        extractedText: extracted,
      );
      PdfPageMarkLayout? layout;
      // Geometry is optional. Extraction remains usable when unsupported.
      if (includeLayout && raw != null) {
        try {
          layout = PdfPageMarkLayout.fromRaw(
            raw: raw,
            source: source,
            width: page.width,
            height: page.height,
            rotation: page.rotation,
          );
        } catch (_) {
          layout = null;
        }
      }
      return PdfStudyText(
        number,
        source,
        PdfTextStatus.available,
        null,
        layout,
      );
    } on FormatException catch (error) {
      return PdfStudyText(number, null, PdfTextStatus.failed, error.message);
    } catch (_) {
      return PdfStudyText(
        number,
        null,
        PdfTextStatus.failed,
        'Text extraction failed for this page.',
      );
    }
  }

  void _begin(int number) {
    if (_closed || _busy) throw StateError('PDF is closed or busy.');
    if (number < 1 || number > pageCount)
      throw const FormatException('Choose a valid physical page.');
    _busy = true;
    _idle = Completer<void>();
  }

  void _end() {
    _busy = false;
    _idle?.complete();
    _idle = null;
  }

  @override
  Future<PdfStudyText> readText(int number) async {
    _begin(number);
    try {
      return await _extract(number);
    } finally {
      _end();
    }
  }

  @override
  Future<PdfStudyPage> readPage(int number) async {
    _begin(number);
    try {
      final page = _document.pages[number - 1];
      final text = await _extract(number, includeLayout: true);
      final source = text.source;
      final textIssue = text.issue;
      String? previewIssue;
      Uint8List? preview;
      ui.Size? previewSize;
      try {
        final scale = 1000 / math.max(page.width, page.height);
        if (!scale.isFinite ||
            scale <= 0 ||
            page.width <= 0 ||
            page.height <= 0)
          throw StateError('Invalid PDF page size');
        final width = (page.width * scale).round().clamp(1, 1000);
        final height = (page.height * scale).round().clamp(1, 1000);
        final image = await page.renderForDisplay(
          width: width,
          height: height,
          fullWidth: width.toDouble(),
          fullHeight: height.toDouble(),
          annotationRenderingMode: PdfAnnotationRenderingMode.none,
        );
        if (image == null) {
          previewIssue = 'Page preview unavailable.';
        } else {
          try {
            final data = await image.toByteData(format: ui.ImageByteFormat.png);
            if (data != null) {
              previewSize = ui.Size(
                image.width.toDouble(),
                image.height.toDouble(),
              );
              preview = data.buffer.asUint8List(
                data.offsetInBytes,
                data.lengthInBytes,
              );
            } else
              previewIssue = 'Page preview unavailable.';
          } finally {
            image.dispose();
          }
        }
      } catch (_) {
        previewIssue = 'Page preview unavailable. Extracted text is separate.';
      }
      return PdfStudyPage(
        number: number,
        source: source,
        preview: preview,
        textIssue: textIssue,
        previewIssue: previewIssue,
        markLayout: preview == null ? null : text.markLayout,
        previewSize: previewSize,
      );
    } finally {
      _end();
    }
  }

  @override
  Future<PdfQuestionCrop> readQuestionCrop(
    int number,
    ui.Rect normalized,
  ) async {
    _begin(number);
    try {
      if (!normalized.isFinite ||
          normalized.left < 0 ||
          normalized.top < 0 ||
          normalized.right > 1 ||
          normalized.bottom > 1 ||
          normalized.width < .01 ||
          normalized.height < .01) {
        throw const FormatException(
          'Mark a larger region inside the PDF page.',
        );
      }
      final page = _document.pages[number - 1];
      if (!page.width.isFinite ||
          !page.height.isFinite ||
          page.width <= 0 ||
          page.height <= 0) {
        throw const FormatException('Invalid PDF page dimensions.');
      }
      // Render only the region at up to 300 dpi, not the low-res preview.
      // Cap both the virtual render and the actual bitmap.
      final scale = math.min(
        300 / 72,
        math.min(
          4096 / math.max(page.width, page.height),
          1598 /
              math.max(
                page.width * normalized.width,
                page.height * normalized.height,
              ),
        ),
      );
      final fw = (page.width * scale).round();
      final fh = (page.height * scale).round();
      final x = (fw * normalized.left).floor();
      final y = (fh * normalized.top).floor();
      final w = (fw * normalized.right).ceil() - x;
      final h = (fh * normalized.bottom).ceil() - y;
      if (w < 16 || h < 16 || w > 1600 || h > 1600) {
        throw const FormatException('Mark a readable region inside the page.');
      }
      final image = await page.renderForDisplay(
        x: x,
        y: y,
        width: w,
        height: h,
        fullWidth: fw.toDouble(),
        fullHeight: fh.toDouble(),
        annotationRenderingMode: PdfAnnotationRenderingMode.none,
      );
      if (image == null)
        throw StateError('Could not render the marked region.');
      try {
        if (image.width != w || image.height != h) {
          throw StateError('Unexpected crop dimensions.');
        }
        // White-only regions must never go to an OCR engine. Some models
        // hallucinate a character even on a completely white crop.
        final rgba = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        if (rgba == null || rgba.lengthInBytes != w * h * 4) {
          throw StateError('Could not inspect the marked region.');
        }
        final pixels = rgba.buffer.asUint8List(
          rgba.offsetInBytes,
          rgba.lengthInBytes,
        );
        final isUniformWhite = pixels.every((channel) => channel == 255);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        if (data == null || data.lengthInBytes > 12 * 1024 * 1024) {
          throw StateError('Could not prepare the marked region.');
        }
        final bytes = Uint8List.fromList(
          data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        );
        return PdfQuestionCrop(
          filename: filename,
          pdfDigest: pdfDigest,
          page: number,
          region: ui.Rect.fromLTRB(x / fw, y / fh, (x + w) / fw, (y + h) / fh),
          png: bytes,
          size: ui.Size(w.toDouble(), h.toDouble()),
          imageDigest: sha256.convert(bytes).toString(),
          isUniformWhite: isUniformWhite,
        );
      } finally {
        image.dispose();
      }
    } finally {
      _end();
    }
  }

  @override
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    // A route removed by account changes or system navigation must still
    // release the document only after native page work finishes.
    await _idle?.future;
    await _document.dispose();
  }
}
