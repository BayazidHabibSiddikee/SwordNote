import 'dart:typed_data';

import 'package:crypto/crypto.dart';

const savedPdfMaxBytes = 12 * 1024 * 1024;
const savedPdfMaxPages = 300;

class SavedPdf {
  const SavedPdf({
    required this.id,
    required this.filename,
    required this.digest,
    required this.byteLength,
    required this.pageCount,
    required this.lastPage,
  });
  final String id, filename, digest;
  final int byteLength, pageCount, lastPage;

  factory SavedPdf.fromRow(Map<String, Object?> row) {
    final result = SavedPdf(
      id: row['id'] as String,
      filename: row['filename'] as String,
      digest: row['digest'] as String,
      byteLength: row['byte_length'] as int,
      pageCount: row['page_count'] as int,
      lastPage: row['last_page'] as int,
    );
    if (result.id.isEmpty ||
        result.filename.isEmpty ||
        result.filename.length > 160 ||
        !RegExp(r'\.pdf$', caseSensitive: false).hasMatch(result.filename) ||
        RegExp(r'[/\\\x00-\x1f\x7f]').hasMatch(result.filename) ||
        !RegExp(r'^[0-9a-f]{64}$').hasMatch(result.digest) ||
        result.byteLength < 5 ||
        result.byteLength > savedPdfMaxBytes ||
        result.pageCount < 1 ||
        result.pageCount > savedPdfMaxPages ||
        result.lastPage < 1 ||
        result.lastPage > result.pageCount) {
      throw const FormatException('Invalid stored PDF metadata.');
    }
    return result;
  }
}

class SavedPdfInput {
  SavedPdfInput({
    required String filename,
    required this.pageCount,
    required Uint8List bytes,
  }) : filename = filename.split(RegExp(r'[/\\]')).last,
       bytes = Uint8List.fromList(bytes) {
    if (this.filename.length > 160 ||
        !RegExp(r'\.pdf$', caseSensitive: false).hasMatch(this.filename) ||
        RegExp(r'[\x00-\x1f\x7f]').hasMatch(this.filename) ||
        this.bytes.length < 5 ||
        this.bytes.length > savedPdfMaxBytes ||
        pageCount < 1 ||
        pageCount > savedPdfMaxPages ||
        this.bytes[0] != 37 ||
        this.bytes[1] != 80 ||
        this.bytes[2] != 68 ||
        this.bytes[3] != 70 ||
        this.bytes[4] != 45) {
      throw const FormatException('Invalid or oversized saved PDF.');
    }
  }
  final String filename;
  final int pageCount;
  final Uint8List bytes;
  String get digest => sha256.convert(bytes).toString();
}

class StoredPdf {
  StoredPdf(this.metadata, Uint8List bytes)
    : bytes = Uint8List.fromList(bytes) {
    if (this.bytes.length != metadata.byteLength ||
        sha256.convert(this.bytes).toString() != metadata.digest) {
      throw const FormatException('Saved PDF integrity check failed.');
    }
  }
  final SavedPdf metadata;
  final Uint8List bytes;
}
