import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:swordnote/features/auth/providers/auth_providers.dart';
import 'package:swordnote/providers/canvas_providers.dart';
import 'package:swordnote/providers/revision_providers.dart';

import '../domain/revision_planner.dart';
import 'study_cards_screen.dart';

/// Start the same profile-scoped review from Home or the planner.
Future<void> startDueReview(
  BuildContext context,
  WidgetRef ref,
  RevisionOverview overview, {
  required int limit,
  required String returnLabel,
}) async {
  final auth = ref.read(authUserProvider).asData;
  if (auth == null ||
      auth.value?.id != overview.owner ||
      ModalRoute.of(context)?.isCurrent == false) {
    return;
  }
  final entries = overview.focusedDue(limit);
  if (entries.isEmpty) return;
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => _ScopedReviewSession(
        entries: entries,
        owner: overview.owner,
        returnLabel: returnLabel,
      ),
    ),
  );
  if (context.mounted) ref.invalidate(revisionOverviewProvider);
}

class RevisionPlannerScreen extends ConsumerStatefulWidget {
  const RevisionPlannerScreen({super.key});

  @override
  ConsumerState<RevisionPlannerScreen> createState() =>
      _RevisionPlannerScreenState();
}

class _RevisionPlannerScreenState extends ConsumerState<RevisionPlannerScreen> {
  String _scope = RevisionScope.all.key;
  int _limit = 10;
  bool _starting = false;

