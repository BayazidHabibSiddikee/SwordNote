import 'dart:convert';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/platform/platform_file_adapter.dart';
import '../domain/ink_training.dart';

final inkTrainingFilesProvider = Provider<InkTrainingFiles>(
  (_) => const InkTrainingFiles(),
);

/// Explicit file picker only. No background storage, sync or upload.
class InkTrainingFiles {
  const InkTrainingFiles();
  bool get available => PlatformFileAdapter.current().canImport;
  static const jsonType = XTypeGroup(
    label: 'Private ink JSON',
    extensions: ['json'],
    mimeTypes: ['application/json'],
    uniformTypeIdentifiers: ['public.json'],
  );

  Future<InkTrainingBatch?> chooseAndRead() async {
    if (!available) throw UnsupportedError('Private import unavailable.');
    final file = await PlatformFileAdapter.current().openFile(jsonType);
    return file == null ? null : readFile(file);
  }

  static Future<InkTrainingBatch> readFile(XFile file) async {
    final size = await file.length();
    if (!file.name.toLowerCase().endsWith('.json') ||
        size <= 0 ||
        size > InkTrainingBatch.maxBytes) {
      throw const FormatException('Select a private ink JSON under 8 MiB.');
    }
    final data = BytesBuilder(copy: false);
    await for (final chunk in file.openRead()) {
      if (data.length + chunk.length > InkTrainingBatch.maxBytes) {
        throw const FormatException('Private ink file exceeds 8 MiB.');
      }
      data.add(chunk);
    }
    if (data.length != size) {
      throw const FormatException('File changed while reading.');
    }
    return InkTrainingBatch.decode(utf8.decode(data.takeBytes()));
  }

  Future<bool> save(String json) async {
    if (!available) throw UnsupportedError('Private export unavailable.');
    final batch = InkTrainingBatch.decode(json);
    return _saveJson(batch.encode(), 'SwordNote-private-ink-samples.json');
  }

  Future<bool> saveBenchmark(String report) =>
      _saveJson(report, 'SwordNote-private-ink-baseline.json');

  Future<bool> savePairedBenchmark(String report) =>
      _saveJson(report, 'SwordNote-private-ink-paired-baseline.json');

  Future<bool> _saveJson(String json, String name) async {
    final bytes = Uint8List.fromList(utf8.encode(json));
    return PlatformFileAdapter.current().saveBytes(
      fileName: name,
      bytes: bytes,
      mimeType: 'application/json',
      type: jsonType,
    );
  }
}
