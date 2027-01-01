import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:swordnote/features/auth/providers/auth_providers.dart';
import 'package:swordnote/features/canvas/presentation/canvas_screen.dart';
import 'package:swordnote/features/canvas/domain/note_library.dart';
import 'package:swordnote/providers/canvas_providers.dart';
import 'package:swordnote/providers/project_providers.dart';
import '../domain/study_projects.dart';
import 'note_picker.dart';

Future<String?> _projectName(BuildContext context, {String? initial}) =>
    showDialog<String>(
      context: context,
      builder: (_) => _ProjectNameDialog(initial: initial),
    );

class _ProjectNameDialog extends StatefulWidget {
  const _ProjectNameDialog({this.initial});
  final String? initial;
  @override
  State<_ProjectNameDialog> createState() => _ProjectNameDialogState();
}

class _ProjectNameDialogState extends State<_ProjectNameDialog> {
  late final _title = TextEditingController(text: widget.initial);
  final _form = GlobalKey<FormState>();
  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      widget.initial == null ? 'New study project' : 'Rename project',
    ),
    content: Form(
      key: _form,
      child: TextFormField(
        key: const ValueKey('study-project-title'),
        controller: _title,
        maxLength: 80,
        decoration: const InputDecoration(labelText: 'Project name'),
        validator: (v) {
          try {
            StudyProject.validateTitle(v ?? '');
            return null;
          } on FormatException catch (e) {
            return e.message;
          }
        },
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () {
          if (_form.currentState!.validate())
            Navigator.pop(context, StudyProject.validateTitle(_title.text));
        },
        child: const Text('Save project'),
      ),
    ],
  );
}

String? _owner(WidgetRef ref) => ref.read(authUserProvider).asData?.value?.id;
enum _ProjectDetailAction { rename, delete }

void _failure(BuildContext context) {
  if (context.mounted)
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Could not update this project. Your notebooks are unchanged. Retry.',
        ),
      ),
    );
}

class StudyProjectsScreen extends ConsumerStatefulWidget {
  const StudyProjectsScreen({super.key});
  @override
  ConsumerState<StudyProjectsScreen> createState() =>
      _StudyProjectsScreenState();
}

