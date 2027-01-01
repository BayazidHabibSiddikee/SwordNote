import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../data/pdf_source_importer.dart';
import '../domain/saved_pdf.dart';
import '../domain/study_source.dart';
import 'pdf_study_reader_screen.dart';

class PdfBookshelfActions {
  const PdfBookshelfActions({
    required this.load,
    required this.save,
    required this.read,
    required this.position,
    required this.loadPageMarks,
    required this.savePageMarks,
    required this.remove,
    this.addVisual,
  });
  final Future<List<SavedPdf>> Function() load;
  final Future<SavedPdf> Function(SavedPdfInput) save;
  final Future<StoredPdf> Function(String) read;
  final Future<void> Function(String, int) position;
  final Future<String?> Function(String, int) loadPageMarks;
  final Future<void> Function(String, int, String) savePageMarks;
  final Future<void> Function(String title, Uint8List pngBytes)? addVisual;
  final Future<void> Function(String) remove;
}

class PdfBookshelfScreen extends StatefulWidget {
  const PdfBookshelfScreen({
    super.key,
    required this.actions,
    this.pick = pickLocalStudyPdf,
    this.openStored = _open,
  });
  final PdfBookshelfActions actions;
  final Future<PdfStudySession?> Function() pick;
  final Future<PdfStudySession> Function(StoredPdf) openStored;
  static Future<PdfStudySession> _open(StoredPdf pdf) =>
      openStudyPdfBytes(filename: pdf.metadata.filename, bytes: pdf.bytes);
  @override
  State<PdfBookshelfScreen> createState() => _PdfBookshelfScreenState();
}

class _PdfBookshelfScreenState extends State<PdfBookshelfScreen> {
  late Future<List<SavedPdf>> _items = widget.actions.load();
  bool _busy = false;
  String? _error;
  void _reload() {
    if (mounted) {
      setState(() {
        _items = widget.actions.load();
      });
    }
  }

  Future<bool> _show(SavedPdf metadata, PdfStudySession session) async {
    try {
      if (session.pdfDigest != metadata.digest ||
          session.pageCount != metadata.pageCount)
        throw const FormatException(
          'Saved PDF no longer matches its metadata.',
        );
      if (!mounted) return false;
      final draft = await Navigator.of(context).push<StudySourceDraft>(
        MaterialPageRoute(
          builder: (_) => PdfStudyReaderScreen(
            session: session,
            initialPage: metadata.lastPage,
            onPageRead: (page) => widget.actions.position(metadata.id, page),
            onLoadPageMarks: (page) => widget.actions.loadPageMarks(metadata.id, page),
            onSavePageMarks: (page, marks) =>
                widget.actions.savePageMarks(metadata.id, page, marks),
            onAddVisual: widget.actions.addVisual,
          ),
        ),
      );
      if (mounted && draft != null) {
        Navigator.of(context).pop(draft);
        return true;
      }
      return false;
    } finally {
      await session.close();
    }
  }

  Future<void> _import() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    PdfStudySession? session;
    try {
      session = await widget.pick();
      if (!mounted || session == null) return;
      final picked = session;
      final approved = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Keep a local PDF copy?'),
          content: Text(
            '${picked.filename}\n${picked.pageCount} physical pages. This private copy is included in portable notebook backups, but not cloud sync. Keep the original file separately.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Save local copy'),
            ),
          ],
        ),
      );
      if (!mounted || approved != true) return;
      final saved = await widget.actions.save(picked.copyForBookshelf());
      final opened = picked;
      session = null;
      if (!await _show(saved, opened)) _reload();
    } catch (_) {
      if (mounted)
        setState(
          () => _error = 'Could not save or open PDF. Check available storage and document integrity; your original file was not changed.',
        );
    } finally {
      await session?.close();
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openSaved(SavedPdf item) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final copy = await widget.actions.read(item.id);
      final session = await widget.openStored(copy);
      if (!await _show(copy.metadata, session)) _reload();
    } catch (_) {
      if (mounted)
        setState(
          () => _error = 'Could not reopen this saved PDF. The existing copy and its citations are unchanged.',
        );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _remove(SavedPdf item) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove local PDF copy?'),
        content: Text(
          '${item.filename}\nSaved page citations remain. The original file elsewhere is not deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remove copy'),
          ),
        ],
      ),
    );
    if (!mounted || yes != true || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.actions.remove(item.id);
      _reload();
    } catch (_) {
      if (mounted)
        setState(() => _error = 'Could not remove the local PDF copy.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final phoneLayout = MediaQuery.sizeOf(context).shortestSide < 600;
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('PDF bookshelf'),
          actions: phoneLayout
              ? [
                  IconButton(
                    key: const ValueKey('bookshelf-add'),
                    tooltip: 'Keep a PDF',
                    onPressed: _busy ? null : _import,
                    icon: const Icon(Icons.add),
                  ),
                ]
              : null,
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              padding: EdgeInsets.all(phoneLayout ? 12 : 16),
              children: [
                Text(
                  phoneLayout
                      ? 'Saved PDFs stay on this device. Tap one to continue reading.'
                      : 'Reopen saved PDF copies and resume your last read page. PDFs stay local and travel in portable notebook backups; saved quotations also travel with your notebook.',
                  style: phoneLayout
                      ? Theme.of(context).textTheme.bodySmall
                      : null,
                ),
                if (!phoneLayout) ...[
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    key: const ValueKey('bookshelf-add'),
                    onPressed: _busy ? null : _import,
                    icon: const Icon(Icons.add),
                    label: const Text('Keep a PDF'),
                  ),
                ],
                if (_busy) const LinearProgressIndicator(),
                if (_error != null)
                  Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                FutureBuilder<List<SavedPdf>>(
                  future: _items,
                  builder: (context, snapshot) {
                    if (snapshot.hasError)
                      return Column(
                        children: [
                          const Text('Saved PDFs unavailable.'),
                          TextButton(
                            onPressed: _busy ? null : _reload,
                            child: const Text('Retry'),
                          ),
                        ],
                      );
                    if (!snapshot.hasData)
                      return const Center(child: CircularProgressIndicator());
                    if (snapshot.data!.isEmpty)
                      return const Padding(
                        padding: EdgeInsets.all(16),
                        child: Text('No saved PDFs yet.'),
                      );
                    return Column(
                      children: [
                        for (final pdf in snapshot.data!)
                          Card(
                            child: ListTile(
                              title: Text(pdf.filename),
                              subtitle: Text(
                                'Resume page ${pdf.lastPage} of ${pdf.pageCount} · ${(pdf.byteLength / 1024 / 1024).toStringAsFixed(2)} MiB',
                              ),
                              onTap: _busy ? null : () => _openSaved(pdf),
                              trailing: IconButton(
                                tooltip: 'Remove local PDF copy',
                                onPressed: _busy ? null : () => _remove(pdf),
                                icon: const Icon(Icons.delete_outline),
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
