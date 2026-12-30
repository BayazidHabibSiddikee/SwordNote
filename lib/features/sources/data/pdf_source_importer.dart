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

class PdfStudyPage {
  const PdfStudyPage({
    required this.number,
    required this.source,
    required this.preview,
    this.textIssue,
    this.previewIssue,
  });
  final int number;
  final StudySourceDraft? source;
  final Uint8List? preview;
  final String? textIssue, previewIssue;
}

enum PdfTextStatus { available, noText, failed }

class PdfStudyText {
  const PdfStudyText(this.number, this.source, this.status, [this.issue]);
  final int number;
  final StudySourceDraft? source;
  final PdfTextStatus status;
  final String? issue;
}

abstract class PdfStudySession {
  String get filename;
  String get pdfDigest;
  int get pageCount;
  SavedPdfInput copyForBookshelf();
  Future<PdfStudyPage> readPage(int number);
  Future<PdfStudyText> readText(int number);
  Future<void> close();
}

/// Optional high-resolution rendering for on-device OCR of scanned pages.
/// Ordinary reading previews stay smaller to keep page navigation responsive.
abstract interface class PdfOcrPageRenderer {
  Future<Uint8List?> renderPageForOcr(int number);
}

/// Platform seam for local PDF bytes-to-page rendering and text extraction.
abstract interface class PdfRenderingAdapter {
  bool get isAvailable;

  Future<PdfStudySession> open({
    required String filename,
    required Uint8List bytes,
  });
}

class PdfRenderingAdapterFactory {
  const PdfRenderingAdapterFactory._();

  static PdfRenderingAdapter current({
    PlatformCapabilities? capabilities,
    Future<void> Function()? initialize,
  }) {
    final supported =
        (capabilities ?? PlatformCapabilities.current()).localPdfImport;
    return supported
        ? PdfrxPdfRenderingAdapter(initialize: initialize)
        : const UnavailablePdfRenderingAdapter();
  }
}

class PdfrxPdfRenderingAdapter implements PdfRenderingAdapter {
  const PdfrxPdfRenderingAdapter({this.initialize});

  final Future<void> Function()? initialize;

  @override
  bool get isAvailable => true;

  @override
  Future<PdfStudySession> open({
    required String filename,
    required Uint8List bytes,
  }) => _openStudyPdfBytesWithPdfrx(
    filename: filename,
    bytes: bytes,
    initialize: initialize,
  );
}

class UnavailablePdfRenderingAdapter implements PdfRenderingAdapter {
  const UnavailablePdfRenderingAdapter();

  @override
  bool get isAvailable => false;

  @override
  Future<PdfStudySession> open({
    required String filename,
    required Uint8List bytes,
  }) => Future.error(
    UnsupportedError('Local PDF rendering is unavailable on this platform.'),
  );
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
}) =>
    PdfRenderingAdapterFactory.current(initialize: initialize)
        .open(filename: filename, bytes: bytes);

Future<PdfStudySession> _openStudyPdfBytesWithPdfrx({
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

class _PdfiumStudySession implements PdfStudySession, PdfOcrPageRenderer {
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
  Future<PdfStudyText> _extract(int number) async {
    try {
      final raw = await _document.pages[number - 1].loadText();
      final extracted = raw?.fullText;
      if (extracted == null || extracted.trim().isEmpty) {
        return PdfStudyText(
          number,
          null,
          PdfTextStatus.noText,
          'No extractable page text. This page may be blank or scanned; OCR is not available.',
        );
      }
      return PdfStudyText(
        number,
        StudySourceDraft.fromPdfPage(
          filename: filename,
          page: number,
          pageCount: pageCount,
          pdfDigest: pdfDigest,
          extractedText: extracted,
        ),
        PdfTextStatus.available,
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
      final text = await _extract(number);
      final source = text.source;
      final textIssue = text.issue;
      String? previewIssue;
      Uint8List? preview;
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
            if (data != null)
              preview = data.buffer.asUint8List(
                data.offsetInBytes,
                data.lengthInBytes,
              );
            else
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
      );
    } finally {
      _end();
    }
  }

  @override
  Future<Uint8List?> renderPageForOcr(int number) async {
    _begin(number);
    try {
      final page = _document.pages[number - 1];
      final longEdge = math.max(page.width, page.height);
      if (!longEdge.isFinite || longEdge <= 0) {
        throw const FormatException('Invalid PDF page size.');
      }
      final scale = 2000 / longEdge;
      final width = (page.width * scale).round().clamp(1, 2000);
      final height = (page.height * scale).round().clamp(1, 2000);
      final image = await page.renderForDisplay(
        width: width,
        height: height,
        fullWidth: width.toDouble(),
        fullHeight: height.toDouble(),
        annotationRenderingMode: PdfAnnotationRenderingMode.none,
      );
      if (image == null) return null;
      try {
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        if (data == null) return null;
        return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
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
