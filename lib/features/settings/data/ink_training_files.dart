import 'dart:convert';
import 'dart:typed_data';

import 'package:android_file_picker/android_file_picker.dart';
import 'package:file_picker_darwin/file_picker_darwin.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/ink_training.dart';

final inkTrainingFilesProvider = Provider<InkTrainingFiles>(
  (_) => const InkTrainingFiles(),
);

/// Explicit file picker only. No background storage, sync or upload.
class InkTrainingFiles {
  const InkTrainingFiles();
  bool get available =>
      !kIsWeb && defaultTargetPlatform != TargetPlatform.fuchsia;
  Future<bool> save(String json) async {
    if (!available) throw UnsupportedError('Private export unavailable.');
    final batch = InkTrainingBatch.decode(json);
    final bytes = Uint8List.fromList(utf8.encode(batch.encode()));
    const name = 'SwordNote-private-ink-samples.json';
    const type = XTypeGroup(
      label: 'Private ink JSON',
      extensions: ['json'],
      mimeTypes: ['application/json'],
      uniformTypeIdentifiers: ['public.json'],
    );
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return await FilePickerAndroid().saveFile(
              fileName: name,
              bytes: bytes,
              mimeType: 'application/json',
            ) !=
            null;
      case TargetPlatform.iOS:
        return await FilePickerDarwin().saveFile(
              fileName: name,
              bytes: bytes,
              mimeType: 'application/json',
            ) !=
            null;
      case TargetPlatform.linux:
      case TargetPlatform.windows:
      case TargetPlatform.macOS:
        final selected = await getSaveLocation(
          suggestedName: name,
          acceptedTypeGroups: [type],
        );
        if (selected == null) return false;
        await XFile.fromData(
          bytes,
          name: name,
          mimeType: 'application/json',
        ).saveTo(selected.path);
        return true;
      case TargetPlatform.fuchsia:
        throw UnsupportedError('Private export unavailable.');
    }
  }
}
