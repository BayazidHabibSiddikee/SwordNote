import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/providers/auth_providers.dart';
import '../../canvas/models/study_content.dart';
import 'notebook_text_export.dart';
import 'notebook_text_files.dart';

final notebookTextFilesProvider = Provider<NotebookTextFiles>(
  (_) => const NotebookTextFiles(),
);

class NotebookTextExportScreen extends ConsumerStatefulWidget {
  const NotebookTextExportScreen({
    super.key,
    required this.noteTitle,
    required this.content,
    required this.owner,
  });

  final String noteTitle;
  final StudyContent content;
  final String? owner;

  @override
  ConsumerState<NotebookTextExportScreen> createState() =>
      _NotebookTextExportScreenState();
}

class _NotebookTextExportScreenState
    extends ConsumerState<NotebookTextExportScreen> {
  final _selected = <int>{};
  final _scroll = ScrollController();
  bool _invalidated = false;
  bool _includeTitle = false, _includeSubjects = false, _busy = false;
  bool _preview = false;
  String? _status;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _toTop() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted && _scroll.hasClients) _scroll.jumpTo(0);
  });

  bool get _sameProfile {
    final auth = ref.read(authUserProvider).asData;
    return !_invalidated && auth != null && auth.value?.id == widget.owner;
  }

  NotebookTextExport _extract() => NotebookTextExport.create(
    noteTitle: widget.noteTitle,
    content: widget.content,
    selected: _selected,
    includeTitle: _includeTitle,
    includeSubjects: _includeSubjects,
  );

  void _edit(VoidCallback change) {
    setState(() {
      change();
      _preview = false;
      _status = null;
    });
  }

  Future<void> _write({required bool copy}) async {
    if (_busy || !_preview || _selected.isEmpty || !_sameProfile) return;
    final extract = _extract();
    setState(() {
      _busy = true;
      _status = null;
    });
    try {
      if (copy) {
        await Clipboard.setData(ClipboardData(text: extract.text));
        if (mounted && _sameProfile) {
          setState(() => _status = 'Selected text copied.');
        }
      } else {
        final saved = await ref
            .read(notebookTextFilesProvider)
            .save(extract, DateTime.now());
        if (mounted && _sameProfile) {
          setState(
            () => _status = saved
                ? 'Text file saved to the selected destination.'
                : 'Save canceled. No file was reported saved.',
          );
        }
      }
    } catch (_) {
      if (mounted && _sameProfile) {
        setState(
          () => _status = copy
              ? 'Could not copy text. Try again.'
              : 'Could not save text. Choose another destination or retry.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authUserProvider).asData;
    final valid =
        !_invalidated &&
        auth != null &&
        auth.value?.id == widget.owner &&
        !widget.content.unavailable;
    ref.listen(authUserProvider, (previous, next) {
      if (next.asData == null || next.asData!.value?.id != widget.owner) {
        if (mounted) {
          _edit(() {
            _invalidated = true;
            _selected.clear();
            _includeTitle = false;
            _includeSubjects = false;
          });
        }
      }
    });
    final files = ref.watch(notebookTextFilesProvider);
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        appBar: AppBar(title: const Text('Export study text')),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: !valid
                  ? const Padding(
                      padding: EdgeInsets.all(20),
                      child: Text(
                        'Notebook or profile unavailable. Return to your notebook and start again.',
                      ),
                    )
                  : ListView(
                      controller: _scroll,
                      padding: const EdgeInsets.all(16),
                      children: [
                        const Text(
                          'Choose what to include. Only selected typed sections are exported; handwriting, other notebooks, source files, flashcards and account data are not included automatically.',
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Plain UTF-8 text. Not encrypted. Choose a destination you trust or copy it yourself.',
                        ),
                        if (!_preview) ...[
                          const SizedBox(height: 12),
                          TextButton(
                            onPressed: _busy || widget.content.sections.isEmpty
                                ? null
                                : () => _edit(() {
                                    if (_selected.length ==
                                        widget.content.sections.length) {
                                      _selected.clear();
                                    } else {
                                      _selected.addAll(
                                        List.generate(
                                          widget.content.sections.length,
                                          (i) => i,
                                        ),
                                      );
                                    }
                                  }),
                            child: Text(
                              _selected.length == widget.content.sections.length
                                  ? 'Clear selection'
                                  : 'Select all sections',
                            ),
                          ),
                          for (
                            var i = 0;
                            i < widget.content.sections.length;
                            i++
                          )
                            CheckboxListTile(
                              key: ValueKey('export-section-$i'),
                              value: _selected.contains(i),
                              onChanged: _busy
                                  ? null
                                  : (value) => _edit(() {
                                      if (value == true) {
                                        _selected.add(i);
                                      } else {
                                        _selected.remove(i);
                                      }
                                    }),
                              title: Text(
                                widget.content.sections[i].title.isEmpty
                                    ? 'Untitled section ${i + 1}'
                                    : widget.content.sections[i].title,
                              ),
                              subtitle: Text(
                                widget.content.sections[i].text,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          SwitchListTile(
                            title: const Text('Include notebook title'),
                            value: _includeTitle,
                            onChanged: _busy
                                ? null
                                : (v) => _edit(() => _includeTitle = v),
                          ),
                          SwitchListTile(
                            title: const Text('Include subjects'),
                            value: _includeSubjects,
                            onChanged: _busy
                                ? null
                                : (v) => _edit(() => _includeSubjects = v),
                          ),
                          FilledButton(
                            onPressed: _selected.isEmpty || _busy
                                ? null
                                : () {
                                    setState(() {
                                      _preview = true;
                                      _status = null;
                                    });
                                    _toTop();
                                  },
                            child: const Text('Preview selected text'),
                          ),
                          if (widget.content.sections.isEmpty)
                            const Text('No typed sections to export.'),
                        ] else ...[
                          const SizedBox(height: 12),
                          Text(
                            '${_selected.length} selected sections · ${_extract().bytes.length} bytes',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          TextButton.icon(
                            onPressed: _busy
                                ? null
                                : () {
                                    _edit(() {});
                                    _toTop();
                                  },
                            icon: const Icon(Icons.edit_outlined),
                            label: const Text('Change selection'),
                          ),
                          FilledButton.icon(
                            onPressed: _busy || !files.canSave
                                ? null
                                : () => _write(copy: false),
                            icon: const Icon(Icons.download_outlined),
                            label: Text(_busy ? 'Working…' : 'Save text file'),
                          ),
                          OutlinedButton.icon(
                            onPressed: _busy ? null : () => _write(copy: true),
                            icon: const Icon(Icons.copy_outlined),
                            label: const Text('Copy selected text'),
                          ),
                          if (!files.canSave)
                            const Text(
                              'File saving is unavailable here. Copy the text instead.',
                            ),
                          if (_status != null)
                            Semantics(liveRegion: true, child: Text(_status!)),
                          const Divider(),
                          SelectableText(
                            _extract().text,
                            key: const ValueKey('export-preview-text'),
                          ),
                        ],
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
