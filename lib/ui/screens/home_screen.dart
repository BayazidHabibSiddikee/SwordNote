import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:swordnote/core/theme/theme.dart';
import 'package:swordnote/features/canvas/domain/note_library.dart';
import 'package:swordnote/features/canvas/models/canvas_note.dart';
import 'package:swordnote/features/canvas/presentation/canvas_screen.dart';
import 'package:swordnote/providers/canvas_providers.dart';
import 'package:swordnote/providers/model_providers.dart';
import 'package:swordnote/providers/revision_providers.dart';
import 'package:swordnote/features/study/presentation/revision_planner_screen.dart';
import 'package:swordnote/features/study/presentation/study_search_screen.dart';
import 'package:swordnote/features/projects/presentation/study_projects_screen.dart';

/// Home reads the actual local note repository. No demo notes are seeded.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});
  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen>
    with WidgetsBindingObserver {
  bool _modelReady = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkModel();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (mounted && state == AppLifecycleState.resumed) {
      ref.invalidate(revisionOverviewProvider);
    }
  }

  Future<void> _checkModel() async {
    try {
      final ready = await ref.read(modelServiceProvider).isModelReady();
      if (mounted) setState(() => _modelReady = ready);
    } catch (_) {
      if (mounted) setState(() => _modelReady = false);
    }
  }

  Future<void> _open(CanvasNote note) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => CanvasScreen(noteId: note.id)),
    );
    if (mounted) ref.invalidate(savedNotesProvider);
  }

  Future<void> _route(String route) async {
    await Navigator.of(context).pushNamed(route);
    if (mounted) {
      ref.invalidate(savedNotesProvider);
      _checkModel();
    }
  }

  @override
  Widget build(BuildContext context) {
    final notes = ref.watch(savedNotesProvider);
    final review = ref.watch(revisionOverviewProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('SwordNote'),
        actions: [
          IconButton(
            tooltip: 'Search study material',
            icon: const Icon(Icons.search),
            onPressed: () async {
              await Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const StudySearchScreen(),
                ),
              );
              if (mounted) ref.invalidate(savedNotesProvider);
            },
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Chip(
              label: Text(_modelReady ? 'Offline ink ready' : 'Local notes'),
              avatar: Icon(
                _modelReady
                    ? Icons.check_circle_outline
                    : Icons.sd_storage_outlined,
                size: 16,
                color: AppTheme.success,
              ),
            ),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Study workspace',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 12),
                notes.when(
                  skipLoadingOnRefresh: false,
                  skipLoadingOnReload: false,
                  loading: () => const Card(
                    child: Padding(
                      padding: EdgeInsets.all(20),
                      child: LinearProgressIndicator(),
                    ),
                  ),
                  error: (_, _) => Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text('Could not load your local notes.'),
                          TextButton(
                            onPressed: () => ref.invalidate(savedNotesProvider),
                            child: const Text('Retry'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  data: (items) {
                    final latest = sortedNotes(items).firstOrNull;
                    if (latest == null)
                      return Card(
                        child: Padding(
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Your first notebook',
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                              const SizedBox(height: 6),
                              const Text(
                                'Start a note without signing in. It will be saved on this device.',
                              ),
                            ],
                          ),
                        ),
                      );
                    return Card(
                      color: const Color(0xFF132C44),
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'CONTINUE NOTE',
                              style: TextStyle(
                                color: AppTheme.accentText,
                                fontSize: 11,
                                letterSpacing: 1.2,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              latest.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '${noteSubjectLabels(latest).join(' · ')} · Saved locally',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: AppTheme.muted),
                            ),
                            const SizedBox(height: 8),
                            TextButton(
                              onPressed: () => _open(latest),
                              child: const Text('Open notebook'),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 12),
                LayoutBuilder(
                  builder: (context, c) {
                    final a = FilledButton.icon(
                      onPressed: () => _route('/canvas'),
                      icon: const Icon(Icons.add),
                      label: const Text('New Note'),
                    );
                    final b = OutlinedButton.icon(
                      onPressed: () => _route('/visualize'),
                      icon: const Icon(Icons.auto_graph),
                      label: const Text('Text to visualize'),
                    );
                    return c.maxWidth < 600
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [a, const SizedBox(height: 8), b],
                          )
                        : Row(
                            children: [
                              Expanded(child: a),
                              const SizedBox(width: 10),
                              Expanded(child: b),
                            ],
                          );
                  },
                ),
                const SizedBox(height: 10),
                Card(
                  child: ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: AppTheme.elevated,
                      foregroundColor: AppTheme.accentText,
                      child: Icon(Icons.school_outlined),
                    ),
                    title: const Text('Practice examples'),
                    subtitle: const Text(
                      'School to undergraduate · hints and worked solutions',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _route('/examples'),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Recent notes',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                    TextButton(
                      onPressed: () => _route('/notes'),
                      child: const Text('Saved Notes'),
                    ),
                  ],
                ),
                notes.maybeWhen(
                  data: (items) => items.isEmpty
                      ? const Padding(
                          padding: EdgeInsets.only(bottom: 12),
                          child: Text(
                            'Your saved notes will appear here.',
                            style: TextStyle(color: AppTheme.muted),
                          ),
                        )
                      : Column(
                          children: [
                            for (final note in sortedNotes(items).take(3))
                              Card(
                                child: ListTile(
                                  leading: CircleAvatar(
                                    backgroundColor: AppTheme.elevated,
                                    foregroundColor: AppTheme.accentText,
                                    child: const Icon(
                                      Icons.description_outlined,
                                    ),
                                  ),
                                  title: Text(
                                    note.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  subtitle: Text(
                                    '${noteSubjectLabels(note).join(' · ')} · Saved locally',
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  trailing: const Icon(Icons.chevron_right),
                                  onTap: () => _open(note),
                                ),
                              ),
                          ],
                        ),
                  orElse: () => const SizedBox.shrink(),
                ),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.psychology_outlined),
                    title: const Text('Revision planner'),
                    subtitle: review.when(
                      loading: () =>
                          const Text('Checking your local study cards…'),
                      error: (_, __) => const Text(
                        'Review schedule unavailable. Open to retry.',
                      ),
                      data: (data) => Text(
                        data.items.isEmpty
                            ? 'No study cards yet'
                            : '${data.due.length} due now · ${data.upcoming.length} scheduled later',
                      ),
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () async {
                      await Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const RevisionPlannerScreen(),
                        ),
                      );
                      if (mounted) ref.invalidate(revisionOverviewProvider);
                    },
                  ),
                ),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.folder_open),
                    title: const Text('Study projects'),
                    subtitle: const Text('Group notebooks across subjects'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () async {
                      await Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const StudyProjectsScreen(),
                        ),
                      );
                      if (mounted) ref.invalidate(savedNotesProvider);
                    },
                  ),
                ),
                const SizedBox(height: 20),
                Card(
                  child: ExpansionTile(
                    key: const ValueKey('home-more-study-tools'),
                    title: const Text('More study tools'),
                    subtitle: const Text('Math, science and sketches'),
                    children: [
                      for (final action in [
                        (
                          icon: Icons.calculate_outlined,
                          title: 'Math Solver',
                          subtitle: 'Explore equations',
                          route: '/canvas',
                        ),
                        (
                          icon: Icons.science_outlined,
                          title: 'Chemistry',
                          subtitle: 'Recognize molecule names',
                          route: '/canvas',
                        ),
                        (
                          icon: Icons.biotech_outlined,
                          title: 'Science Lab',
                          subtitle: 'Interactive physics and chemistry',
                          route: '/science-lab',
                        ),
                        (
                          icon: Icons.architecture,
                          title: 'CAD Sketch',
                          subtitle: 'Sketch workbench',
                          route: '/cad',
                        ),
                      ])
                        ListTile(
                          leading: Icon(
                            action.icon,
                            color: AppTheme.accentText,
                          ),
                          title: Text(action.title),
                          subtitle: Text(action.subtitle),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => _route(action.route),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                TextButton(
                  onPressed: () => _route('/settings'),
                  child: const Text('Handwriting setup and settings'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
