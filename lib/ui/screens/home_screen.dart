import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:swordnote/core/theme/theme.dart';
import 'package:swordnote/features/canvas/domain/note_library.dart';
import 'package:swordnote/features/canvas/models/canvas_note.dart';
import 'package:swordnote/features/canvas/presentation/canvas_screen.dart';
import 'package:swordnote/providers/canvas_providers.dart';
import 'package:swordnote/providers/model_providers.dart';
import 'package:swordnote/providers/revision_providers.dart';
import 'package:swordnote/features/study/domain/revision_planner.dart';
import 'package:swordnote/features/study/presentation/revision_planner_screen.dart';
import 'package:swordnote/features/study/presentation/study_search_screen.dart';
import 'package:swordnote/features/projects/presentation/study_projects_screen.dart';

/// Home reads the actual local note repository. No demo notes are seeded.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key, this.onVisualize});
  final VoidCallback? onVisualize;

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
    final items = notes.asData?.value;
    final recent = items?.skip(1).take(3) ?? const <CanvasNote>[];
    final overview = review.asData?.value;
    final quickLimit = RevisionOverview.sessionSizes.first;
    final quickCount = overview?.due.take(quickLimit).length ?? 0;
    final phoneLayout = MediaQuery.sizeOf(context).shortestSide < 600;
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
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: SingleChildScrollView(
            padding: EdgeInsets.symmetric(
              horizontal: 16,
              vertical: phoneLayout ? 10 : 16,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  phoneLayout ? 'Study desk' : 'Your study desk',
                  style: phoneLayout
                      ? Theme.of(context).textTheme.titleLarge
                      : Theme.of(context).textTheme.headlineSmall,
                ),
                SizedBox(height: phoneLayout ? 6 : 8),
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: phoneLayout ? 10 : 12,
                    vertical: phoneLayout ? 7 : 10,
                  ),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppTheme.border),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        _modelReady
                            ? Icons.check_circle_outline
                            : Icons.phone_android_outlined,
                        size: phoneLayout ? 18 : 20,
                        color: _modelReady
                            ? AppTheme.success
                            : AppTheme.accentText,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _modelReady
                              ? 'Handwriting model ready offline'
                              : 'Notes save on this device',
                          style: phoneLayout
                              ? Theme.of(context).textTheme.bodySmall
                              : Theme.of(context).textTheme.bodyMedium,
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: phoneLayout ? 10 : 14),
                if (phoneLayout)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      FilledButton.icon(
                        key: const ValueKey('home-new-note'),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 52),
                          alignment: Alignment.centerLeft,
                          padding: const EdgeInsets.symmetric(horizontal: 18),
                        ),
                        onPressed: () => _route('/canvas'),
                        icon: const Icon(Icons.add),
                        label: const Text('New note'),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: _HomeActionTile(
                              title: 'Math Solver',
                              icon: Icons.functions,
                              color: AppTheme.mathColor,
                              onTap: () => _route('/solve'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _HomeActionTile(
                              title: 'Chemistry',
                              icon: Icons.science_outlined,
                              color: AppTheme.chemColor,
                              onTap: () => _route('/chemistry'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  )
                else
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () => _route('/canvas'),
                          icon: const Icon(Icons.add),
                          label: const Text('New Note'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: widget.onVisualize ??
                              () => _route('/visualize'),
                          icon: const Icon(Icons.auto_graph),
                          label: const Text('Text to visualize'),
                        ),
                      ),
                    ],
                  ),
                SizedBox(height: phoneLayout ? 8 : 12),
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
                    final latest = items.firstOrNull;
                    if (latest == null) {
                      return Card(
                        child: Padding(
                          padding: EdgeInsets.all(phoneLayout ? 14 : 18),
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
                    }
                    if (phoneLayout) {
                      return Card(
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 2,
                          ),
                          leading: const CircleAvatar(
                            radius: 18,
                            backgroundColor: AppTheme.elevated,
                            foregroundColor: AppTheme.accentText,
                            child: Icon(Icons.edit_note, size: 20),
                          ),
                          title: Text(
                            latest.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            'Continue · ${noteSubjectLabels(latest).join(' · ')}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => _open(latest),
                        ),
                      );
                    }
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
                SizedBox(height: phoneLayout ? 8 : 12),
                if (!phoneLayout)
                  Row(
                    children: [
                      Expanded(
                        child: _SubjectTile(
                          title: 'Math Solver',
                          icon: Icons.functions,
                          color: AppTheme.mathColor,
                          onTap: () => _route('/solve'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _SubjectTile(
                          title: 'Chemistry',
                          icon: Icons.science_outlined,
                          color: AppTheme.chemColor,
                          onTap: () => _route('/chemistry'),
                        ),
                      ),
                    ],
                  ),
                const SizedBox(height: 12),
                Card(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ListTile(
                        dense: phoneLayout,
                        visualDensity: phoneLayout
                            ? VisualDensity.compact
                            : VisualDensity.standard,
                        leading: const Icon(Icons.psychology_outlined),
                        title: const Text('Revision planner'),
                        subtitle: review.when(
                          skipLoadingOnRefresh: false,
                          skipLoadingOnReload: false,
                          loading: () =>
                              const Text('Checking your local study cards…'),
                          error: (_, _) => const Text(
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
                      if (overview != null && quickCount > 0)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                          child: FilledButton.tonalIcon(
                            style: phoneLayout
                                ? FilledButton.styleFrom(
                                    minimumSize: const Size(0, 40),
                                  )
                                : null,
                            onPressed: () => startDueReview(
                              context,
                              ref,
                              overview,
                              limit: quickLimit,
                              returnLabel: 'Back to Home',
                            ),
                            icon: const Icon(Icons.style_outlined),
                            label: Text(
                              quickCount == 1
                                  ? 'Review 1 card'
                                  : 'Review $quickCount cards',
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                if (recent.isNotEmpty) ...[
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Recent notes',
                          style: phoneLayout
                              ? Theme.of(context).textTheme.titleMedium
                              : Theme.of(context).textTheme.titleLarge,
                        ),
                      ),
                      TextButton(
                        onPressed: () => _route('/notes'),
                        child: const Text('Saved Notes'),
                      ),
                    ],
                  ),
                  for (final note in recent)
                    Card(
                      child: ListTile(
                        dense: phoneLayout,
                        visualDensity: phoneLayout
                            ? VisualDensity.compact
                            : VisualDensity.standard,
                        leading: const CircleAvatar(
                          backgroundColor: AppTheme.elevated,
                          foregroundColor: AppTheme.accentText,
                          child: Icon(Icons.description_outlined),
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
                Card(
                  child: ListTile(
                    dense: phoneLayout,
                    visualDensity: phoneLayout
                        ? VisualDensity.compact
                        : VisualDensity.standard,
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
                SizedBox(height: phoneLayout ? 12 : 20),
                Card(
                  child: ExpansionTile(
                    dense: phoneLayout,
                    visualDensity: phoneLayout
                        ? VisualDensity.compact
                        : VisualDensity.standard,
                    key: const ValueKey('home-more-study-tools'),
                    title: const Text('More study tools'),
                    subtitle: const Text('Science Lab and CAD sketches'),
                    children: [
                      for (final action in [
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
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HomeActionTile extends StatelessWidget {
  const _HomeActionTile({
    required this.title,
    required this.icon,
    required this.color,
    required this.onTap,
    this.prominent = false,
  });

  final String title;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  final bool prominent;

  @override
  Widget build(BuildContext context) {
    final background = prominent
        ? Color.alphaBlend(
            color.withValues(alpha: .18),
            AppTheme.surfaceVariant,
          )
        : Color.alphaBlend(
            color.withValues(alpha: .08),
            AppTheme.surfaceVariant,
          );
    return Material(
      color: background,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: color.withValues(alpha: prominent ? .55 : .3)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: color, size: 19),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelLarge,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SubjectTile extends StatelessWidget {
  const _SubjectTile({
    required this.title,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final String title;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Color.alphaBlend(
      color.withValues(alpha: .10),
      AppTheme.surfaceVariant,
    ),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: BorderSide(color: color.withValues(alpha: .32)),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