  Future<void> _start(RevisionOverview overview) async {
    if (_starting) return;
    setState(() => _starting = true);
    try {
      await startDueReview(
        context,
        ref,
        overview,
        limit: _limit,
        returnLabel: 'Back to planner',
      );
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authUserProvider).asData;
    ref.listen(authUserProvider, (previous, next) {
      if (previous?.asData?.value?.id != next.asData?.value?.id ||
          next.asData == null) {
        if (mounted) setState(() => _scope = RevisionScope.all.key);
      }
    });
    final overview = ref.watch(revisionOverviewProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Revision planner'),
        actions: [
          IconButton(
            tooltip: 'Refresh review schedule',
            onPressed: () => ref.invalidate(revisionOverviewProvider),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: overview.when(
              skipLoadingOnRefresh: false,
              skipLoadingOnReload: false,
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, __) => Center(
                child: TextButton(
                  onPressed: () => ref.invalidate(revisionOverviewProvider),
                  child: const Text(
                    'Could not load local review schedule. Retry',
                  ),
                ),
              ),
              data: (all) {
                if (auth == null || auth.value?.id != all.owner) {
                  return const Center(
                    child: Text(
                      'Profile is changing. Loading review schedule…',
                    ),
                  );
                }
                final choices = all.scopes;
                if (!choices.any((s) => s.key == _scope)) {
                  choices.add(
                    RevisionScope(
                      _scope,
                      'Previously selected subject (no cards)',
                    ),
                  );
                }
                final scope = _scope;
                final data = all.forScope(scope);
                final planned = data.focusedDue(_limit).length;
                final remaining = data.due.length - planned;
                return ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Text(
                      '${data.due.length} due now',
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    Text(
                      '${data.upcoming.length} scheduled later · ${data.items.length} current study items',
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Review times follow your actual ratings. New and missed cards are due now; recalled cards advance through 1, 3, 7, 14 and 30 days. Extra early recall does not advance the schedule. All data stays on this device.',
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Focus by subject',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    DropdownButton<String>(
                      key: const ValueKey('revision-subject'),
                      isExpanded: true,
                      value: scope,
                      items: [
                        for (final choice in choices)
                          DropdownMenuItem(
                            value: choice.key,
                            child: Text(
                              choice.label,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: _starting
                          ? null
                          : (value) {
                              if (value != null) setState(() => _scope = value);
                            },
                    ),
                    Text(
                      'Session size',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final limit in RevisionOverview.sessionSizes)
                          ChoiceChip(
                            key: ValueKey('revision-size-$limit'),
                            label: Text('$limit cards'),
                            selected: _limit == limit,
                            onSelected: _starting
                                ? null
                                : (_) => setState(() => _limit = limit),
                          ),
                      ],
                    ),
                    Text(
                      '$planned ${planned == 1 ? 'card' : 'cards'} in this session · $remaining other due ${remaining == 1 ? 'card' : 'cards'}.',
                    ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: data.due.isEmpty || _starting
                          ? null
                          : () => _start(data),
                      icon: const Icon(Icons.psychology_outlined),
                      label: const Text('Start due review'),
                    ),
                    if (data.unavailable > 0)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Text(
                          '${data.unavailable} reviews unavailable; existing history was not reset.',
                        ),
                      ),
                    if (data.items.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(16),
                        child: Text(
                          'No study cards in this selection. Create cards in a notebook or choose another subject.',
                        ),
                      ),
                    if (data.due.isNotEmpty) ...[
                      const SizedBox(height: 20),
                      Text(
                        'Due now',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      for (final item in data.due)
                        _ReviewTile(item: item, due: true),
                    ],
                    if (data.upcoming.isNotEmpty) ...[
                      const SizedBox(height: 20),
                      Text(
                        'Scheduled later',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      for (final item in data.upcoming)
                        _ReviewTile(item: item, due: false),
                    ],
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

/// The captured account cannot be changed mid-round. The deck is never
/// displayed again after a profile switch, even if the user signs back in.
class _ScopedReviewSession extends ConsumerStatefulWidget {
  const _ScopedReviewSession({
    required this.entries,
    required this.owner,
    required this.returnLabel,
  });
  final List<ReviewCard> entries;
  final String returnLabel;
  final String? owner;
  @override
  ConsumerState<_ScopedReviewSession> createState() =>
      _ScopedReviewSessionState();
}

class _ScopedReviewSessionState extends ConsumerState<_ScopedReviewSession> {
  bool _invalidated = false;

  bool get _sameOwner {
    final auth = ref.read(authUserProvider).asData;
    return !_invalidated && auth != null && auth.value?.id == widget.owner;
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authUserProvider).asData;
    ref.listen(authUserProvider, (_, next) {
      if (next.asData == null || next.asData!.value?.id != widget.owner) {
        if (mounted) setState(() => _invalidated = true);
      }
    });
    if (_invalidated || auth == null || auth.value?.id != widget.owner) {
      return Scaffold(
        appBar: AppBar(title: const Text('Recall practice')),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Profile changed. Return to the revision planner to start a new session.',
            ),
          ),
        ),
      );
    }
    return StudyReviewScreen(
      entries: widget.entries,
      returnLabel: widget.returnLabel,
      onRate: (entry, rating) async {
        if (!_sameOwner) throw StateError('Review profile changed.');
        await ref
            .read(canvasRepositoryProvider)
            .recordCardReview(
              entry.noteId,
              widget.owner,
              entry.card,
              rating,
              ref.read(reviewClockProvider)(),
            );
        if (mounted) ref.invalidate(revisionOverviewProvider);
      },
    );
  }
}

class _ReviewTile extends StatelessWidget {
  const _ReviewTile({required this.item, required this.due});
  final RevisionItem item;
  final bool due;
  @override
  Widget build(BuildContext context) {
    final progress = item.progress!;
    final last = progress.last;
    final next = progress.dueAt?.toLocal();
    final local = MaterialLocalizations.of(context);
    final date = next == null
        ? 'New card'
        : '${local.formatMediumDate(next)} ${local.formatTimeOfDay(TimeOfDay.fromDateTime(next))}';
    return Card(
      child: ListTile(
        title: Text(
          item.card.card.front,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Text(
          '${item.card.noteTitle}\n${last == null ? 'Not reviewed yet' : '${progress.attempts} attempts · last: ${last.rating == RecallRating.again ? 'Again' : 'Recalled'}'}\n${due ? 'Due now' : date}',
          maxLines: 4,
          overflow: TextOverflow.ellipsis,
        ),
        isThreeLine: true,
      ),
    );
  }
}
