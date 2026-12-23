import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:swordnote/features/auth/providers/auth_providers.dart';
import 'package:swordnote/providers/canvas_providers.dart';
import 'package:swordnote/providers/project_providers.dart';
import '../domain/study_projects.dart';
import 'note_picker.dart';

class ConnectedNotesScreen extends ConsumerStatefulWidget {
  const ConnectedNotesScreen({
    super.key,
    required this.noteId,
    required this.noteTitle,
    required this.onOpen,
  });
  final String noteId, noteTitle;
  final Future<void> Function(String) onOpen;
  @override
  ConsumerState<ConnectedNotesScreen> createState() =>
      _ConnectedNotesScreenState();
}

class _ConnectedNotesScreenState extends ConsumerState<ConnectedNotesScreen> {
  bool _busy = false;
  String? get _owner => ref.read(authUserProvider).asData?.value?.id;

  Future<void> _add() async {
    try {
      final notes = await ref.read(savedNotesProvider.future);
      if (!mounted) return;
      final target = await pickStudyNote(
        context,
        notes.where((n) => n.id != widget.noteId).toList(),
      );
      if (!mounted || target == null) return;
      final relation = await showDialog<StudyRelation>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('How are these notes connected?'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('${widget.noteTitle} → ${target.title}'),
                for (final r in StudyRelation.values)
                  ListTile(
                    title: Text(r.outgoing),
                    onTap: () => Navigator.pop(context, r),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
          ],
        ),
      );
      if (!mounted || relation == null) return;
      await _apply(
        () => ref
            .read(canvasRepositoryProvider)
            .addStudyConnection(widget.noteId, target.id, _owner, relation),
      );
    } catch (_) {
      if (mounted) _error();
    }
  }

  void _error() => ScaffoldMessenger.of(context).showSnackBar(
    const SnackBar(
      content: Text(
        'Could not update this connection. Your notes are unchanged.',
      ),
    ),
  );
  Future<void> _apply(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      if (mounted) ref.invalidate(studyConnectionsProvider);
    } catch (_) {
      if (mounted) _error();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _remove(StudyConnection link) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove this connection?'),
        content: const Text('Both notebooks remain unchanged.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (!mounted || yes != true) return;
    await _apply(
      () => ref
          .read(canvasRepositoryProvider)
          .removeStudyConnection(widget.noteId, link.id, _owner),
    );
  }

  @override
  Widget build(BuildContext context) {
    final links = ref.watch(studyConnectionsProvider(widget.noteId));
    return Scaffold(
      appBar: AppBar(title: const Text('Connected notes')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  widget.noteTitle,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Connect this note to other subjects yourself. No automatically guessed links.',
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _busy ? null : _add,
                  icon: const Icon(Icons.link),
                  label: const Text('Connect a notebook'),
                ),
                if (_busy) const LinearProgressIndicator(),
                links.when(
                  loading: () => const LinearProgressIndicator(),
                  error: (_, __) => TextButton(
                    onPressed: () =>
                        ref.invalidate(studyConnectionsProvider(widget.noteId)),
                    child: const Text('Could not load connections. Retry'),
                  ),
                  data: (items) => Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (items.isEmpty)
                        const Padding(
                          padding: EdgeInsets.all(16),
                          child: Text(
                            'No connections yet. Link a related notebook to see it here.',
                          ),
                        ),
                      for (final direction in [true, false])
                        if (items.any(
                          (item) => item.outgoing == direction,
                        )) ...[
                          const SizedBox(height: 16),
                          Text(
                            direction ? 'Outgoing links' : 'Backlinks',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          for (final link in items.where(
                            (item) => item.outgoing == direction,
                          ))
                            Card(
                              child: ListTile(
                                title: Text(
                                  link.otherTitle,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                subtitle: Text(link.label),
                                onTap: () async {
                                  try {
                                    await widget.onOpen(link.otherNoteId);
                                    if (mounted)
                                      ref.invalidate(studyConnectionsProvider);
                                  } catch (_) {
                                    if (mounted) _error();
                                  }
                                },
                                trailing: IconButton(
                                  tooltip: 'Remove connection',
                                  onPressed: _busy ? null : () => _remove(link),
                                  icon: const Icon(Icons.link_off),
                                ),
                              ),
                            ),
                        ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
