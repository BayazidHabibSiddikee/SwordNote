import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:swordnote/features/auth/providers/auth_providers.dart';
import 'package:swordnote/providers/canvas_providers.dart';
import 'package:swordnote/providers/revision_providers.dart';

import '../domain/revision_planner.dart';
import 'study_cards_screen.dart';

class RevisionPlannerScreen extends ConsumerWidget {
  const RevisionPlannerScreen({super.key});

  Future<void> _start(
    BuildContext context,
    WidgetRef ref,
    RevisionOverview overview,
  ) async {
    final entries = overview.due.map((e) => e.card).toList(growable: false);
    if (entries.isEmpty) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => StudyReviewScreen(
          entries: entries,
          onRate: (entry, rating) async {
            final owner = ref.read(authUserProvider).asData?.value?.id;
            await ref
                .read(canvasRepositoryProvider)
                .recordCardReview(
                  entry.noteId,
                  owner,
                  entry.card,
                  rating,
                  ref.read(reviewClockProvider)(),
                );
            ref.invalidate(revisionOverviewProvider);
          },
        ),
      ),
    );
    if (context.mounted) ref.invalidate(revisionOverviewProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, __) => Center(
                child: TextButton(
                  onPressed: () => ref.invalidate(revisionOverviewProvider),
                  child: const Text(
                    'Could not load local review schedule. Retry',
                  ),
                ),
              ),
              data: (data) => ListView(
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
                  FilledButton.icon(
                    onPressed: data.due.isEmpty
                        ? null
                        : () => _start(context, ref, data),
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
                        'Create study cards in a notebook to start your review schedule.',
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
              ),
            ),
          ),
        ),
      ),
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
