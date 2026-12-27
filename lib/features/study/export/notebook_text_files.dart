import 'package:file_selector/file_selector.dart';

import '../../../core/platform/platform_file_adapter.dart';

import 'notebook_text_export.dart';

class NotebookTextFiles {
  const NotebookTextFiles();
  static const textType = XTypeGroup(
    label: 'Plain text',
    extensions: ['txt'],
    uniformTypeIdentifiers: ['public.plain-text'],
    mimeTypes: ['text/plain'],
  );

  bool get canSave => PlatformFileAdapter.current().canExport;

  Future<bool> save(NotebookTextExport export, DateTime now) async {
    final name = NotebookTextExport.filename(now);
    return PlatformFileAdapter.current().saveBytes(
      fileName: name,
      bytes: export.bytes,
      mimeType: 'text/plain',
      type: textType,
    );
  }
}
