import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/theme.dart';
import '../../../providers/canvas_providers.dart';
import '../../../providers/project_providers.dart';
import '../../../providers/revision_providers.dart';
import '../../auth/providers/auth_providers.dart';
import '../data/archive_files.dart';
import '../data/study_archive_repository.dart';
import '../domain/study_archive.dart';

final archiveStoreProvider = Provider<StudyArchiveRepository>(
  (ref) => ref.watch(canvasRepositoryProvider).archive,
);
final archiveFilesProvider = Provider<ArchiveFiles>(
  (ref) => const ArchiveFiles(),
);

enum _Mode { exporting, importing }

class ArchiveScreen extends ConsumerStatefulWidget {
  const ArchiveScreen({super.key});
  @override
  ConsumerState<ArchiveScreen> createState() => _ArchiveScreenState();
}

class _ArchiveScreenState extends ConsumerState<ArchiveScreen> {
  StudyArchive? _preview;
  _Mode? _mode;
  String? _owner;
  bool _busy = false;
  bool _confirming = false;
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  String? _message;
  bool _error = false;

  bool _sameProfile(String? owner) {
    final auth = ref.read(authUserProvider);
    return auth.asData != null && auth.asData!.value?.id == owner;
  }

  void _status(String text, {bool error = false}) {
    if (mounted)
      setState(() {
        _message = text;
        _error = error;
      });
  }

  void _clear() {
    _preview = null;
    _mode = null;
    _owner = null;
  }

