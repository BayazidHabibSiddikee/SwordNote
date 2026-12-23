import 'package:android_file_picker/android_file_picker.dart';
import 'package:file_picker_darwin/file_picker_darwin.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';

import 'notebook_text_export.dart';

class NotebookTextFiles {
  const NotebookTextFiles();
  static const textType = XTypeGroup(
    label: 'Plain text',
    extensions: ['txt'],
    uniformTypeIdentifiers: ['public.plain-text'],
    mimeTypes: ['text/plain'],
  );

  bool get canSave =>
      !kIsWeb && defaultTargetPlatform != TargetPlatform.fuchsia;

  Future<bool> save(NotebookTextExport export, DateTime now) async {
    if (!canSave) throw UnsupportedError('File export is unavailable.');
    final name = NotebookTextExport.filename(now);
    final bytes = export.bytes;
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return await FilePickerAndroid().saveFile(
              fileName: name,
              bytes: bytes,
              mimeType: 'text/plain',
            ) !=
            null;
      case TargetPlatform.iOS:
      case TargetPlatform.macOS:
        return await FilePickerDarwin().saveFile(
              fileName: name,
              bytes: bytes,
              mimeType: 'text/plain',
            ) !=
            null;
      case TargetPlatform.windows:
      case TargetPlatform.linux:
        final selected = await getSaveLocation(
          suggestedName: name,
          acceptedTypeGroups: [textType],
        );
        if (selected == null) return false;
        await XFile.fromData(
          bytes,
          mimeType: 'text/plain',
          name: name,
        ).saveTo(selected.path);
        return true;
      case TargetPlatform.fuchsia:
        throw UnsupportedError('File export is unavailable.');
    }
  }
}