class _StudyProjectsScreenState extends ConsumerState<StudyProjectsScreen> {
  bool _busy = false;
  Future<void> _create() async {
    final title = await _projectName(context);
    if (!mounted || title == null) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(canvasRepositoryProvider)
          .createStudyProject(_owner(ref), title);
      if (mounted) ref.invalidate(studyProjectsProvider);
    } catch (_) {
      if (mounted) _failure(context);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final projects = ref.watch(studyProjectsProvider);
    final phoneLayout = MediaQuery.sizeOf(context).shortestSide < 600;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Study projects'),
        actions: [
          if (phoneLayout)
            IconButton(
              tooltip: 'New project',
              onPressed: _busy ? null : _create,
              icon: const Icon(Icons.create_new_folder_outlined),
            ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              padding: EdgeInsets.symmetric(
                horizontal: phoneLayout ? 14 : 16,
                vertical: phoneLayout ? 8 : 16,
              ),
              children: [
                if (!phoneLayout) ...[
                  Text(
                    'Connect ideas across subjects',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Group existing notebooks for a project. Projects stay on this device in the current guest or account profile.',
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: _busy ? null : _create,
                    icon: const Icon(Icons.add),
                    label: const Text('New project'),
                  ),
                ] else
                  Padding(
                    padding: const EdgeInsets.fromLTRB(2, 4, 2, 12),
                    child: Text(
                      'Collect related notebooks in this device profile.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                if (_busy) const LinearProgressIndicator(),
                projects.when(
                  loading: () => const LinearProgressIndicator(),
                  error: (_, __) => TextButton(
                    onPressed: () => ref.invalidate(studyProjectsProvider),
                    child: const Text('Could not load projects. Retry'),
                  ),
                  data: (items) => Column(
                    children: [
                      if (items.isEmpty)
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Row(
                              children: [
                                const Icon(Icons.folder_open_outlined),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    phoneLayout
                                        ? 'No projects yet. Choose New project to collect related notebooks.'
                                        : 'No projects yet. Create one to collect related notes.',
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      for (final project in items)
                        Card(
                          child: ListTile(
                            leading: const Icon(Icons.folder_open),
                            title: Text(
                              project.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Text(
                              '${project.noteIds.length} notebooks',
                            ),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => StudyProjectDetailScreen(
                                  projectId: project.id,
                                ),
                              ),
                            ),
                          ),
                        ),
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

class StudyProjectDetailScreen extends ConsumerStatefulWidget {
  const StudyProjectDetailScreen({super.key, required this.projectId});
  final String projectId;
  @override
  ConsumerState<StudyProjectDetailScreen> createState() =>
      _StudyProjectDetailScreenState();
}

class _StudyProjectDetailScreenState
    extends ConsumerState<StudyProjectDetailScreen> {
  bool _busy = false;
  Future<void> _apply(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      if (mounted) ref.invalidate(studyProjectsProvider);
    } catch (_) {
      if (mounted) _failure(context);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _add(StudyProject project) async {
    try {
      final notes = await ref.read(savedNotesProvider.future);
      if (!mounted) return;
      final note = await pickStudyNote(
        context,
        notes.where((n) => !project.noteIds.contains(n.id)).toList(),
      );
      if (!mounted || note == null) return;
      await _apply(
        () => ref
            .read(canvasRepositoryProvider)
            .addStudyProjectNote(project.id, _owner(ref), note.id),
      );
    } catch (_) {
      if (mounted) _failure(context);
    }
  }

  Future<void> _rename(StudyProject project) async {
    final title = await _projectName(context, initial: project.title);
    if (!mounted || title == null) return;
    await _apply(
      () => ref
          .read(canvasRepositoryProvider)
          .renameStudyProject(project.id, _owner(ref), title),
    );
  }

  Future<void> _delete(StudyProject project) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this project?'),
        content: const Text(
          'All original notebooks and study data stay saved. Only the collection is removed.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete project'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true || _busy) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(canvasRepositoryProvider)
          .deleteStudyProject(project.id, _owner(ref));
      if (mounted) {
        ref.invalidate(studyProjectsProvider);
        Navigator.pop(context);
      }
    } catch (_) {
      if (mounted) _failure(context);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final projects = ref.watch(studyProjectsProvider);
    final notes = ref.watch(savedNotesProvider);
    final phoneLayout = MediaQuery.sizeOf(context).shortestSide < 600;
    return Scaffold(
      appBar: AppBar(title: const Text('Project notebooks')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: projects.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, __) => Center(
                child: TextButton(
                  onPressed: () => ref.invalidate(studyProjectsProvider),
                  child: const Text('Could not load project. Retry'),
                ),
              ),
              data: (items) {
                final project = items
                    .where((p) => p.id == widget.projectId)
                    .firstOrNull;
                if (project == null)
                  return const Center(
                    child: Text('Project unavailable in this profile.'),
                  );
                return ListView(
                  padding: EdgeInsets.all(phoneLayout ? 14 : 16),
                  children: [
                    Text(
                      project.title,
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 8),
                    if (phoneLayout)
                      Row(
                        children: [
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: _busy ? null : () => _add(project),
                              icon: const Icon(Icons.add),
                              label: const Text('Add notebook'),
                            ),
                          ),
                          PopupMenuButton<_ProjectDetailAction>(
                            tooltip: 'Project options',
                            enabled: !_busy,
                            onSelected: (action) {
                              switch (action) {
                                case _ProjectDetailAction.rename:
                                  _rename(project);
                                  break;
                                case _ProjectDetailAction.delete:
                                  _delete(project);
                                  break;
                              }
                            },
                            itemBuilder: (context) => [
                              const PopupMenuItem(
                                value: _ProjectDetailAction.rename,
                                child: Row(
                                  children: [
                                    Icon(Icons.drive_file_rename_outline),
                                    SizedBox(width: 12),
                                    Text('Rename project'),
                                  ],
                                ),
                              ),
                              const PopupMenuItem(
                                value: _ProjectDetailAction.delete,
                                child: Row(
                                  children: [
                                    Icon(Icons.delete_outline),
                                    SizedBox(width: 12),
                                    Text('Delete project'),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ],
                      )
                    else
                      Wrap(
                        spacing: 12,
                        runSpacing: 8,
                        children: [
                          FilledButton.icon(
                            onPressed: _busy ? null : () => _add(project),
                            icon: const Icon(Icons.add),
                            label: const Text('Add notebook'),
                          ),
                          OutlinedButton(
                            onPressed: _busy ? null : () => _rename(project),
                            child: const Text('Rename'),
                          ),
                          TextButton(
                            onPressed: _busy ? null : () => _delete(project),
                            child: const Text('Delete project'),
                          ),
                        ],
                      ),
                    if (_busy) const LinearProgressIndicator(),
                    const SizedBox(height: 12),
                    notes.when(
                      loading: () => const LinearProgressIndicator(),
                      error: (_, __) => TextButton(
                        onPressed: () => ref.invalidate(savedNotesProvider),
                        child: const Text('Could not load notebooks. Retry'),
                      ),
                      data: (all) {
                        final members = all
                            .where((n) => project.noteIds.contains(n.id))
                            .toList();
                        return Column(
                          children: [
                            if (members.isEmpty)
                              const Padding(
                                padding: EdgeInsets.all(16),
                                child: Text(
                                  'No visible notebooks in this project yet.',
                                ),
                              ),
                            for (final n in members)
                              Card(
                                child: ListTile(
                                  title: Text(
                                    n.title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  subtitle: Text(
                                    noteSubjectLabels(n).join(' · '),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  onTap: () async {
                                    await Navigator.of(context).push(
                                      MaterialPageRoute<void>(
                                        builder: (_) =>
                                            CanvasScreen(noteId: n.id),
                                      ),
                                    );
                                    if (mounted) {
                                      ref.invalidate(savedNotesProvider);
                                      ref.invalidate(studyProjectsProvider);
                                    }
                                  },
                                  trailing: IconButton(
                                    tooltip: 'Remove notebook from project',
                                    onPressed: _busy
                                        ? null
                                        : () => _apply(
                                            () => ref
                                                .read(canvasRepositoryProvider)
                                                .removeStudyProjectNote(
                                                  project.id,
                                                  _owner(ref),
                                                  n.id,
                                                ),
                                          ),
                                    icon: const Icon(Icons.link_off),
                                  ),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