  Future<void> _prepare(_Mode mode) async {
    if (_busy) return;
    final auth = ref.read(authUserProvider).asData;
    if (auth == null) return;
    final owner = auth.value?.id;
    setState(() {
      _busy = true;
      _message = null;
      _clear();
    });
    try {
      final store = ref.read(archiveStoreProvider);
      final archive = mode == _Mode.exporting
          ? await store.capture(owner)
          : await ref.read(archiveFilesProvider).chooseAndRead();
      if (!mounted) return;
      if (archive == null) {
        _status('File selection canceled. Nothing changed.');
        return;
      }
      if (!_sameProfile(owner)) {
        _status('Profile changed. Start again.', error: true);
        return;
      }
      if (mode == _Mode.importing) await store.validate(archive);
      if (!mounted) return;
      if (!_sameProfile(owner)) {
        _status('Profile changed. Start again.', error: true);
        return;
      }
      setState(() {
        _preview = archive;
        _owner = owner;
        _mode = mode;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _scroll.hasClients) _scroll.jumpTo(0);
      });
    } catch (_) {
      _status(
        mode == _Mode.exporting
            ? 'Cannot prepare this backup. It may exceed the size limit or contain an unsupported saved record. No documents changed.'
            : 'Cannot read this archive. Choose a valid SwordNote JSON backup within 80 MiB. Nothing was imported.',
        error: true,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _filename() {
    final now = DateTime.now()
        .toUtc()
        .toIso8601String()
        .replaceAll(':', '')
        .replaceAll('-', '')
        .split('.')
        .first;
    return 'SwordNote-$now-UTC.swordnote.json';
  }

  Future<void> _confirm() async {
    final archive = _preview;
    final mode = _mode;
    if (_busy || _confirming || archive == null || mode == null) return;
    final owner = _owner;
    if (!_sameProfile(owner)) {
      setState(_clear);
      _status('Profile changed. Start again.', error: true);
      return;
    }
    _confirming = true;
    final approved = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(
          mode == _Mode.exporting
              ? 'Save private backup?'
              : 'Restore as separate copies?',
        ),
        content: Text(
          mode == _Mode.exporting
              ? 'This plain JSON file contains your saved handwriting, notes, study sources, PDF copies, reading positions and progress. It is not encrypted. Choose a location you trust.'
              : 'All records will be copied into the active profile with new identities. Existing notes will not be replaced. A signed-in account may sync copied base notes later.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(
              mode == _Mode.exporting ? 'Choose destination' : 'Restore copies',
            ),
          ),
        ],
      ),
    );
    _confirming = false;
    if (!mounted || approved != true) return;
    if (!_sameProfile(owner) || _preview != archive) {
      setState(_clear);
      _status('Profile changed. Start again.', error: true);
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      if (mode == _Mode.exporting) {
        final saved = await ref
            .read(archiveFilesProvider)
            .save(archive, _filename());
        if (!mounted) return;
        if (saved) {
          setState(_clear);
          _status('Backup saved to the selected destination.');
        } else {
          _status('Save canceled. No backup was reported saved.');
        }
      } else {
        await ref.read(archiveStoreProvider).restore(archive, owner);
        if (!mounted) return;
        ref.invalidate(savedNotesProvider);
        ref.invalidate(revisionOverviewProvider);
        ref.invalidate(studyProjectsProvider);
        setState(_clear);
        _status(
          'Independent copies restored. Original notebooks were not changed.',
        );
      }
    } catch (_) {
      _status(
        mode == _Mode.exporting
            ? 'Could not save the backup. Choose another destination or retry.'
            : 'Restore failed. No partial copy was committed. You can retry or choose a different archive.',
        error: true,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  static const _labels = <String, String>{
    'canvas_notes': 'Notebooks',
    'note_study_content': 'Typed study records',
    'note_formula_pins': 'Saved visualizations',
    'note_card_reviews': 'Review histories',
    'note_reading_sources': 'Reading sources',
    'note_source_annotations': 'Source annotations',
    'study_projects': 'Projects',
    'study_project_notes': 'Project memberships',
    'study_note_links': 'Notebook connections',
    'note_pdf_documents': 'Saved PDF copies',
  };

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authUserProvider);
    ref.listen(authUserProvider, (previous, next) {
      if (_preview != null &&
          (next.asData == null || next.asData!.value?.id != _owner)) {
        setState(_clear);
        _status('Profile changed. Start again.', error: true);
      }
    });
    final ready = auth.asData != null && !_busy;
    final files = ref.watch(archiveFilesProvider);
    final preview = _preview;
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        appBar: AppBar(title: const Text('Backup & restore')),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1120),
            child: ListView(
              controller: _scroll,
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  'Your study files',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Keep your notebooks portable. Backups stay on this device until you choose a file.',
                ),
                const SizedBox(height: 12),
                Card(
                  child: ListTile(
                    leading: const Icon(
                      Icons.offline_pin_outlined,
                      color: AppTheme.success,
                    ),
                    title: const Text('Saved on this device'),
                    subtitle: const Text(
                      'Works offline · No account or cloud service required',
                    ),
                  ),
                ),
                if (preview == null)
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final wide = constraints.maxWidth >= 720;
                      final cardWidth = wide
                          ? (constraints.maxWidth - 12) / 2
                          : constraints.maxWidth;
                      return Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: [
                          SizedBox(
                            key: const ValueKey('archive-export-card'),
                            width: cardWidth,
                            child: Card(
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Text(
                                      'Make a backup',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleLarge,
                                    ),
                                    const SizedBox(height: 8),
                                    const Text(
                                      'Export saved notes, ink, formulas, PDFs, reading positions, review history and project links.',
                                    ),
                                    const SizedBox(height: 12),
                                    FilledButton.icon(
                                      onPressed: ready && files.canSave
                                          ? () => _prepare(_Mode.exporting)
                                          : null,
                                      icon: const Icon(Icons.download_outlined),
                                      label: const Text('Prepare backup'),
                                    ),
                                    const Text('Portable JSON · up to 80 MiB'),
                                    if (!files.canSave)
                                      const Text(
                                        'Saving files is not available on this platform.',
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          SizedBox(
                            key: const ValueKey('archive-import-card'),
                            width: cardWidth,
                            child: Card(
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Text(
                                      'Restore a backup',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleLarge,
                                    ),
                                    const SizedBox(height: 8),
                                    const Text(
                                      'Preview first. Import makes independent copies and never overwrites notes.',
                                    ),
                                    const SizedBox(height: 12),
                                    OutlinedButton.icon(
                                      onPressed: ready
                                          ? () => _prepare(_Mode.importing)
                                          : null,
                                      icon: const Icon(Icons.upload_file),
                                      label: const Text('Choose backup file'),
                                    ),
                                    const Text(
                                      'Your original notebooks remain unchanged',
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                const SizedBox(height: 12),
                const Text(
                  'PDF originals are kept separately. Backup files contain private study content and are not encrypted.',
                ),
                if (auth.asData == null)
                  const Text('Waiting for local profile access…'),
                if (_busy)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: LinearProgressIndicator(
                      semanticsLabel: 'Archive operation in progress',
                    ),
                  ),
                if (_message != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        _message!,
                        style: TextStyle(
                          color: _error
                              ? Theme.of(context).colorScheme.error
                              : Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                    ),
                  ),
                if (preview != null)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            _mode == _Mode.exporting
                                ? 'Backup preview'
                                : 'Restore preview',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Profile: ${_owner == null ? 'Device guest' : 'Signed-in account'}',
                          ),
                          Text(
                            'Archive schema ${StudyArchive.version} · ${(preview.byteLength / 1024).toStringAsFixed(1)} KiB',
                          ),
                          const SizedBox(height: 12),
                          for (final entry in _labels.entries)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(child: Text(entry.value)),
                                  const SizedBox(width: 12),
                                  Text('${preview.counts[entry.key] ?? 0}'),
                                ],
                              ),
                            ),
                          const SizedBox(height: 12),
                          FilledButton(
                            onPressed: ready ? _confirm : null,
                            child: Text(
                              _mode == _Mode.exporting
                                  ? 'Save backup'
                                  : 'Restore as copies',
                            ),
                          ),
                          TextButton(
                            onPressed: ready ? () => setState(_clear) : null,
                            child: const Text('Discard preview'),
                          ),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
